import Foundation

public enum SafetyValidator {
    public static func normalizedPath(_ url: URL) -> String {
        let path = url.standardizedFileURL.path
        if path.count > 1 && path.hasSuffix("/") {
            return String(path.dropLast())
        }
        return path
    }

    public static func isPath(_ path: String, inside root: String) -> Bool {
        if path == root { return true }
        let prefix = root.hasSuffix("/") ? root : root + "/"
        return path.hasPrefix(prefix)
    }

    public static func isExcluded(_ url: URL, excludedRoots: [URL]) -> Bool {
        let path = normalizedPath(url)
        return excludedRoots.contains { excluded in
            isPath(path, inside: normalizedPath(excluded))
        }
    }

    public static func isSafeJunkRoot(_ root: URL, homeDirectory: URL) -> Bool {
        let home = normalizedPath(homeDirectory)
        let path = normalizedPath(root)

        guard path != "/", path != home, isPath(path, inside: home) else {
            return false
        }

        let protectedRoots = [
            home,
            home + "/Library",
            home + "/Desktop",
            home + "/Documents",
            home + "/Downloads",
            home + "/Movies",
            home + "/Music",
            home + "/Pictures",
            home + "/Public",
            home + "/Applications"
        ]

        return !protectedRoots.contains(path)
    }

    public static func isSafePersonalFile(_ url: URL, homeDirectory: URL) -> Bool {
        let home = normalizedPath(homeDirectory)
        let path = normalizedPath(url)

        guard path != home, isPath(path, inside: home) else {
            return false
        }

        if isPath(path, inside: home + "/Library") {
            return false
        }

        if isPath(path, inside: home + "/.Trash") {
            return false
        }

        return true
    }
}
