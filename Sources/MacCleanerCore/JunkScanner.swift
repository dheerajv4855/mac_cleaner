import Foundation

public enum JunkScanner {
    public static func scan(
        categories: [JunkCategory],
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        progress: (ScanProgress) -> Void = { _ in },
        isCancelled: () -> Bool = { false }
    ) -> JunkScanResult {
        let fileManager = FileManager.default
        var results: [JunkCategoryResult] = []
        var overall = ScanProgress(totalUnits: categories.count, message: "Preparing to scan…")
        progress(overall)

        for (index, category) in categories.enumerated() {
            if isCancelled() { break }

            overall.completedUnits = index
            overall.message = "Scanning \(category.title)…"
            overall.currentPath = category.roots.first?.path ?? ""
            progress(overall)

            var items: [JunkItem] = []
            var skipped = 0
            var errorMessage: String?
            var processedRoots = Set<String>()

            for root in category.roots {
                if isCancelled() { break }

                guard SafetyValidator.isSafeJunkRoot(root, homeDirectory: homeDirectory) else {
                    continue
                }

                let rootPath = SafetyValidator.normalizedPath(root)
                guard processedRoots.insert(rootPath).inserted else { continue }

                var isDirectory: ObjCBool = false
                guard fileManager.fileExists(atPath: root.path, isDirectory: &isDirectory),
                      isDirectory.boolValue,
                      !FileSystemScanner.isSymbolicLink(root) else {
                    continue
                }

                do {
                    let children = try fileManager.contentsOfDirectory(
                        at: root,
                        includingPropertiesForKeys: nil,
                        options: []
                    )

                    for child in children {
                        if isCancelled() { break }
                        if SafetyValidator.isExcluded(child, excludedRoots: category.excludedRoots) {
                            continue
                        }
                        if FileSystemScanner.isSymbolicLink(child) {
                            continue
                        }

                        let usage = FileSystemScanner.allocatedSize(of: child, isCancelled: isCancelled)
                        skipped += usage.skippedCount
                        items.append(
                            JunkItem(
                                url: child,
                                size: usage.bytes,
                                isDirectory: FileSystemScanner.isDirectory(child)
                            )
                        )
                    }
                } catch {
                    errorMessage = error.localizedDescription
                    skipped += 1
                }
            }

            items.sort { $0.size > $1.size }
            let total = items.reduce(Int64(0)) { $0 + $1.size }

            results.append(
                JunkCategoryResult(
                    category: category,
                    items: items,
                    totalBytes: total,
                    skippedCount: skipped,
                    errorMessage: errorMessage
                )
            )

            overall.completedUnits = index + 1
            overall.scannedFiles += items.count
            overall.scannedBytes += total
            overall.currentPath = ""
            progress(overall)
        }

        return JunkScanResult(
            results: results,
            scannedAt: Date(),
            wasCancelled: isCancelled()
        )
    }

    public static func clean(
        categoryIDs: Set<String>,
        categories: [JunkCategory],
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        progress: (ScanProgress) -> Void = { _ in },
        isCancelled: () -> Bool = { false }
    ) -> JunkCleanResult {
        let fileManager = FileManager.default
        let selected = categories.filter { categoryIDs.contains($0.id) }

        var removedCount = 0
        var freedBytes: Int64 = 0
        var failures: [CleanFailure] = []
        var cleanedCategoryIDs = Set<String>()
        var overall = ScanProgress(totalUnits: selected.count, message: "Preparing to clean…")
        progress(overall)

        for (index, category) in selected.enumerated() {
            if isCancelled() { break }

            overall.completedUnits = index
            overall.message = "Cleaning \(category.title)…"
            progress(overall)

            var cleanedSomething = false

            for root in category.roots {
                if isCancelled() { break }

                guard SafetyValidator.isSafeJunkRoot(root, homeDirectory: homeDirectory) else {
                    continue
                }

                var isDirectory: ObjCBool = false
                guard fileManager.fileExists(atPath: root.path, isDirectory: &isDirectory),
                      isDirectory.boolValue,
                      !FileSystemScanner.isSymbolicLink(root) else {
                    continue
                }

                let children: [URL]
                do {
                    children = try fileManager.contentsOfDirectory(
                        at: root,
                        includingPropertiesForKeys: nil,
                        options: []
                    )
                } catch {
                    failures.append(CleanFailure(path: root.path, reason: error.localizedDescription))
                    continue
                }

                for child in children {
                    if isCancelled() { break }
                    if SafetyValidator.isExcluded(child, excludedRoots: category.excludedRoots) {
                        continue
                    }
                    if FileSystemScanner.isSymbolicLink(child) {
                        continue
                    }

                    let usage = FileSystemScanner.allocatedSize(of: child, isCancelled: isCancelled)

                    do {
                        try fileManager.removeItem(at: child)
                        removedCount += 1
                        freedBytes += usage.bytes
                        cleanedSomething = true
                        overall.scannedFiles += 1
                        overall.scannedBytes += usage.bytes
                    } catch {
                        failures.append(
                            CleanFailure(path: child.path, reason: error.localizedDescription)
                        )
                    }
                }
            }

            if cleanedSomething {
                cleanedCategoryIDs.insert(category.id)
            }

            overall.completedUnits = index + 1
            progress(overall)
        }

        return JunkCleanResult(
            removedCount: removedCount,
            freedBytes: freedBytes,
            failures: failures,
            cleanedCategoryIDs: cleanedCategoryIDs,
            wasCancelled: isCancelled()
        )
    }
}
