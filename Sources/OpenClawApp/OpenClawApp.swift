import SwiftUI
import AppKit

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let service = ServiceManager.shared
        guard service.status == .running || service.status == .starting else {
            return .terminateNow
        }
        Task {
            await service.stopForQuit()
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

@main
struct OpenClawApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var service = ServiceManager.shared

    var body: some Scene {
        WindowGroup("OpenClaw（CDING的龙虾）\(BuildInfo.tag)") {
            ContentView()
        }
        .defaultSize(width: 1100, height: 720)
        .commands {
            CommandGroup(after: .appInfo) {
                Divider()
                Button("启动 OpenClaw") { service.start() }
                    .disabled(service.status == .running || service.status == .starting)
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                Button("停止 OpenClaw") { service.stop() }
                    .disabled(service.status != .running)
            }
        }

        MenuBarExtra {
            menuBarContent
        } label: {
            menuBarIcon
        }
        .menuBarExtraStyle(.menu)
    }

    // MARK: - Menu Bar Icon

    @ViewBuilder
    private var menuBarIcon: some View {
        let imageName: String = switch service.status {
        case .running: "network"
        case .starting: "network"
        default: "network.slash"
        }
        Image(systemName: imageName)
    }

    // MARK: - Menu Bar Content

    @ViewBuilder
    private var menuBarContent: some View {
        // Status row
        HStack {
            Circle()
                .fill(Color(nsColor: service.status.color))
                .frame(width: 8, height: 8)
            Text("OpenClaw: \(service.status.displayText)")
        }
        Divider()

        if service.status == .running || service.status == .starting || service.status == .stopping {
            Button("停止 OpenClaw") { service.stop() }
                .disabled(service.status == .starting || service.status == .stopping)
        } else {
            Button("启动 OpenClaw") { service.start() }
                .disabled(service.status == .stopping)
        }

        Divider()

        Button("打开主窗口") {
            NSApp.activate(ignoringOtherApps: true)
            for window in NSApp.windows where window.title == "OpenClaw" {
                window.makeKeyAndOrderFront(nil)
                return
            }
            // If no window open yet, open a new one
            NSApp.sendAction(#selector(NSApplicationDelegate.applicationShouldHandleReopen(_:hasVisibleWindows:)), to: nil, from: nil)
        }
        .keyboardShortcut("o", modifiers: [.command])

        Divider()

        Button("退出") { NSApp.terminate(nil) }
            .keyboardShortcut("q", modifiers: .command)
    }
}
