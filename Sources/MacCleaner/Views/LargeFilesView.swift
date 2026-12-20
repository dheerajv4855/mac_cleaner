import MacCleanerCore
import SwiftUI

struct LargeFilesView: View {
    @EnvironmentObject private var model: AppModel
    @State private var sort: FileSortOption = .largest
    @State private var showTrashConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PageHeader(
                title: "Large Files",
                subtitle: "Find big files worth reviewing. Nothing is removed without your confirmation."
            ) {
                headerActions
            }

            filterBar

            if model.largeState.isScanning {
                ProgressBanner(
                    title: "Scanning for large files…",
                    progress: model.largeProgress
                )
            }

            if model.lastLargeScanDate == nil && !model.largeState.isScanning {
                onboardingCard
            } else {
                summaryBar

                if model.largeUnreadableCount > 0 {
                    InlineNotice(
                        text: "Some folders couldn't be read. Grant Full Disk Access from the sidebar for more complete results.",
                        icon: "lock.shield.fill",
                        color: .orange
                    )
                }

                if model.largeFiles.isEmpty && !model.largeState.isScanning {
                    emptyState
                } else {
                    FileResultsTable(
                        files: model.largeFiles,
                        dateTitle: "Modified",
                        dateProvider: { $0.modifiedDate },
                        selection: $model.selectedLargeFileIDs,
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
                model.trashSelectedLargeFiles()
            }
        } message: {
            Text("This moves \(CountFormat.files(model.largeSelectedFiles.count)) (\(ByteFormat.string(model.largeSelectedBytes))) to the Trash. You can restore them from the Trash until you empty it.")
        }
    }

    private var headerActions: some View {
        HStack(spacing: 10) {
            if model.largeState.isScanning {
                Button("Cancel Scan") {
                    model.cancelLargeScan()
                }
                .buttonStyle(SoftButtonStyle())
            } else {
                Button {
                    model.scanLargeFiles()
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: model.lastLargeScanDate == nil ? "magnifyingglass" : "arrow.clockwise")
                        Text(model.lastLargeScanDate == nil ? "Scan Large Files" : "Scan Again")
                    }
                }
                .buttonStyle(PrimaryButtonStyle(tint: .purple))
                .disabled(model.isTrashing)
            }
        }
    }

    private var filterBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal.decrease.circle.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.purple)

            Text("Show files larger than")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)

            Picker("Minimum file size", selection: $model.largeMinSize) {
                Text("50 MB").tag(Int64(50_000_000))
                Text("100 MB").tag(Int64(100_000_000))
                Text("250 MB").tag(Int64(250_000_000))
                Text("500 MB").tag(Int64(500_000_000))
                Text("1 GB").tag(Int64(1_000_000_000))
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 92)
            .disabled(model.largeState.isScanning || model.isTrashing)

            Spacer(minLength: 8)

            if let lastScan = model.lastLargeScanDate {
                Text("Scanned \(DateFormat.relative(lastScan))")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } else {
                Text("Hidden, package, and build folders are skipped")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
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
                    .fill(Color.purple.opacity(0.12))
                    .frame(width: 62, height: 62)
                Image(systemName: "externaldrive.fill")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(.purple)
            }

            Text("Find large files")
                .font(.system(size: 18, weight: .bold, design: .rounded))

            Text("Scan your home folder for files larger than \(ByteFormat.string(model.largeMinSize)). Hidden folders, app bundles, and dependency/build folders are skipped, and nothing moves to the Trash until you confirm.")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 500)

            Button {
                model.scanLargeFiles()
            } label: {
                Label("Scan Large Files", systemImage: "magnifyingglass")
            }
            .buttonStyle(PrimaryButtonStyle(tint: .purple))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .card(padding: 20, cornerRadius: 18)
    }

    private var summaryBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(ByteFormat.string(model.largeTotalBytes)) in \(CountFormat.files(model.largeFiles.count))")
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()

                Text(
                    model.largeSelectedFiles.isEmpty
                        ? "Select files to move them to the Trash."
                        : "\(CountFormat.files(model.largeSelectedFiles.count)) selected • \(ByteFormat.string(model.largeSelectedBytes))"
                )
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            if !model.largeFiles.isEmpty {
                Button("Select All") {
                    model.selectedLargeFileIDs = Set(model.largeFiles.map(\.id))
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Color.brandBlue)
                .disabled(model.isTrashing)

                Button("Deselect") {
                    model.selectedLargeFileIDs.removeAll()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .disabled(model.selectedLargeFileIDs.isEmpty || model.isTrashing)
            }

            Picker("Sort", selection: $sort) {
                ForEach(FileSortOption.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 122)
            .disabled(model.largeFiles.isEmpty)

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
                        model.largeSelectedFiles.isEmpty
                            ? "Move to Trash"
                            : "Move to Trash (\(ByteFormat.string(model.largeSelectedBytes)))"
                    )
                }
            }
            .buttonStyle(DangerButtonStyle(horizontal: 13, vertical: 8))
            .disabled(model.largeSelectedFiles.isEmpty || model.isTrashing)
            .opacity(model.largeSelectedFiles.isEmpty ? 0.55 : 1)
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

            Text("No large files found")
                .font(.system(size: 17, weight: .bold, design: .rounded))

            Text("No files larger than \(ByteFormat.string(model.largeMinSize)) were found. Try a smaller threshold to look for more files.")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 40)
        .card(padding: 20, cornerRadius: 18)
    }
}
