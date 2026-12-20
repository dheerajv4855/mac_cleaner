import MacCleanerCore
import SwiftUI

struct UnusedFilesView: View {
    @EnvironmentObject private var model: AppModel
    @State private var sort: FileSortOption = .oldest
    @State private var showTrashConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PageHeader(
                title: "Unused Files",
                subtitle: "Review files that haven't been opened or modified in a while."
            ) {
                headerActions
            }

            filterBar

            if model.unusedState.isScanning {
                ProgressBanner(
                    title: "Scanning for unused files…",
                    progress: model.unusedProgress
                )
            }

            if model.lastUnusedScanDate == nil && !model.unusedState.isScanning {
                onboardingCard
            } else {
                summaryBar

                if model.unusedUnreadableCount > 0 {
                    InlineNotice(
                        text: "Some folders couldn't be read. Grant Full Disk Access from the sidebar for more complete results.",
                        icon: "lock.shield.fill",
                        color: .orange
                    )
                }

                if model.unusedFiles.isEmpty && !model.unusedState.isScanning {
                    emptyState
                } else {
                    FileResultsTable(
                        files: model.unusedFiles,
                        dateTitle: "Last used",
                        dateProvider: { $0.lastUsedDate },
                        selection: $model.selectedUnusedFileIDs,
                        sort: $sort,
                        onReveal: { file in
                            model.revealInFinder(file.url)
                        }
                    )
                    .frame(maxHeight: .infinity)
                }
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 28)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .alert("Move to Trash?", isPresented: $showTrashConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Move to Trash", role: .destructive) {
                model.trashSelectedUnusedFiles()
            }
        } message: {
            Text("This moves \(CountFormat.files(model.unusedSelectedFiles.count)) (\(ByteFormat.string(model.unusedSelectedBytes))) to the Trash. You can restore them from the Trash until you empty it.")
        }
    }

    private var headerActions: some View {
        HStack(spacing: 10) {
            if model.unusedState.isScanning {
                Button("Cancel Scan") {
                    model.cancelUnusedScan()
                }
                .buttonStyle(SoftButtonStyle())
            } else {
                Button {
                    model.scanUnusedFiles()
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: model.lastUnusedScanDate == nil ? "magnifyingglass" : "arrow.clockwise")
                        Text(model.lastUnusedScanDate == nil ? "Scan Unused Files" : "Scan Again")
                    }
                }
                .buttonStyle(PrimaryButtonStyle(tint: .teal))
                .disabled(model.isTrashing)
            }
        }
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.teal)

            Text("Not used in")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)

            Picker("Age", selection: $model.unusedDays) {
                Text("90 days").tag(90)
                Text("180 days").tag(180)
                Text("1 year").tag(365)
                Text("2 years").tag(730)
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 92)
            .disabled(model.unusedState.isScanning || model.isTrashing)

            Text("and larger than")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)

            Picker("Minimum size", selection: $model.unusedMinSize) {
                Text("10 MB").tag(Int64(10_000_000))
                Text("50 MB").tag(Int64(50_000_000))
                Text("100 MB").tag(Int64(100_000_000))
                Text("500 MB").tag(Int64(500_000_000))
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 84)
            .disabled(model.unusedState.isScanning || model.isTrashing)

            Spacer(minLength: 8)

            Text("Based on last opened or modified")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    private var onboardingCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.teal.opacity(0.12))
                    .frame(width: 62, height: 62)
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(.teal)
            }

            Text("Find files you've stopped using")
                .font(.system(size: 18, weight: .bold, design: .rounded))

            Text("Scan your home folder for files larger than \(ByteFormat.string(model.unusedMinSize)) that haven't been opened or modified in \(model.unusedDays) days. Hidden folders, app bundles, and dependency/build folders are skipped. Review the list before moving anything to the Trash.")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 520)

            Button {
                model.scanUnusedFiles()
            } label: {
                Label("Scan Unused Files", systemImage: "magnifyingglass")
            }
            .buttonStyle(PrimaryButtonStyle(tint: .teal))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .card(padding: 20, cornerRadius: 18)
    }

    private var summaryBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(ByteFormat.string(model.unusedTotalBytes)) in \(CountFormat.files(model.unusedFiles.count))")
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()

                Text(
                    model.unusedSelectedFiles.isEmpty
                        ? "Select files to move them to the Trash."
                        : "\(CountFormat.files(model.unusedSelectedFiles.count)) selected • \(ByteFormat.string(model.unusedSelectedBytes))"
                )
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            if !model.unusedFiles.isEmpty {
                Button("Select All") {
                    model.selectedUnusedFileIDs = Set(model.unusedFiles.map(\.id))
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Color.brandBlue)
                .disabled(model.isTrashing)

                Button("Deselect") {
                    model.selectedUnusedFileIDs.removeAll()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .disabled(model.selectedUnusedFileIDs.isEmpty || model.isTrashing)
            }

            Picker("Sort", selection: $sort) {
                ForEach(FileSortOption.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 122)
            .disabled(model.unusedFiles.isEmpty)

            if model.isTrashing {
                ProgressView()
                    .controlSize(.small)
            }

            Button {
                showTrashConfirmation = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "trash")
                    Text(
                        model.unusedSelectedFiles.isEmpty
                            ? "Move to Trash"
                            : "Move to Trash (\(ByteFormat.string(model.unusedSelectedBytes)))"
                    )
                }
            }
            .buttonStyle(DangerButtonStyle(horizontal: 13, vertical: 8))
            .disabled(model.unusedSelectedFiles.isEmpty || model.isTrashing)
            .opacity(model.unusedSelectedFiles.isEmpty ? 0.55 : 1)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.12))
                    .frame(width: 58, height: 58)
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(.green)
            }

            Text("No unused files found")
                .font(.system(size: 17, weight: .bold, design: .rounded))

            Text("No files larger than \(ByteFormat.string(model.unusedMinSize)) haven't been used in \(model.unusedDays) days. Try a longer time period or a smaller size.")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 470)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 40)
        .card(padding: 20, cornerRadius: 18)
    }
}
