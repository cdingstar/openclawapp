import SwiftUI

struct ClaudeView: View {
    @State private var reloadTrigger = false
    
    // Use a desktop user agent to ensure best compatibility with Claude
    private let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.2 Safari/605.1.15"
    
    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            WebView(
                url: URL(string: "https://claude.com")!,
                reloadTrigger: $reloadTrigger,
                customUserAgent: userAgent
            )
        }
    }
    
    private var toolbar: some View {
        HStack(spacing: 12) {
            Text("Claude")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            Spacer()
            
            Button {
                reloadTrigger = true
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .controlSize(.small)
            .help("重新加载页面")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
