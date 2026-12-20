import AppKit
import MacCleanerCore
import SwiftUI

enum SidebarSection: String, CaseIterable, Identifiable {
    case dashboard
    case junk
    case largeFiles
    case unusedFiles

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Dashboard"
        case .junk: return "Junk Cleaner"
        case .largeFiles: return "Large Files"
        case .unusedFiles: return "Unused Files"
        }
    }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2.fill"
        case .junk: return "sparkles"
        case .largeFiles: return "externaldrive.fill"
        case .unusedFiles: return "clock.arrow.circlepath"
        }
    }

    var color: Color {
        switch self {
        case .dashboard: return .blue
        case .junk: return .orange
        case .largeFiles: return .purple
        case .unusedFiles: return .teal
        }
    }
}

enum ScanState: Equatable {
    case idle
    case scanning
    case completed
    case failed(String)

    var isScanning: Bool {
        self == .scanning
    }

    var hasCompleted: Bool {
        self == .completed
    }
}

struct Banner: Identifiable, Equatable {
    enum Style: Equatable {
        case success
        case info
        case warning
        case error
    }

    let id = UUID()
    let style: Style
    let title: String
    let message: String
    var actionTitle: String?
    var actionSection: SidebarSection?
}

enum ActivityKind: Equatable {
    case cleaned
    case trashed
}

struct ActivityItem: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let detail: String
    let kind: ActivityKind
    let date: Date
}

@MainActor
final class AppModel: ObservableObject {
    @Published var selectedSection: SidebarSection = .dashboard
    @Published var diskInfo: DiskInfo
    @Published var banner: Banner?
    @Published var recentActivity: [ActivityItem] = []

    @Published var junkCategories: [JunkCategory] = []
    @Published var junkResults: [String: JunkCategoryResult] = [:]
    @Published var selectedJunkCategoryIDs: Set<String> = []
    @Published var junkState: ScanState = .idle
    @Published var junkProgress: ScanProgress = .idle
    @Published var lastJunkScanDate: Date?

    @Published var largeFiles: [ScannedFile] = []
    @Published var largeMinSize: Int64 = 100_000_000
    @Published var largeState: ScanState = .idle
    @Published var largeProgress: ScanProgress = .idle
    @Published var lastLargeScanDate: Date?
    @Published var selectedLargeFileIDs: Set<String> = []
    @Published var largeUnreadableCount: Int = 0
    @Published var largeFirstError: String?

    @Published var unusedFiles: [ScannedFile] = []
    @Published var unusedDays: Int = 180
    @Published var unusedMinSize: Int64 = 10_000_000
    @Published var unusedState: ScanState = .idle
    @Published var unusedProgress: ScanProgress = .idle
    @Published var lastUnusedScanDate: Date?
    @Published var selectedUnusedFileIDs: Set<String> = []
    @Published var unusedUnreadableCount: Int = 0
    @Published var unusedFirstError: String?

    @Published var isCleaningJunk: Bool = false
    @Published var isTrashing: Bool = false
    @Published var sessionFreedBytes: Int64 = 0
    @Published var sessionCleanedCount: Int = 0
    @Published var sessionTrashedBytes: Int64 = 0
    @Published var sessionTrashedCount: Int = 0

    private var junkScanTask: Task<JunkScanResult, Never>?
    private var largeScanTask: Task<FileScanResult, Never>?
    private var unusedScanTask: Task<FileScanResult, Never>?
    private var junkScanGeneration = 0
    private var largeScanGeneration = 0
    private var unusedScanGeneration = 0

    init() {
        let categories = JunkCategory.defaultCategories()
        self.junkCategories = categories
        self.selectedJunkCategoryIDs = Set(categories.filter(\.defaultSelected).map(\.id))
        self.diskInfo = DiskInfoProvider.current()

        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "--section"),
           index + 1 < arguments.count,
           let section = SidebarSection(rawValue: arguments[index + 1]) {
            self.selectedSection = section
        }
    }

    // MARK: - Derived state

    var junkTotalBytes: Int64 {
        junkResults.values.reduce(Int64(0)) { $0 + $1.totalBytes }
    }

    var junkTotalItems: Int {
        junkResults.values.reduce(0) { $0 + $1.itemCount }
    }

    var junkSkippedCount: Int {
        junkResults.values.reduce(0) { $0 + $1.skippedCount }
    }

    var junkErrorMessages: [String] {
        junkResults.values.compactMap(\.errorMessage)
    }

    var junkSelectedBytes: Int64 {
        junkCategories.reduce(Int64(0)) { partial, category in
            guard selectedJunkCategoryIDs.contains(category.id) else { return partial }
            return partial + (junkResults[category.id]?.totalBytes ?? 0)
        }
    }

    var junkSelectedItemCount: Int {
        junkCategories.reduce(0) { partial, category in
            guard selectedJunkCategoryIDs.contains(category.id) else { return partial }
            return partial + (junkResults[category.id]?.itemCount ?? 0)
        }
    }

    var junkSelectedCategories: [JunkCategory] {
        junkCategories.filter { selectedJunkCategoryIDs.contains($0.id) }
    }

    var junkBreakdown: [JunkCategoryResult] {
        junkCategories.compactMap { junkResults[$0.id] }.sorted { $0.totalBytes > $1.totalBytes }
    }

    var largeTotalBytes: Int64 {
        largeFiles.reduce(Int64(0)) { $0 + $1.size }
    }

    var largeSelectedFiles: [ScannedFile] {
        largeFiles.filter { selectedLargeFileIDs.contains($0.id) }
    }

    var largeSelectedBytes: Int64 {
        largeSelectedFiles.reduce(Int64(0)) { $0 + $1.size }
    }

    var unusedTotalBytes: Int64 {
        unusedFiles.reduce(Int64(0)) { $0 + $1.size }
    }

    var unusedSelectedFiles: [ScannedFile] {
        unusedFiles.filter { selectedUnusedFileIDs.contains($0.id) }
    }

    var unusedSelectedBytes: Int64 {
        unusedSelectedFiles.reduce(Int64(0)) { $0 + $1.size }
    }

    // MARK: - Scanning

    func smartScan() {
        scanJunk()
        scanLargeFiles()
        scanUnusedFiles()
    }

    func scanJunk() {
        scanJunk(categories: junkCategories, merge: false)
    }

    func scanJunk(categories: [JunkCategory], merge: Bool) {
        guard !categories.isEmpty, !isCleaningJunk else { return }

        junkScanGeneration += 1
        let generation = junkScanGeneration
        junkScanTask?.cancel()

        junkState = .scanning
        junkProgress = ScanProgress(
            completedUnits: 0,
            totalUnits: categories.count,
            message: "Preparing to scan…"
        )

        let home = FileManager.default.homeDirectoryForCurrentUser

        let task = Task.detached(priority: .userInitiated) { () -> JunkScanResult in
            JunkScanner.scan(
                categories: categories,
                homeDirectory: home,
                progress: { progress in
                    Task { @MainActor [weak self] in
                        guard let self,
                              self.junkScanGeneration == generation,
                              self.junkState.isScanning else { return }
                        self.junkProgress = progress
                    }
                },
                isCancelled: { Task.isCancelled }
            )
        }

        junkScanTask = task

        Task { [weak self] in
            let result = await task.value
            guard let self,
                  self.junkScanGeneration == generation,
                  !result.wasCancelled else { return }
            self.applyJunkResult(result, merge: merge)
        }
    }

    private func applyJunkResult(_ result: JunkScanResult, merge: Bool) {
        if merge {
            for item in result.results {
                junkResults[item.id] = item
            }
        } else {
            junkResults = Dictionary(uniqueKeysWithValues: result.results.map { ($0.id, $0) })
        }

        lastJunkScanDate = result.scannedAt
        junkState = .completed
        junkProgress = ScanProgress(
            completedUnits: result.results.count,
            totalUnits: result.results.count,
            message: "Scan complete"
        )
    }

    func cancelJunkScan() {
        junkScanGeneration += 1
        junkScanTask?.cancel()
        junkScanTask = nil
        junkState = lastJunkScanDate == nil ? .idle : .completed
        junkProgress = .idle
    }

    func scanLargeFiles() {
        guard !largeState.isScanning else { return }

        largeScanGeneration += 1
        let generation = largeScanGeneration
        largeScanTask?.cancel()

        largeState = .scanning
        largeProgress = ScanProgress(
            message: "Looking for files larger than \(ByteFormat.string(largeMinSize))…"
        )
        selectedLargeFileIDs = []

        let minimumSize = largeMinSize
        let home = FileManager.default.homeDirectoryForCurrentUser
        let criteria = FileScanCriteria(
            root: home,
            minimumSize: minimumSize,
            olderThanDays: nil,
            skipsHiddenFiles: true,
            skipsPackageDescendants: true
        )

        let task = Task.detached(priority: .userInitiated) { () -> FileScanResult in
            FileScanner.scan(
                criteria: criteria,
                progress: { progress in
                    Task { @MainActor [weak self] in
                        guard let self,
                              self.largeScanGeneration == generation,
                              self.largeState.isScanning else { return }
                        self.largeProgress = progress
                    }
                },
                isCancelled: { Task.isCancelled }
            )
        }

        largeScanTask = task

        Task { [weak self] in
            let result = await task.value
            guard let self,
                  self.largeScanGeneration == generation,
                  !result.wasCancelled else { return }

            self.largeFiles = result.files
            self.lastLargeScanDate = result.scannedAt
            self.largeUnreadableCount = result.unreadableCount
            self.largeFirstError = result.firstError
            self.largeProgress = ScanProgress(
                scannedFiles: result.scannedFileCount,
                scannedBytes: result.scannedBytes,
                message: "Scan complete"
            )
            self.largeState = .completed
            self.selectedLargeFileIDs = []
        }
    }

    func cancelLargeScan() {
        largeScanGeneration += 1
        largeScanTask?.cancel()
        largeScanTask = nil
        largeState = lastLargeScanDate == nil ? .idle : .completed
        largeProgress = .idle
    }

    func scanUnusedFiles() {
        guard !unusedState.isScanning else { return }

        unusedScanGeneration += 1
        let generation = unusedScanGeneration
        unusedScanTask?.cancel()

        unusedState = .scanning
        unusedProgress = ScanProgress(
            message: "Looking for files not used in \(unusedDays) days…"
        )
        selectedUnusedFileIDs = []

        let days = unusedDays
        let minimumSize = unusedMinSize
        let home = FileManager.default.homeDirectoryForCurrentUser
        let criteria = FileScanCriteria(
            root: home,
            minimumSize: minimumSize,
            olderThanDays: days,
            skipsHiddenFiles: true,
            skipsPackageDescendants: true
        )

        let task = Task.detached(priority: .userInitiated) { () -> FileScanResult in
            FileScanner.scan(
                criteria: criteria,
                progress: { progress in
                    Task { @MainActor [weak self] in
                        guard let self,
                              self.unusedScanGeneration == generation,
                              self.unusedState.isScanning else { return }
                        self.unusedProgress = progress
                    }
                },
                isCancelled: { Task.isCancelled }
            )
        }

        unusedScanTask = task

        Task { [weak self] in
            let result = await task.value
            guard let self,
                  self.unusedScanGeneration == generation,
                  !result.wasCancelled else { return }

            self.unusedFiles = result.files
            self.lastUnusedScanDate = result.scannedAt
            self.unusedUnreadableCount = result.unreadableCount
            self.unusedFirstError = result.firstError
            self.unusedProgress = ScanProgress(
                scannedFiles: result.scannedFileCount,
                scannedBytes: result.scannedBytes,
                message: "Scan complete"
            )
            self.unusedState = .completed
            self.selectedUnusedFileIDs = []
        }
    }

    func cancelUnusedScan() {
        unusedScanGeneration += 1
        unusedScanTask?.cancel()
        unusedScanTask = nil
        unusedState = lastUnusedScanDate == nil ? .idle : .completed
        unusedProgress = .idle
    }

    // MARK: - Cleaning

    func cleanSelectedJunk() {
        guard !isCleaningJunk else { return }

        let ids = selectedJunkCategoryIDs.filter { id in
            guard let result = junkResults[id] else { return false }
            return !result.isEmpty
        }
        guard !ids.isEmpty else { return }

        let categories = junkCategories
        let home = FileManager.default.homeDirectoryForCurrentUser

        isCleaningJunk = true
        junkProgress = ScanProgress(
            completedUnits: 0,
            totalUnits: ids.count,
            message: "Preparing to clean…"
        )

        let task = Task.detached(priority: .userInitiated) { () -> JunkCleanResult in
            JunkScanner.clean(
                categoryIDs: ids,
                categories: categories,
                homeDirectory: home,
                progress: { progress in
                    Task { @MainActor [weak self] in
                        guard let self, self.isCleaningJunk else { return }
                        self.junkProgress = progress
                    }
                },
                isCancelled: { Task.isCancelled }
            )
        }

        Task { [weak self] in
            let result = await task.value
            guard let self else { return }

            self.isCleaningJunk = false
            self.sessionFreedBytes += result.freedBytes
            self.sessionCleanedCount += result.removedCount
            self.diskInfo = DiskInfoProvider.current()

            if result.removedCount > 0 {
                self.addActivity(
                    ActivityItem(
                        title: "Cleaned junk",
                        detail: "\(CountFormat.items(result.removedCount)) • \(ByteFormat.string(result.freedBytes)) freed",
                        kind: .cleaned,
                        date: Date()
                    )
                )
            }

            if result.failures.isEmpty {
                self.banner = Banner(
                    style: .success,
                    title: "Junk cleaned",
                    message: "Removed \(CountFormat.items(result.removedCount)) and freed \(ByteFormat.string(result.freedBytes))."
                )
            } else {
                let firstReason = result.failures.first?.reason ?? "Unknown error"
                self.banner = Banner(
                    style: result.freedBytes > 0 ? .warning : .error,
                    title: result.freedBytes > 0 ? "Junk partially cleaned" : "Couldn't clean junk",
                    message: "Freed \(ByteFormat.string(result.freedBytes)). \(result.failures.count) item(s) couldn't be removed. \(firstReason)"
                )
            }

            let cleanedCategories = categories.filter { ids.contains($0.id) }
            self.scanJunk(categories: cleanedCategories, merge: true)
        }
    }

    func trashSelectedLargeFiles() {
        let files = largeSelectedFiles
        guard !files.isEmpty, !isTrashing else { return }
        trash(files: files, source: .large)
    }

    func trashSelectedUnusedFiles() {
        let files = unusedSelectedFiles
        guard !files.isEmpty, !isTrashing else { return }
        trash(files: files, source: .unused)
    }

    private enum TrashSource {
        case large
        case unused
    }

    private func trash(files: [ScannedFile], source: TrashSource) {
        isTrashing = true
        let urls = files.map(\.url)

        Task { [weak self] in
            let result = await TrashService.moveToTrash(urls)
            guard let self else { return }

            self.isTrashing = false
            self.sessionTrashedCount += result.movedCount
            self.sessionTrashedBytes += result.movedBytes
            self.diskInfo = DiskInfoProvider.current()

            let movedPaths = Set(result.movedURLs.map(\.path))

            switch source {
            case .large:
                self.largeFiles.removeAll { movedPaths.contains($0.url.path) }
                self.selectedLargeFileIDs.subtract(movedPaths)
            case .unused:
                self.unusedFiles.removeAll { movedPaths.contains($0.url.path) }
                self.selectedUnusedFileIDs.subtract(movedPaths)
            }

            if result.movedCount > 0 {
                self.addActivity(
                    ActivityItem(
                        title: "Moved to Trash",
                        detail: "\(CountFormat.files(result.movedCount)) • \(ByteFormat.string(result.movedBytes))",
                        kind: .trashed,
                        date: Date()
                    )
                )
            }

            if result.failures.isEmpty {
                self.banner = Banner(
                    style: .info,
                    title: "Moved to Trash",
                    message: "\(CountFormat.files(result.movedCount)) (\(ByteFormat.string(result.movedBytes))) moved to the Trash. Empty the Trash in Junk Cleaner to reclaim the space.",
                    actionTitle: "Open Junk Cleaner",
                    actionSection: .junk
                )
            } else if result.movedCount > 0 {
                self.banner = Banner(
                    style: .warning,
                    title: "Partially moved to Trash",
                    message: "Moved \(CountFormat.files(result.movedCount)) (\(ByteFormat.string(result.movedBytes))). \(result.failures.count) item(s) failed. \(result.failures.first?.reason ?? "")",
                    actionTitle: "Open Junk Cleaner",
                    actionSection: .junk
                )
            } else {
                self.banner = Banner(
                    style: .error,
                    title: "Couldn't move to Trash",
                    message: result.failures.first?.reason ?? "The selected files couldn't be moved to the Trash."
                )
            }
        }
    }

    // MARK: - Navigation and helpers

    func handleBannerAction() {
        guard let banner else { return }
        if let section = banner.actionSection {
            selectedSection = section
            if section == .junk {
                selectedJunkCategoryIDs.insert(JunkCategoryKind.trash.rawValue)
                if !junkState.isScanning,
                   let trashCategory = junkCategories.first(where: { $0.kind == .trash }) {
                    scanJunk(categories: [trashCategory], merge: true)
                }
            }
        }
        self.banner = nil
    }

    func dismissBanner() {
        banner = nil
    }

    func refreshDiskInfo() {
        diskInfo = DiskInfoProvider.current()
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    private func addActivity(_ item: ActivityItem) {
        recentActivity.insert(item, at: 0)
        if recentActivity.count > 6 {
            recentActivity = Array(recentActivity.prefix(6))
        }
    }
}
