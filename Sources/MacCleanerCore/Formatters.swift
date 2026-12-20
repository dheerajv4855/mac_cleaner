import Foundation

public enum ByteFormat {
    public static func string(_ bytes: Int64) -> String {
        if bytes <= 0 {
            return "0 B"
        }

        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB, .useTB]
        formatter.isAdaptive = true
        formatter.includesUnit = true
        formatter.includesCount = true
        formatter.zeroPadsFractionDigits = false
        return formatter.string(fromByteCount: max(0, bytes))
    }

    public static func string(_ bytes: Int) -> String {
        string(Int64(bytes))
    }
}

public enum CountFormat {
    public static func items(_ count: Int) -> String {
        count == 1 ? "1 item" : "\(count) items"
    }

    public static func files(_ count: Int) -> String {
        count == 1 ? "1 file" : "\(count) files"
    }
}

public enum DateFormat {
    public static func short(_ date: Date?) -> String {
        guard let date else { return "Unknown" }
        return date.formatted(.dateTime.month(.abbreviated).day().year())
    }

    public static func relative(_ date: Date?) -> String {
        guard let date else { return "Unknown" }

        let seconds = Date().timeIntervalSince(date)

        if seconds < 60 {
            return "just now"
        }
        if seconds < 3_600 {
            return "\(Int(seconds / 60))m ago"
        }
        if seconds < 86_400 {
            return "\(Int(seconds / 3_600))h ago"
        }
        if seconds < 7 * 86_400 {
            return "\(Int(seconds / 86_400))d ago"
        }

        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}
