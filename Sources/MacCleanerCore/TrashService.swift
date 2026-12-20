import AppKit
import Foundation

public enum TrashService {
    @MainActor
    public static func moveToTrash(
        _ urls: [URL],
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
    ) async -> TrashResult {
        let fileManager = FileManager.default
        let home = homeDirectory.standardizedFileURL

        var safeURLs: [URL] = []
        var failures: [CleanFailure] = []
        var sizes: [String: Int64] = [:]
        var seen = Set<String>()

        for url in urls {
            let standardized = url.standardizedFileURL
            let path = standardized.path

            guard seen.insert(path).inserted else { continue }

            guard SafetyValidator.isSafePersonalFile(standardized, homeDirectory: home) else {
                failures.append(CleanFailure(path: path, reason: "This location is protected."))
                continue
            }

            guard let values = try? standardized.resourceValues(
                forKeys: [.isRegularFileKey, .isSymbolicLinkKey]
            ), values.isRegularFile == true, values.isSymbolicLink != true else {
                failures.append(
                    CleanFailure(path: path, reason: "The file no longer exists or is not a regular file.")
                )
                continue
            }

            safeURLs.append(standardized)
            sizes[path] = FileSystemScanner.allocatedSize(of: standardized)
        }

        guard !safeURLs.isEmpty else {
            return TrashResult(movedCount: 0, movedBytes: 0, failures: failures, movedURLs: [])
        }

        var mapping: [URL: URL] = [:]
        var recycleError: Error?

        do {
            mapping = try await withCheckedThrowingContinuation { continuation in
                NSWorkspace.shared.recycle(safeURLs) { newURLs, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: newURLs)
                    }
                }
            }
        } catch {
            recycleError = error
        }

        var movedCount = 0
        var movedBytes: Int64 = 0
        var movedURLs: [URL] = []

        for url in safeURLs {
            let path = url.path
            let wasMoved = mapping[url] != nil || !fileManager.fileExists(atPath: path)

            if wasMoved {
                movedCount += 1
                movedBytes += sizes[path] ?? 0
                movedURLs.append(url)
            } else {
                failures.append(
                    CleanFailure(
                        path: path,
                        reason: recycleError?.localizedDescription
                            ?? "The file couldn't be moved to the Trash."
                    )
                )
            }
        }

        return TrashResult(
            movedCount: movedCount,
            movedBytes: movedBytes,
            failures: failures,
            movedURLs: movedURLs
        )
    }
}
