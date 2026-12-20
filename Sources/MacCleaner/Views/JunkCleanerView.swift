import AppKit
import MacCleanerCore
import SwiftUI

struct JunkCleanerView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showCleanConfirmation = false
    @State private var expandedCategoryIDs: Set<String> = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(
                    title: "Junk Cleaner",
                    subtitle: "Clean caches, logs, and build data that apps can rebuild."
                ) {
                    headerActions
                }

                if model.isCleaningJunk {
                    ProgressBanner(
                        title: "Cleaning selected junk…",
                        progress: model.junkProgress
                    )
                } else if model.junkState.isScanning {
                    ProgressBanner(
                        title: "Scanning for junk…",
                        progress: model.junkProgress
                    )
                }

                if model.lastJunkScanDate == nil {
                    if model.junkState.isScanning {
                        scanningPlaceholder
                    } else {
                        onboardingCard
                    }
                } else {
                    summaryCard
                }

                if !model.junkErrorMessages.isEmpty || model.junkSkippedCount > 0 {
                    InlineNotice(
                        text: "Some items couldn't be read. Grant Full Disk Access from the sidebar for more complete results.",
                        icon: "lock.shield.fill",
                        color: .orange
                    )
                }

                if model.lastJunkScanDate != nil {
                    categoryList
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 32)
            .frame(maxWidth: 1200, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .alert("Clean selected junk?", isPresented: $showCleanConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Clean Junk", role: .destructive) {
                model.cleanSelectedJunk()
            }
        } message: {
            Text(cleanConfirmationMessage)
        }
    }

    private var headerActions: some View {
        HStack(spacing: 10) {
            if model.junkState.isScanning {
                Button("Cancel Scan") {
                    model.cancelJunkScan()
                }
                .buttonStyle(SoftButtonStyle())
            } else {
                Button {
                    model.scanJunk()
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: model.lastJunkScanDate == nil ? "sparkles" : "arrow.clockwise")
                        Text(model.lastJunkScanDate == nil ? "Scan for Junk" : "Scan Again")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.isCleaningJunk)
            }
        }
    }

    private var onboardingCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.12))
                    .frame(width: 62, height: 62)
                Image(systemName: "sparkles")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.orange)
            }

            Text("Find junk worth removing")
                .font(.system(size: 18, weight: .bold, design: .rounded))

            Text("Scan caches, logs, Xcode build data, and other temporary files. You review the list before anything is removed.")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                model.scanJunk()
            } label: {
                Label("Scan for Junk", systemImage: "sparkles")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .card(padding: 20, cornerRadius: 18)
    }

    private var scanningPlaceholder: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.regular)

            Text("Scanning for junk…")
                .font(.system(size: 17, weight: .bold, design: .rounded))

            Text("Caches, logs, and build data are being measured. Results will appear as soon as the scan completes.")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .card(padding: 20, cornerRadius: 18)
    }

    private var summaryCard: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.12))
                    .frame(width: 54, height: 54)
                Image(systemName: "sparkles")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.orange)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("\(ByteFormat.string(model.junkTotalBytes)) of junk found")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .monospacedDigit()

                Text(summarySubtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            Button {
                showCleanConfirmation = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "trash")
                    Text("Clean Selected (\(ByteFormat.string(model.junkSelectedBytes)))")
                }
            }
            .buttonStyle(DangerButtonStyle())
            .disabled(
                model.junkSelectedItemCount == 0
                    || model.isCleaningJunk
                    || model.junkState.isScanning
            )
            .opacity(model.junkSelectedItemCount == 0 ? 0.55 : 1)
        }
        .card(padding: 20, cornerRadius: 18)
    }

    private var summarySubtitle: String {
        if model.junkState.isScanning {
            return "Scanning… results will appear when the scan completes."
        }

        if model.junkTotalItems == 0 {
            return "Nothing to clean right now. Your caches and logs look tidy."
        }

        if model.junkSelectedItemCount > 0 {
            return "\(CountFormat.items(model.junkTotalItems)) found. \(CountFormat.items(model.junkSelectedItemCount)) selected (\(ByteFormat.string(model.junkSelectedBytes)))."
        }

        return "\(CountFormat.items(model.junkTotalItems)) found. Select categories below to clean."
    }

    private var categoryList: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("Categories")
                    .font(.system(size: 15, weight: .semibold))

                Spacer()

                Button("Select Recommended") {
                    model.selectedJunkCategoryIDs = Set(
                        model.junkCategories
                            .filter(\.isRecommended)
                            .filter { !(model.junkResults[$0.id]?.isEmpty ?? true) }
                            .map(\.id)
                    )
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Color.brandBlue)

                Text("•")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)

                Button("Deselect All") {
                    model.selectedJunkCategoryIDs.removeAll()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 2)

            VStack(spacing: 10) {
                ForEach(model.junkCategories) { category in
                    JunkCategoryRow(
                        category: category,
                        result: model.junkResults[category.id],
                        isSelected: selectionBinding(for: category),
                        isExpanded: expandedCategoryIDs.contains(category.id),
                        onToggleExpand: {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                if expandedCategoryIDs.contains(category.id) {
                                    expandedCategoryIDs.remove(category.id)
                                } else {
                                    expandedCategoryIDs.insert(category.id)
                                }
                            }
                        },
                        onReveal: { url in
                            model.revealInFinder(url)
                        }
                    )
                }
            }
        }
    }

    private func selectionBinding(for category: JunkCategory) -> Binding<Bool> {
        Binding(
            get: {
                let isEmpty = model.junkResults[category.id]?.isEmpty ?? true
                return !isEmpty && model.selectedJunkCategoryIDs.contains(category.id)
            },
            set: { newValue in
                if newValue {
                    model.selectedJunkCategoryIDs.insert(category.id)
                } else {
                    model.selectedJunkCategoryIDs.remove(category.id)
                }
            }
        )
    }

    private var cleanConfirmationMessage: String {
        var message = "This permanently removes \(CountFormat.items(model.junkSelectedItemCount)) (\(ByteFormat.string(model.junkSelectedBytes))) from the selected categories. Apps will rebuild these files as needed. This can't be undone."
        if model.selectedJunkCategoryIDs.contains(JunkCategoryKind.trash.rawValue) {
            message += " Items currently in the Trash will be permanently deleted."
        }
        return message
    }
}

private struct JunkCategoryRow: View {
    let category: JunkCategory
    let result: JunkCategoryResult?
    @Binding var isSelected: Bool
    let isExpanded: Bool
    let onToggleExpand: () -> Void
    let onReveal: (URL) -> Void

    private var itemCount: Int { result?.itemCount ?? 0 }
    private var isEmpty: Bool { result?.isEmpty ?? true }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Toggle("", isOn: $isSelected)
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                    .disabled(result == nil || isEmpty)
                    .opacity(result == nil || isEmpty ? 0.45 : 1)

                IconTile(icon: category.iconName, color: category.tint, size: 40)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Text(category.title)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)

                        if category.isRecommended {
                            PillLabel(text: "Recommended", color: category.tint)
                        }
                    }

                    Text(category.subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 10)

                trailingStatus

                if !isEmpty {
                    Button(action: onToggleExpand) {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                            .frame(width: 26, height: 26)
                            .background(
                                Circle()
                                    .fill(Color.primary.opacity(0.055))
                            )
                    }
                    .buttonStyle(.plain)
                    .help(isExpanded ? "Hide items" : "Show items")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)

            if isExpanded {
                Divider()
                    .opacity(0.55)
                    .padding(.horizontal, 16)

                expandedContent
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 14)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    isSelected ? category.tint.opacity(0.28) : Color.primary.opacity(0.07),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.035), radius: 7, x: 0, y: 2)
    }

    @ViewBuilder
    private var trailingStatus: some View {
        if let result {
            if result.isEmpty {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.green)
                    Text("Clean")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .frame(minWidth: 96, alignment: .trailing)
            } else {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(ByteFormat.string(result.totalBytes))
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(CountFormat.items(result.itemCount))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                .frame(minWidth: 96, alignment: .trailing)
            }
        } else {
            Text("Not scanned")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .frame(minWidth: 96, alignment: .trailing)
        }
    }

    private var expandedContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let result {
                let topItems = Array(result.items.prefix(8))

                VStack(spacing: 0) {
                    ForEach(Array(topItems.enumerated()), id: \.element.id) { index, item in
                        HStack(spacing: 9) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                                .resizable()
                                .interpolation(.high)
                                .frame(width: 20, height: 20)

                            Text(item.name)
                                .font(.system(size: 11.5, weight: .medium))
                                .lineLimit(1)
                                .truncationMode(.middle)

                            Spacer(minLength: 8)

                            Text(ByteFormat.string(item.size))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()

                            Button {
                                onReveal(item.url)
                            } label: {
                                Image(systemName: "folder")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 22, height: 22)
                            }
                            .buttonStyle(.plain)
                            .help("Reveal in Finder")
                        }
                        .padding(.vertical, 5)

                        if index < topItems.count - 1 {
                            Divider()
                                .opacity(0.35)
                        }
                    }
                }

                if result.items.count > topItems.count {
                    Text("+ \(result.items.count - topItems.count) more items")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }

                if let error = result.errorMessage {
                    InlineNotice(
                        text: "Some items couldn't be read: \(error)",
                        icon: "exclamationmark.triangle.fill",
                        color: .orange
                    )
                }

                Label {
                    Text(category.safetyNote + (result.skippedCount > 0 ? " \(result.skippedCount) item(s) were skipped." : ""))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(category.tint)
                }
            } else {
                Text("Run a scan to inspect this category.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
        }
    }
}
