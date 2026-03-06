import SwiftUI

struct ContentView: View {
    @State private var service = ServiceManager.shared
    @State private var reloadTrigger = false
    @State private var selectedModule: Module? = .openClaw

    enum Module: String, CaseIterable, Identifiable {
        case openClaw = "OpenClaw"
        case claude = "Claude"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedModule) {
                NavigationLink(value: Module.openClaw) {
                    Label("OpenClaw", systemImage: "network")
                }
                NavigationLink(value: Module.claude) {
                    Label("Claude", systemImage: "bubble.left.and.bubble.right.fill")
                }
            }
            .navigationTitle("Modules")
            .listStyle(.sidebar)
        } detail: {
            if let module = selectedModule {
                switch module {
                case .openClaw:
                    openClawView
                case .claude:
                    ClaudeView()
                }
            } else {
                Text("Select a module")
            }
        }
        .frame(minWidth: 900, minHeight: 620)
    }

    private var openClawView: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            WebView(url: service.chatURL, reloadTrigger: $reloadTrigger)
        }
        .onChange(of: service.status) { old, new in
            if old != .running && new == .running {
                reloadTrigger = true
            }
        }
    }

    // MARK: - Toolbar

    private var toolbar: some View {
        HStack(spacing: 12) {
            statusBadge
            Spacer()
            if service.status == .running || service.status == .starting || service.status == .stopping {
                Button("停止") { service.stop() }
                    .controlSize(.small)
                    .disabled(service.status == .starting || service.status == .stopping)
            } else {
                Button("启动") { service.start() }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
            }
            Button {
                reloadTrigger = true
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .controlSize(.small)
            .disabled(service.status != .running)
            .help("重新加载页面")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var statusBadge: some View {
        HStack(spacing: 6) {
            Circle()
            .fill(Color(nsColor: service.status.color))
            .frame(width: 8, height: 8)
            Text(service.status.displayText)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}
