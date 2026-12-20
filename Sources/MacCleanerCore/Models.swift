import Foundation

public struct DiskInfo: Equatable, Sendable {
    public let volumeName: String
    public let totalBytes: Int64
    public let availableBytes: Int64

    public init(volumeName: String, totalBytes: Int64, availableBytes: Int64) {
        self.volumeName = volumeName
        self.totalBytes = max(0, totalBytes)
        self.availableBytes = max(0, availableBytes)
    }

    public var usedBytes: Int64 {
        max(0, totalBytes - availableBytes)
    }

    public var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1, max(0, Double(usedBytes) / Double(totalBytes)))
    }

    public var freeFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1, max(0, Double(availableBytes) / Double(totalBytes)))
    }
}

public struct ScanProgress: Equatable, Sendable {
    public var scannedFiles: Int
    public var scannedBytes: Int64
    public var currentPath: String
    public var completedUnits: Int
    public var totalUnits: Int
    public var message: String

    public init(
        scannedFiles: Int = 0,
        scannedBytes: Int64 = 0,
        currentPath: String = "",
        completedUnits: Int = 0,
        totalUnits: Int = 0,
        message: String = ""
    ) {
        self.scannedFiles = scannedFiles
        self.scannedBytes = scannedBytes
        self.currentPath = currentPath
        self.completedUnits = completedUnits
        self.totalUnits = totalUnits
        self.message = message
    }

    public var fraction: Double? {
        guard totalUnits > 0 else { return nil }
        return min(1, max(0, Double(completedUnits) / Double(totalUnits)))
    }

    public static let idle = ScanProgress()
}

public enum JunkCategoryKind: String, CaseIterable, Sendable {
    case userCaches
    case homebrewCache
    case userLogs
    case trash
    case xcodeDerivedData
    case xcodeDeviceSupport
    case simulatorCaches
    case npmCache
    case gradleCache
    case savedState
}

public struct JunkCategory: Identifiable, Hashable, Sendable {
    public let kind: JunkCategoryKind
    public let title: String
    public let subtitle: String
    public let iconName: String
    public let roots: [URL]
    public let excludedRoots: [URL]
    public let defaultSelected: Bool
    public let isRecommended: Bool
    public let safetyNote: String

    public var id: String { kind.rawValue }

    public init(
        kind: JunkCategoryKind,
        title: String,
        subtitle: String,
        iconName: String,
        roots: [URL],
        excludedRoots: [URL] = [],
        defaultSelected: Bool = true,
        isRecommended: Bool = true,
        safetyNote: String = "Safe to remove. Rebuilt automatically when needed."
    ) {
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.iconName = iconName
        self.roots = roots
        self.excludedRoots = excludedRoots
        self.defaultSelected = defaultSelected
        self.isRecommended = isRecommended
        self.safetyNote = safetyNote
    }

    public static func defaultCategories(
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> [JunkCategory] {
        let home = homeDirectory.standardizedFileURL
        let library = home.appendingPathComponent("Library", isDirectory: true)
        let caches = library.appendingPathComponent("Caches", isDirectory: true)
        let xcode = library.appendingPathComponent("Developer/Xcode", isDirectory: true)

        return [
            JunkCategory(
                kind: .userCaches,
                title: "Application Caches",
                subtitle: "Temporary data apps can rebuild",
                iconName: "shippingbox.fill",
                roots: [caches],
                excludedRoots: [caches.appendingPathComponent("Homebrew", isDirectory: true)]
            ),
            JunkCategory(
                kind: .homebrewCache,
                title: "Homebrew Cache",
                subtitle: "Downloaded package archives",
                iconName: "mug.fill",
                roots: [caches.appendingPathComponent("Homebrew", isDirectory: true)]
            ),
            JunkCategory(
                kind: .userLogs,
                title: "Logs & Crash Reports",
                subtitle: "Diagnostic logs from apps and macOS",
                iconName: "doc.text.magnifyingglass",
                roots: [library.appendingPathComponent("Logs", isDirectory: true)]
            ),
            JunkCategory(
                kind: .trash,
                title: "Trash",
                subtitle: "Items already in the Trash",
                iconName: "trash.fill",
                roots: [home.appendingPathComponent(".Trash", isDirectory: true)],
                defaultSelected: false,
                isRecommended: false,
                safetyNote: "Items in the Trash are permanently deleted."
            ),
            JunkCategory(
                kind: .xcodeDerivedData,
                title: "Xcode Derived Data",
                subtitle: "Build intermediates and indexes",
                iconName: "hammer.fill",
                roots: [xcode.appendingPathComponent("DerivedData", isDirectory: true)]
            ),
            JunkCategory(
                kind: .xcodeDeviceSupport,
                title: "Xcode Device Support",
                subtitle: "Symbols for iOS, watchOS, tvOS, and visionOS devices",
                iconName: "iphone.gen3",
                roots: [
                    xcode.appendingPathComponent("iOS DeviceSupport", isDirectory: true),
                    xcode.appendingPathComponent("watchOS DeviceSupport", isDirectory: true),
                    xcode.appendingPathComponent("tvOS DeviceSupport", isDirectory: true),
                    xcode.appendingPathComponent("visionOS DeviceSupport", isDirectory: true)
                ],
                safetyNote: "Rebuilt the next time a device is connected."
            ),
            JunkCategory(
                kind: .simulatorCaches,
                title: "Simulator Caches",
                subtitle: "Runtime caches from iOS Simulator",
                iconName: "square.stack.3d.up.fill",
                roots: [library.appendingPathComponent("Developer/CoreSimulator/Caches", isDirectory: true)]
            ),
            JunkCategory(
                kind: .npmCache,
                title: "npm Cache",
                subtitle: "Downloaded Node.js packages",
                iconName: "shippingbox.and.arrow.backward.fill",
                roots: [home.appendingPathComponent(".npm/_cacache", isDirectory: true)]
            ),
            JunkCategory(
                kind: .gradleCache,
                title: "Gradle Cache",
                subtitle: "Build artifacts and downloaded dependencies",
                iconName: "cup.and.saucer.fill",
                roots: [home.appendingPathComponent(".gradle/caches", isDirectory: true)]
            ),
            JunkCategory(
                kind: .savedState,
                title: "Saved Application State",
                subtitle: "Window restore data for apps",
                iconName: "macwindow.on.rectangle",
                roots: [library.appendingPathComponent("Saved Application State", isDirectory: true)]
            )
        ]
    }
}

public struct JunkItem: Identifiable, Hashable, Sendable {
    public let url: URL
    public let size: Int64
    public let isDirectory: Bool

    public var id: String { url.path }
    public var name: String { url.lastPathComponent }

    public init(url: URL, size: Int64, isDirectory: Bool) {
        self.url = url
        self.size = size
        self.isDirectory = isDirectory
    }
}

public struct JunkCategoryResult: Identifiable, Sendable {
    public let category: JunkCategory
    public let items: [JunkItem]
    public let totalBytes: Int64
    public let skippedCount: Int
    public let errorMessage: String?

    public var id: String { category.id }
    public var itemCount: Int { items.count }
    public var isEmpty: Bool { items.isEmpty }

    public init(
        category: JunkCategory,
        items: [JunkItem],
        totalBytes: Int64,
        skippedCount: Int,
        errorMessage: String?
    ) {
        self.category = category
        self.items = items
        self.totalBytes = totalBytes
        self.skippedCount = skippedCount
        self.errorMessage = errorMessage
    }
}

public struct JunkScanResult: Sendable {
    public let results: [JunkCategoryResult]
    public let scannedAt: Date
    public let wasCancelled: Bool

    public var totalBytes: Int64 { results.reduce(0) { $0 + $1.totalBytes } }
    public var totalItems: Int { results.reduce(0) { $0 + $1.itemCount } }
    public var skippedCount: Int { results.reduce(0) { $0 + $1.skippedCount } }
    public var errorMessages: [String] { results.compactMap(\.errorMessage) }

    public init(results: [JunkCategoryResult], scannedAt: Date, wasCancelled: Bool) {
        self.results = results
        self.scannedAt = scannedAt
        self.wasCancelled = wasCancelled
    }
}

public struct ScannedFile: Identifiable, Hashable, Sendable {
    public let url: URL
    public let name: String
    public let size: Int64
    public let modifiedDate: Date?
    public let lastUsedDate: Date?
    public let kind: String

    public var id: String { url.path }
    public var directoryPath: String { url.deletingLastPathComponent().path }

    public init(
        url: URL,
        name: String,
        size: Int64,
        modifiedDate: Date?,
        lastUsedDate: Date?,
        kind: String
    ) {
        self.url = url
        self.name = name
        self.size = size
        self.modifiedDate = modifiedDate
        self.lastUsedDate = lastUsedDate
        self.kind = kind
    }
}

public struct FileScanCriteria: Sendable {
    public static let defaultExcludedDirectoryNames: Set<String> = [
        "node_modules",
        "Pods",
        "Carthage",
        "vendor",
        "target",
        "venv",
        "virtualenv",
        "__pycache__",
        "bower_components",
        "DerivedData",
        "build",
        "dist",
        "out",
        "coverage"
    ]

    public var root: URL
    public var minimumSize: Int64
    public var olderThanDays: Int?
    public var skipsHiddenFiles: Bool
    public var skipsPackageDescendants: Bool
    public var excludedDirectoryNames: Set<String>

    public init(
        root: URL,
        minimumSize: Int64,
        olderThanDays: Int? = nil,
        skipsHiddenFiles: Bool = true,
        skipsPackageDescendants: Bool = true,
        excludedDirectoryNames: Set<String> = FileScanCriteria.defaultExcludedDirectoryNames
    ) {
        self.root = root
        self.minimumSize = minimumSize
        self.olderThanDays = olderThanDays
        self.skipsHiddenFiles = skipsHiddenFiles
        self.skipsPackageDescendants = skipsPackageDescendants
        self.excludedDirectoryNames = excludedDirectoryNames
    }
}

public struct FileScanResult: Sendable {
    public let files: [ScannedFile]
    public let scannedFileCount: Int
    public let scannedBytes: Int64
    public let unreadableCount: Int
    public let firstError: String?
    public let wasCancelled: Bool
    public let scannedAt: Date

    public var totalBytes: Int64 { files.reduce(0) { $0 + $1.size } }

    public init(
        files: [ScannedFile],
        scannedFileCount: Int,
        scannedBytes: Int64,
        unreadableCount: Int,
        firstError: String?,
        wasCancelled: Bool,
        scannedAt: Date
    ) {
        self.files = files
        self.scannedFileCount = scannedFileCount
        self.scannedBytes = scannedBytes
        self.unreadableCount = unreadableCount
        self.firstError = firstError
        self.wasCancelled = wasCancelled
        self.scannedAt = scannedAt
    }
}

public struct CleanFailure: Identifiable, Sendable {
    public let id = UUID()
    public let path: String
    public let reason: String

    public init(path: String, reason: String) {
        self.path = path
        self.reason = reason
    }
}

public struct JunkCleanResult: Sendable {
    public let removedCount: Int
    public let freedBytes: Int64
    public let failures: [CleanFailure]
    public let cleanedCategoryIDs: Set<String>
    public let wasCancelled: Bool

    public init(
        removedCount: Int,
        freedBytes: Int64,
        failures: [CleanFailure],
        cleanedCategoryIDs: Set<String>,
        wasCancelled: Bool
    ) {
        self.removedCount = removedCount
        self.freedBytes = freedBytes
        self.failures = failures
        self.cleanedCategoryIDs = cleanedCategoryIDs
        self.wasCancelled = wasCancelled
    }
}

public struct TrashResult: Sendable {
    public let movedCount: Int
    public let movedBytes: Int64
    public let failures: [CleanFailure]
    public let movedURLs: [URL]

    public init(movedCount: Int, movedBytes: Int64, failures: [CleanFailure], movedURLs: [URL]) {
        self.movedCount = movedCount
        self.movedBytes = movedBytes
        self.failures = failures
        self.movedURLs = movedURLs
    }
}
