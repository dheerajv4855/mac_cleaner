import Foundation

public enum DiskInfoProvider {
    public static func current(for url: URL = FileManager.default.homeDirectoryForCurrentUser) -> DiskInfo {
        let keys: Set<URLResourceKey> = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]

        let values = try? url.resourceValues(forKeys: keys)
        let total = Int64(values?.volumeTotalCapacity ?? 0)
        let available = values?.volumeAvailableCapacityForImportantUsage
            ?? Int64(values?.volumeAvailableCapacity ?? 0)

        return DiskInfo(
            volumeName: values?.volumeName ?? "Macintosh HD",
            totalBytes: total,
            availableBytes: available
        )
    }
}
