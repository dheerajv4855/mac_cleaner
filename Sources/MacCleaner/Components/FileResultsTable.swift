import AppKit
import MacCleanerCore
import SwiftUI

enum FileSortOption: String, CaseIterable, Identifiable {
    case largest
    case oldest
    case newest
    case name

    var id: String { rawValue }

    var title: String {
        switch self {
        case .largest: return "Largest first"
        case .oldest: return "Oldest first"
        case .newest: return "Newest first"
        case .name: return "Name"
        }
    }

    func sorted(
        _ files: [ScannedFile],
        date: (ScannedFile) -> Date?
    ) -> [ScannedFile] {
        switch self {
        case .largest:
            return files.sorted { lhs, rhs in
                if lhs.size != rhs.size { return lhs.size > rhs.size }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
        case .oldest:
            return files.sorted { lhs, rhs in
                let left = date(lhs) ?? .distantFuture
                let right = date(rhs) ?? .distantFuture
                if left != right { return left < right }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
        case .newest:
            return files.sorted { lhs, rhs in
                let left = date(lhs) ?? .distantPast
                let right = date(rhs) ?? .distantPast
                if left != right { return left > right }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
        case .name:
            return files.sorted {
                $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
        }
    }
}

struct FileResultsTable: View {
    let files: [ScannedFile]
    let dateTitle: String
    let dateProvider: (ScannedFile) -> Date?
    @Binding var selection: Set<String>
    @Binding var sort: FileSortOption
    let onReveal: (ScannedFile) -> Void

    private var sortedFiles: [ScannedFile] {
        sort.sorted(files, date: dateProvider)
    }

    private var allSelected: Bool {
        !files.isEmpty && files.allSatisfy { selection.contains($0.id) }
    }

    private var allSelectedBinding: Binding<Bool> {
        Binding(
            get: { allSelected },
            set: { newValue in
                if newValue {
                    selection.formUnion(files.map(\.id))
                } else {
                    selection.subtract(files.map(\.id))
                }
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
                .opacity(0.6)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(sortedFiles.enumerated()), id: \.element.id) { index, file in
                        FileRow(
                            file: file,
                            date: dateProvider(file),
                            isSelected: selection.contains(file.id),
                            isAlternate: index.isMultiple(of: 2),
                            onToggle: { toggle(file) },
                            onReveal: { onReveal(file) }
                        )
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.automatic)
        }
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 2)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: allSelectedBinding)
                .toggleStyle(.checkbox)
                .labelsHidden()
                .frame(width: 18)

            Text("Name")
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("Kind")
                .frame(width: 58, alignment: .leading)

            Text(dateTitle)
                .frame(width: 92, alignment: .leading)

            Text("Size")
                .frame(width: 78, alignment: .trailing)

            Color.clear
                .frame(width: 24, height: 1)
        }
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.primary.opacity(0.025))
    }

    private func toggle(_ file: ScannedFile) {
        if selection.contains(file.id) {
            selection.remove(file.id)
        } else {
            selection.insert(file.id)
        }
    }
}

private struct FileRow: View {
    let file: ScannedFile
    let date: Date?
    let isSelected: Bool
    let isAlternate: Bool
    let onToggle: () -> Void
    let onReveal: () -> Void

    @State private var hovered = false

    var body: some View {
        HStack(spacing: 10) {
            Toggle(
                "",
                isOn: Binding(
                    get: { isSelected },
                    set: { newValue in
                        if newValue != isSelected {
                            onToggle()
                        }
                    }
                )
            )
            .toggleStyle(.checkbox)
            .labelsHidden()
            .frame(width: 18)

            Image(nsImage: NSWorkspace.shared.icon(forFile: file.url.path))
                .resizable()
                .interpolation(.high)
                .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(file.name)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)

                Text((file.directoryPath as NSString).abbreviatingWithTildeInPath)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(file.kind)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: 58, alignment: .leading)

            Text(DateFormat.short(date))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: 92, alignment: .leading)

            Text(ByteFormat.string(file.size))
                .font(.system(size: 11.5, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: 78, alignment: .trailing)

            Button(action: onReveal) {
                Image(systemName: "folder")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(hovered ? .primary : .secondary)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(hovered ? Color.primary.opacity(0.08) : Color.clear)
                    )
            }
            .buttonStyle(.plain)
            .help("Reveal in Finder")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
        .frame(minHeight: 52)
        .background(rowBackground)
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .onTapGesture(count: 2) {
            onReveal()
        }
        .contextMenu {
            Button("Reveal in Finder", action: onReveal)
            Button(isSelected ? "Deselect" : "Select", action: onToggle)
        }
    }

    private var rowBackground: Color {
        if isSelected {
            return Color.accentColor.opacity(0.10)
        }
        if hovered {
            return Color.primary.opacity(0.04)
        }
        if isAlternate {
            return Color.primary.opacity(0.022)
        }
        return Color.clear
    }
}
