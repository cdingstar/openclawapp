import Foundation
import AppKit

enum ServiceStatus: Equatable {
    case stopped
    case starting
    case stopping
    case running
    case failed(String)

    var displayText: String {
        switch self {
        case .stopped: return "已停止"
        case .starting: return "启动中..."
        case .stopping: return "停止中..."
        case .running: return "运行中"
        case .failed(let msg): return "失败: \(msg)"
        }
    }

    var color: NSColor {
        switch self {
        case .stopped: return .secondaryLabelColor
        case .starting: return .systemYellow
        case .stopping: return .systemOrange
        case .running: return .systemGreen
        case .failed: return .systemRed
        }
    }
}

@MainActor
@Observable
final class ServiceManager {
    static let shared = ServiceManager()

    var status: ServiceStatus = .stopped

    /// Token read from ~/.openclaw/openclaw.json
    private(set) var gatewayToken: String? = nil

    private var pollTask: Task<Void, Never>?
    private var healthCheckTask: Task<Void, Never>?
    private var healthCheckSuspended = false

    private let executablePath = "/Users/cding/Library/pnpm/openclaw"
    private let serviceURL = URL(string: "http://127.0.0.1:18789/")!

    var chatURL: URL {
        let base = "http://127.0.0.1:18789/chat?session=main"
        if let token = gatewayToken, !token.isEmpty {
            return URL(string: "\(base)#token=\(token)") ?? URL(string: base)!
        }
        return URL(string: base)!
    }

    init() {
        loadToken()
        Task { await self.refreshStatus() }
        startHealthCheck()
        setupNotifications()
    }

    // MARK: - Public

    func start() {
        guard status != .starting && status != .running else { return }
        status = .starting
        pollTask?.cancel()
        pollTask = Task {
            if await self.isServiceReachable() {
                await MainActor.run { self.status = .running }
                return
            }
            let result = await self.runLaunchctl("load")
            if let err = result.error {
                await MainActor.run { self.status = .failed(err) }
                return
            }
            await self.pollUntil(reachable: true, timeout: 30, onTimeout: "服务未能在 30 秒内启动")
        }
    }

    func stop() {
        guard status == .running || status == .starting else { return }
        status = .stopping
        pollTask?.cancel()
        pollTask = Task {
            let result = await self.runLaunchctl("unload")
            if let err = result.error {
                await MainActor.run { self.status = .failed(err) }
                return
            }
            await self.pollUntil(reachable: false, timeout: 15, onTimeout: "服务未能在 15 秒内停止")
        }
    }

    /// Stop the service and wait for it to fully stop. Used during app quit — returns after stop or 8s timeout.
    func stopForQuit() async {
        guard status == .running || status == .starting else { return }
        status = .stopping
        pollTask?.cancel()
        _ = await runLaunchctl("unload")
        for _ in 0..<16 {  // 16 × 500ms = 8s max
            try? await Task.sleep(for: .milliseconds(500))
            if await !isServiceReachable() { break }
        }
        status = .stopped
    }

    // MARK: - Private

    private func setupNotifications() {
        let wsNc = NSWorkspace.shared.notificationCenter
        let appNc = NotificationCenter.default

        // Screen sleep or system sleep → pause polling
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification] {
            wsNc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.suspendHealthCheck() }
            }
        }

        // Screen wake or system wake → resume only if app is already in foreground
        for name in [NSWorkspace.screensDidWakeNotification, NSWorkspace.didWakeNotification] { // didWakeNotification = system wake
            wsNc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard NSApp.isActive else { return }
                    self?.resumeHealthCheck()
                }
            }
        }

        // App comes to foreground (covers: wake → user switches back to app)
        appNc.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.resumeHealthCheck() }
        }
    }

    private func suspendHealthCheck() {
        healthCheckTask?.cancel()
        healthCheckTask = nil
        healthCheckSuspended = true
    }

    private func resumeHealthCheck() {
        guard healthCheckSuspended else { return }
        healthCheckSuspended = false
        Task { await refreshStatus() }
        startHealthCheck()
    }

    private func startHealthCheck() {
        healthCheckTask?.cancel()
        healthCheckTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                if Task.isCancelled { return }
                // Skip during transitions — they have their own polling
                switch status {
                case .starting, .stopping: continue
                default: break
                }
                let reachable = await isServiceReachable()
                if Task.isCancelled { return }
                let expected: ServiceStatus = reachable ? .running : .stopped
                if status != expected { status = expected }
            }
        }
    }

    private func loadToken() {
        let configPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".openclaw/openclaw.json")
        guard let data = try? Data(contentsOf: configPath),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let gateway = json["gateway"] as? [String: Any],
              let auth = gateway["auth"] as? [String: Any],
              let token = auth["token"] as? String,
              !token.isEmpty else { return }
        gatewayToken = token
    }

    private func refreshStatus() async {
        let reachable = await isServiceReachable()
        status = reachable ? .running : .stopped
    }

    /// Poll every 500ms until service matches `reachable`, or timeout.
    private func pollUntil(reachable: Bool, timeout: Int, onTimeout: String) async {
        let iterations = timeout * 2 // 500ms intervals
        for _ in 0..<iterations {
            try? await Task.sleep(for: .milliseconds(500))
            if Task.isCancelled { return }
            let reached = await isServiceReachable()
            if reached == reachable {
                await MainActor.run { self.status = reachable ? .running : .stopped }
                return
            }
        }
        await MainActor.run {
            self.status = .failed(onTimeout)
        }
    }

    private func isServiceReachable() async -> Bool {
        let session = URLSession(configuration: .ephemeral)
        do {
            let (_, response) = try await session.data(from: serviceURL)
            return (response as? HTTPURLResponse).map { $0.statusCode < 500 } ?? false
        } catch {
            return false
        }
    }

    // MARK: - launchctl runner

    private struct CLIResult {
        let output: String
        let error: String?
    }

    private let plistPath = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/LaunchAgents/ai.openclaw.gateway.plist").path

    /// Run `launchctl load/unload <plist>`
    private func runLaunchctl(_ action: String) async -> CLIResult {
        return await withCheckedContinuation { continuation in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            proc.arguments = [action, self.plistPath]

            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe

            proc.terminationHandler = { p in
                let out = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                let err = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                if p.terminationStatus == 0 {
                    continuation.resume(returning: CLIResult(output: out, error: nil))
                } else {
                    let msg = err.isEmpty ? out : err
                    continuation.resume(returning: CLIResult(output: out, error: msg.trimmingCharacters(in: .whitespacesAndNewlines)))
                }
            }

            do {
                try proc.run()
            } catch {
                continuation.resume(returning: CLIResult(output: "", error: error.localizedDescription))
            }
        }
    }
}
