import Foundation

public enum FileSystemScanner {
    public struct DirectoryUsage: Sendable {
        public var bytes: Int64
        public var fileCount: Int
        public var skippedCount: Int

        public init(bytes: Int64 = 0, fileCount: Int = 0, skippedCount: Int = 0) {
            self.bytes = bytes
            self.fileCount = fileCount
            self.skippedCount = skippedCount
        }
    }

    private static let resourceKeys: Set<URLResourceKey> = [
        .isRegularFileKey,
        .isDirectoryKey,
        .isSymbolicLinkKey,
        .totalFileAllocatedSizeKey,
        .fileAllocatedSizeKey,
        .fileSizeKey
    ]

    public static func allocatedSize(of url: URL) -> Int64 {
        allocatedSize(of: url, isCancelled: { false }).bytes
    }

    public static func allocatedSize(
        of url: URL,
        isCancelled: () -> Bool
    ) -> DirectoryUsage {
        let fileManager = FileManager.default

        guard let values = try? url.resourceValues(forKeys: resourceKeys) else {
            return DirectoryUsage(skippedCount: 1)
        }

        if values.isSymbolicLink == true {
            return DirectoryUsage()
        }

        if values.isRegularFile == true {
            return DirectoryUsage(bytes: allocatedBytes(values), fileCount: 1)
        }

        guard values.isDirectory == true else {
            return DirectoryUsage()
        }

        var usage = DirectoryUsage()
        var unreadable = 0

        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: Array(resourceKeys),
            options: [],
            errorHandler: { _, _ in
                unreadable += 1
                return true
            }
        ) else {
            return DirectoryUsage(skippedCount: 1)
        }

        for case let child as URL in enumerator {
            if isCancelled() {
                break
            }

            guard let childValues = try? child.resourceValues(forKeys: resourceKeys) else {
                usage.skippedCount += 1
                continue
            }

            if childValues.isSymbolicLink == true {
                continue
            }

            if childValues.isRegularFile == true {
                usage.bytes += allocatedBytes(childValues)
                usage.fileCount += 1
            }
        }

        usage.skippedCount += unreadable
        return usage
    }

    public static func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
    }

    public static func isSymbolicLink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) ?? false
    }

    static func allocatedBytes(_ values: URLResourceValues) -> Int64 {
        if let total = values.totalFileAllocatedSize {
            return Int64(total)
        }
        if let allocated = values.fileAllocatedSize {
            return Int64(allocated)
        }
        if let size = values.fileSize {
            return Int64(size)
        }
        return 0
    }
}
