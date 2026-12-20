import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 230, ideal: 270, max: 300)
        } detail: {
            DetailView()
        }
        .navigationSplitViewStyle(.balanced)
        .overlay(alignment: .top) {
            if let banner = model.banner {
                BannerView(banner: banner)
                    .padding(.top, 16)
                    .padding(.horizontal, 24)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(10)
            }
        }
        .animation(.spring(response: 0.36, dampingFraction: 0.86), value: model.banner)
        .onAppear {
            model.refreshDiskInfo()
            if ProcessInfo.processInfo.arguments.contains("--autoscan") {
                switch model.selectedSection {
                case .dashboard:
                    model.smartScan()
                case .junk:
                    model.scanJunk()
                case .largeFiles:
                    model.scanLargeFiles()
                case .unusedFiles:
                    model.scanUnusedFiles()
                }
            }
        }
    }
}

private struct DetailView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Group {
            switch model.selectedSection {
            case .dashboard:
                DashboardView()
            case .junk:
                JunkCleanerView()
            case .largeFiles:
                LargeFilesView()
            case .unusedFiles:
                UnusedFilesView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            ZStack {
                Color(nsColor: .windowBackgroundColor)
                LinearGradient(
                    colors: [
                        Color.brandBlue.opacity(0.055),
                        Color.brandTeal.opacity(0.025),
                        Color.clear
                    ],
                    startPoint: .topLeading,
                    endPoint: .center
                )
            }
            .ignoresSafeArea()
        )
    }
}
