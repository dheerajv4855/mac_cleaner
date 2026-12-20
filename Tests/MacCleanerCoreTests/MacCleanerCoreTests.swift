import Darwin
import Foundation
import Testing
@testable import MacCleanerCore

enum TestSupport {
    static func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("MacCleanerTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url.standardizedFileURL
    }

    @discardableResult
    static func writeFile(
        _ url: URL,
        bytes: Int = 1024,
        fill: UInt8 = 0xAB
    ) throws -> URL {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = Data(repeating: fill, count: bytes)
        try data.write(to: url)
        return url
    }

    static func setTimes(_ url: URL, access: Date, modify: Date) throws {
        var times = [
            timespec(tv_sec: Int(access.timeIntervalSince1970), tv_nsec: 0),
            timespec(tv_sec: Int(modify.timeIntervalSince1970), tv_nsec: 0)
        ]
        let result = utimensat(AT_FDCWD, url.path, &times, 0)
        if result != 0 {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
    }

    static func daysAgo(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
    }
}

@Suite("FileSystemScanner")
struct FileSystemScannerTests {
    @Test
    func allocatedSizeSumsRegularFilesAndSkipsSymlinks() throws {
        let root = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let fileA = try TestSupport.writeFile(root.appendingPathComponent("a.bin"), bytes: 10_000)
        let fileB = try TestSupport.writeFile(root.appendingPathComponent("nested/b.bin"), bytes: 20_000)
        let fileC = try TestSupport.writeFile(root.appendingPathComponent("nested/deep/c.bin"), bytes: 30_000)

        let outside = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: outside) }
        let outsideFile = try TestSupport.writeFile(outside.appendingPathComponent("outside.bin"), bytes: 100_000)
        try FileManager.default.createSymbolicLink(
            at: root.appendingPathComponent("link.bin"),
            withDestinationURL: outsideFile
        )

        let expected = [fileA, fileB, fileC].reduce(Int64(0)) {
            $0 + FileSystemScanner.allocatedSize(of: $1)
        }

        let usage = FileSystemScanner.allocatedSize(of: root, isCancelled: { false })
        #expect(usage.bytes == expected)
        #expect(usage.fileCount == 3)
    }

    @Test
    func allocatedSizeOfSingleFile() throws {
        let root = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let file = try TestSupport.writeFile(root.appendingPathComponent("one.bin"), bytes: 8_192)
        let size = FileSystemScanner.allocatedSize(of: file)
        #expect(size >= 8_192)
        #expect(size == FileSystemScanner.allocatedSize(of: root))
    }
}

@Suite("SafetyValidator")
struct SafetyValidatorTests {
    @Test
    func junkRootsMustBeInsideHomeAndNotProtected() throws {
        let home = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: home) }

        #expect(!SafetyValidator.isSafeJunkRoot(URL(fileURLWithPath: "/"), homeDirectory: home))
        #expect(!SafetyValidator.isSafeJunkRoot(home, homeDirectory: home))
        #expect(!SafetyValidator.isSafeJunkRoot(home.appendingPathComponent("Library"), homeDirectory: home))
        #expect(!SafetyValidator.isSafeJunkRoot(home.appendingPathComponent("Downloads"), homeDirectory: home))

        #expect(SafetyValidator.isSafeJunkRoot(home.appendingPathComponent("Library/Caches"), homeDirectory: home))
        #expect(SafetyValidator.isSafeJunkRoot(home.appendingPathComponent("Library/Logs"), homeDirectory: home))
        #expect(SafetyValidator.isSafeJunkRoot(home.appendingPathComponent(".Trash"), homeDirectory: home))
        #expect(SafetyValidator.isSafeJunkRoot(home.appendingPathComponent(".npm/_cacache"), homeDirectory: home))
    }

    @Test
    func personalFilesMustBeInsideHomeAndNotInLibraryOrTrash() throws {
        let home = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: home) }

        #expect(SafetyValidator.isSafePersonalFile(home.appendingPathComponent("Downloads/movie.mov"), homeDirectory: home))
        #expect(SafetyValidator.isSafePersonalFile(home.appendingPathComponent("Documents/report.pdf"), homeDirectory: home))
        #expect(!SafetyValidator.isSafePersonalFile(home, homeDirectory: home))
        #expect(!SafetyValidator.isSafePersonalFile(home.appendingPathComponent("Library/Caches/x"), homeDirectory: home))
        #expect(!SafetyValidator.isSafePersonalFile(home.appendingPathComponent(".Trash/old.txt"), homeDirectory: home))
        #expect(!SafetyValidator.isSafePersonalFile(URL(fileURLWithPath: "/tmp/x"), homeDirectory: home))
    }
}

@Suite("JunkScanner")
struct JunkScannerTests {
    private struct Fixture {
        let home: URL
        let categories: [JunkCategory]
        let cacheFile: URL
        let homebrewFile: URL
        let trashFile: URL
    }

    private func makeFixture() throws -> Fixture {
        let home = try TestSupport.makeTemporaryDirectory()
        let cacheFile = try TestSupport.writeFile(
            home.appendingPathComponent("Library/Caches/AppA/cache.bin"),
            bytes: 100_000
        )
        let homebrewFile = try TestSupport.writeFile(
            home.appendingPathComponent("Library/Caches/Homebrew/pkg.tar"),
            bytes: 50_000
        )
        _ = try TestSupport.writeFile(
            home.appendingPathComponent("Library/Logs/app.log"),
            bytes: 20_000
        )
        _ = try TestSupport.writeFile(
            home.appendingPathComponent("Library/Developer/Xcode/DerivedData/Proj/build.o"),
            bytes: 40_000
        )
        let trashFile = try TestSupport.writeFile(
            home.appendingPathComponent(".Trash/old.txt"),
            bytes: 10_000
        )
        _ = try TestSupport.writeFile(
            home.appendingPathComponent(".npm/_cacache/blob"),
            bytes: 30_000
        )
        _ = try TestSupport.writeFile(
            home.appendingPathComponent(".gradle/caches/module.jar"),
            bytes: 25_000
        )

        let categories = JunkCategory.defaultCategories(homeDirectory: home)
        return Fixture(
            home: home,
            categories: categories,
            cacheFile: cacheFile,
            homebrewFile: homebrewFile,
            trashFile: trashFile
        )
    }

    @Test
    func scanFindsJunkAndExcludesHomebrewFromUserCaches() throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture.home) }

        let result = JunkScanner.scan(categories: fixture.categories, homeDirectory: fixture.home)

        #expect(!result.wasCancelled)
        #expect(result.results.count == fixture.categories.count)

        let userCaches = try #require(result.results.first { $0.category.kind == .userCaches })
        #expect(userCaches.items.map(\.name) == ["AppA"])
        #expect(userCaches.totalBytes == FileSystemScanner.allocatedSize(of: fixture.cacheFile))

        let homebrew = try #require(result.results.first { $0.category.kind == .homebrewCache })
        #expect(homebrew.items.map(\.name) == ["pkg.tar"])
        #expect(homebrew.totalBytes == FileSystemScanner.allocatedSize(of: fixture.homebrewFile))

        let trash = try #require(result.results.first { $0.category.kind == .trash })
        #expect(trash.items.map(\.name) == ["old.txt"])
        #expect(trash.totalBytes == FileSystemScanner.allocatedSize(of: fixture.trashFile))

        let expectedTotal = result.results.reduce(Int64(0)) { $0 + $1.totalBytes }
        #expect(result.totalBytes == expectedTotal)
        #expect(result.totalBytes > 0)
    }

    @Test
    func cleanRemovesContentsKeepsRootsAndRespectsExclusions() throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture.home) }

        let scan = JunkScanner.scan(categories: fixture.categories, homeDirectory: fixture.home)
        let expectedFreed = scan.results
            .filter { $0.category.kind == .userCaches || $0.category.kind == .trash }
            .reduce(Int64(0)) { $0 + $1.totalBytes }

        let result = JunkScanner.clean(
            categoryIDs: [JunkCategoryKind.userCaches.rawValue, JunkCategoryKind.trash.rawValue],
            categories: fixture.categories,
            homeDirectory: fixture.home
        )

        #expect(result.failures.isEmpty, "Unexpected failures: \(result.failures.map(\.reason))")
        #expect(result.freedBytes == expectedFreed)
        #expect(result.removedCount == 2)
        #expect(
            result.cleanedCategoryIDs == Set(
                [JunkCategoryKind.userCaches.rawValue, JunkCategoryKind.trash.rawValue]
            )
        )

        #expect(FileManager.default.fileExists(atPath: fixture.home.appendingPathComponent("Library/Caches").path))
        #expect(FileManager.default.fileExists(atPath: fixture.home.appendingPathComponent(".Trash").path))
        #expect(!FileManager.default.fileExists(atPath: fixture.cacheFile.path))
        #expect(!FileManager.default.fileExists(atPath: fixture.trashFile.path))
        #expect(FileManager.default.fileExists(atPath: fixture.homebrewFile.path))
        #expect(
            FileManager.default.fileExists(
                atPath: fixture.home.appendingPathComponent("Library/Logs/app.log").path
            )
        )
    }

    @Test
    func cleanRefusesProtectedRoots() throws {
        let home = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: home) }

        let outsideFile = try TestSupport.writeFile(
            home.appendingPathComponent("Documents/keep.txt"),
            bytes: 1000
        )
        let badCategory = JunkCategory(
            kind: .userCaches,
            title: "Bad",
            subtitle: "Bad root",
            iconName: "xmark",
            roots: [home.appendingPathComponent("Documents")]
        )

        let scan = JunkScanner.scan(categories: [badCategory], homeDirectory: home)
        #expect(scan.totalBytes == 0)
        #expect(scan.results.first?.items.isEmpty ?? false)

        let clean = JunkScanner.clean(
            categoryIDs: [badCategory.id],
            categories: [badCategory],
            homeDirectory: home
        )
        #expect(clean.removedCount == 0)
        #expect(clean.freedBytes == 0)
        #expect(FileManager.default.fileExists(atPath: outsideFile.path))
    }
}

@Suite("FileScanner")
struct FileScannerTests {
    @Test
    func largeFileScanSkipsHiddenPackagesAndSymlinks() throws {
        let root = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let big = try TestSupport.writeFile(root.appendingPathComponent("big.bin"), bytes: 500_000)
        let small = try TestSupport.writeFile(root.appendingPathComponent("small.bin"), bytes: 10_000)
        let nested = try TestSupport.writeFile(root.appendingPathComponent("sub/nested.dat"), bytes: 300_000)
        let hidden = try TestSupport.writeFile(root.appendingPathComponent(".hidden/secret.bin"), bytes: 600_000)
        let packaged = try TestSupport.writeFile(root.appendingPathComponent("App.app/Contents/big.dat"), bytes: 700_000)
        let dependency = try TestSupport.writeFile(
            root.appendingPathComponent("project/node_modules/pkg/big.bin"),
            bytes: 800_000
        )
        let buildOutput = try TestSupport.writeFile(
            root.appendingPathComponent("project/build/output.bin"),
            bytes: 800_000
        )
        try FileManager.default.createSymbolicLink(
            at: root.appendingPathComponent("link.bin"),
            withDestinationURL: big
        )

        let result = FileScanner.scan(
            criteria: FileScanCriteria(
                root: root,
                minimumSize: 100_000,
                olderThanDays: nil,
                skipsHiddenFiles: true,
                skipsPackageDescendants: true
            )
        )

        #expect(!result.wasCancelled)
        #expect(Set(result.files.map(\.name)) == Set(["big.bin", "nested.dat"]))
        #expect(!result.files.contains { $0.name == "small.bin" })
        #expect(!result.files.contains { $0.name == "secret.bin" })
        #expect(!result.files.contains { $0.name == "big.dat" })
        #expect(!result.files.contains { $0.name == "link.bin" })
        #expect(!result.files.contains { $0.url.path.contains("node_modules") })
        #expect(!result.files.contains { $0.url.path.contains("/build/") })
        #expect(result.scannedFileCount > 0)

        #expect(result.files.first?.size == FileSystemScanner.allocatedSize(of: big))
        #expect(result.files.last?.size == FileSystemScanner.allocatedSize(of: nested))
        #expect(FileManager.default.fileExists(atPath: small.path))
        #expect(FileManager.default.fileExists(atPath: hidden.path))
        #expect(FileManager.default.fileExists(atPath: packaged.path))
        #expect(FileManager.default.fileExists(atPath: dependency.path))
        #expect(FileManager.default.fileExists(atPath: buildOutput.path))
    }

    @Test
    func unusedFileScanUsesLastAccessOrModificationDate() throws {
        let root = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let oldDate = TestSupport.daysAgo(400)
        let oldFile = try TestSupport.writeFile(root.appendingPathComponent("old.dat"), bytes: 200_000)
        let newFile = try TestSupport.writeFile(root.appendingPathComponent("new.dat"), bytes: 200_000)
        let oldSmall = try TestSupport.writeFile(root.appendingPathComponent("old-small.dat"), bytes: 1_000)

        try TestSupport.setTimes(oldFile, access: oldDate, modify: oldDate)
        try TestSupport.setTimes(oldSmall, access: oldDate, modify: oldDate)

        let result = FileScanner.scan(
            criteria: FileScanCriteria(
                root: root,
                minimumSize: 50_000,
                olderThanDays: 180,
                skipsHiddenFiles: true,
                skipsPackageDescendants: true
            )
        )

        #expect(result.files.map(\.name) == ["old.dat"])
        #expect(result.totalBytes == FileSystemScanner.allocatedSize(of: oldFile))

        let lastUsed = try #require(result.files.first?.lastUsedDate)
        #expect(abs(lastUsed.timeIntervalSince1970 - oldDate.timeIntervalSince1970) < 2)

        #expect(FileManager.default.fileExists(atPath: newFile.path))
        #expect(FileManager.default.fileExists(atPath: oldSmall.path))
    }
}

@Suite("TrashService")
struct TrashServiceTests {
    @Test
    @MainActor
    func rejectsProtectedAndMissingFilesWithoutTouchingTrash() async throws {
        let home = try TestSupport.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: home) }

        let protected = home.appendingPathComponent("Library/Caches/example")
        let missing = home.appendingPathComponent("Downloads/missing.mov")

        let result = await TrashService.moveToTrash([protected, missing], homeDirectory: home)

        #expect(result.movedCount == 0)
        #expect(result.movedBytes == 0)
        #expect(result.failures.count == 2)
        #expect(result.movedURLs.isEmpty)
    }
}
