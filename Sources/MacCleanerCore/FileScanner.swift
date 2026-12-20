import Foundation

public enum FileScanner {
    private static let resourceKeys: Set<URLResourceKey> = [
        .isRegularFileKey,
        .isDirectoryKey,
        .isSymbolicLinkKey,
        .totalFileAllocatedSizeKey,
        .fileAllocatedSizeKey,
        .fileSizeKey,
        .contentModificationDateKey,
        .contentAccessDateKey,
        .nameKey
    ]

    public static func scan(
        criteria: FileScanCriteria,
        progress: (ScanProgress) -> Void = { _ in },
        isCancelled: () -> Bool = { false }
    ) -> FileScanResult {
        let fileManager = FileManager.default
        let root = criteria.root.standardizedFileURL
        let cutoff = criteria.olderThanDays.flatMap {
            Calendar.current.date(byAdding: .day, value: -$0, to: Date())
        }

        var options: FileManager.DirectoryEnumerationOptions = []
        if criteria.skipsHiddenFiles {
            options.insert(.skipsHiddenFiles)
        }
        if criteria.skipsPackageDescendants {
            options.insert(.skipsPackageDescendants)
        }

        var files: [ScannedFile] = []
        var scannedFileCount = 0
        var scannedBytes: Int64 = 0
        var unreadableCount = 0
        var firstError: String?
        var progressState = ScanProgress(message: "Looking for files…")
        var lastProgressTime = Date.distantPast

        func reportProgress(force: Bool = false) {
            let now = Date()
            if force || now.timeIntervalSince(lastProgressTime) >= 0.12 {
                lastProgressTime = now
                progress(progressState)
            }
        }

        reportProgress(force: true)

        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: Array(resourceKeys),
            options: options,
            errorHandler: { url, error in
                unreadableCount += 1
                if firstError == nil {
                    firstError = "\(url.lastPathComponent): \(error.localizedDescription)"
                }
                return true
            }
        ) else {
            return FileScanResult(
                files: [],
                scannedFileCount: 0,
                scannedBytes: 0,
                unreadableCount: 1,
                firstError: "Unable to read \(root.path)",
                wasCancelled: false,
                scannedAt: Date()
            )
        }

        for case let url as URL in enumerator {
            if isCancelled() { break }

            guard let values = try? url.resourceValues(forKeys: resourceKeys) else {
                unreadableCount += 1
                continue
            }

            if values.isSymbolicLink == true {
                continue
            }

            if values.isDirectory == true {
                if criteria.excludedDirectoryNames.contains(url.lastPathComponent) {
                    enumerator.skipDescendants()
                }
                continue
            }

            guard values.isRegularFile == true else {
                continue
            }

            scannedFileCount += 1
            let size = FileSystemScanner.allocatedBytes(values)
            scannedBytes += size

            if scannedFileCount % 200 == 0 {
                progressState.scannedFiles = scannedFileCount
                progressState.scannedBytes = scannedBytes
                progressState.currentPath = url.deletingLastPathComponent().path
                reportProgress()
            }

            guard size >= criteria.minimumSize else {
                continue
            }

            let modified = values.contentModificationDate
            let accessed = values.contentAccessDate
            let lastUsed: Date?

            switch (modified, accessed) {
            case let (modified?, accessed?):
                lastUsed = max(modified, accessed)
            case let (modified?, nil):
                lastUsed = modified
            case let (nil, accessed?):
                lastUsed = accessed
            case (nil, nil):
                lastUsed = nil
            }

            if let cutoff {
                guard let lastUsed, lastUsed < cutoff else { continue }
            }

            let extensionName = url.pathExtension
            files.append(
                ScannedFile(
                    url: url,
                    name: values.name ?? url.lastPathComponent,
                    size: size,
                    modifiedDate: modified,
                    lastUsedDate: lastUsed,
                    kind: extensionName.isEmpty ? "File" : extensionName.uppercased()
                )
            )
        }

        progressState.scannedFiles = scannedFileCount
        progressState.scannedBytes = scannedBytes
        progressState.currentPath = ""
        progressState.message = "Finishing up…"
        progress(progressState)

        files.sort { lhs, rhs in
            if lhs.size != rhs.size {
                return lhs.size > rhs.size
            }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }

        return FileScanResult(
            files: files,
            scannedFileCount: scannedFileCount,
            scannedBytes: scannedBytes,
            unreadableCount: unreadableCount,
            firstError: firstError,
            wasCancelled: isCancelled(),
            scannedAt: Date()
        )
    }
}
