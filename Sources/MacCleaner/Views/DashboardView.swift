import MacCleanerCore
import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var model: AppModel

    private var isScanning: Bool {
        model.junkState.isScanning || model.largeState.isScanning || model.unusedState.isScanning
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Color.clear
                        .frame(height: 0)
                        .id("dashboard-top")

                    PageHeader(
                        title: "Dashboard",
                        subtitle: "See what's taking up space and reclaim it safely."
                    ) {
                        HStack(spacing: 10) {
                            Button {
                                model.refreshDiskInfo()
                            } label: {
                                Label("Refresh", systemImage: "arrow.clockwise")
                            }
                            .buttonStyle(SoftButtonStyle())

                            Button {
                                model.smartScan()
                            } label: {
                                HStack(spacing: 7) {
                                    if isScanning {
                                        ProgressView()
                                            .controlSize(.small)
                                            .tint(.white)
                                    } else {
                                        Image(systemName: "sparkles")
                                    }
                                    Text(isScanning ? "Scanning…" : "Smart Scan")
                                }
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(isScanning)
                        }
                    }

                    storageHero

                    if isScanning {
                        scanningStrip
                            .transition(.opacity)
                    }

                    statGrid

                    HStack(alignment: .top, spacing: 18) {
                        junkBreakdownCard
                        sessionCard
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 28)
                .padding(.bottom, 32)
                .frame(maxWidth: 1200, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .onChange(of: isScanning) { _, scanning in
                guard !scanning else { return }
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo("dashboard-top", anchor: .top)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: isScanning)
        }
    }

    // MARK: - Storage hero

    private var storageHero: some View {
        HStack(spacing: 28) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.07), lineWidth: 17)

                Circle()
                    .trim(from: 0, to: max(0.003, model.diskInfo.usedFraction))
                    .stroke(
                        AngularGradient(
                            colors: [.brandBlue, .brandTeal, .brandBlue],
                            center: .center,
                            startAngle: .degrees(0),
                            endAngle: .degrees(360)
                        ),
                        style: StrokeStyle(lineWidth: 17, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.6), value: model.diskInfo.usedFraction)

                VStack(spacing: 0) {
                    Text("\(Int((model.diskInfo.usedFraction * 100).rounded()))%")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("used")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 142, height: 142)

            VStack(alignment: .leading, spacing: 13) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.diskInfo.volumeName)
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .lineLimit(1)
                        Text("\(ByteFormat.string(model.diskInfo.usedBytes)) used of \(ByteFormat.string(model.diskInfo.totalBytes))")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 8)

                    PillLabel(
                        text: "\(ByteFormat.string(model.diskInfo.availableBytes)) free",
                        icon: "arrow.down.circle.fill",
                        color: .brandTeal
                    )
                }

                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.primary.opacity(0.07))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [.brandBlue, .brandTeal],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(8, proxy.size.width * model.diskInfo.usedFraction))
                    }
                }
                .frame(height: 9)

                HStack(alignment: .bottom, spacing: 22) {
                    legend(color: .brandBlue, title: "Used", value: ByteFormat.string(model.diskInfo.usedBytes))
                    legend(color: .brandTeal, title: "Available", value: ByteFormat.string(model.diskInfo.availableBytes))

                    Spacer(minLength: 8)

                    if model.junkTotalBytes > 0 {
                        Button {
                            model.selectedSection = .junk
                        } label: {
                            HStack(spacing: 4) {
                                Text("\(ByteFormat.string(model.junkTotalBytes)) junk found")
                                Image(systemName: "arrow.right")
                            }
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(Color.brandBlue)
                        }
                        .buttonStyle(.plain)
                    } else if model.lastJunkScanDate == nil {
                        Text("Run a Smart Scan to find files you can safely remove.")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    } else {
                        Label("No junk found yet", systemImage: "checkmark.circle.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.green)
                    }
                }
            }
        }
        .card(padding: 24, cornerRadius: 22)
    }

    private func legend(color: Color, title: String, value: String) -> some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 12.5, weight: .semibold))
                    .monospacedDigit()
            }
        }
    }

    // MARK: - Scan progress

    private var scanningStrip: some View {
        HStack(spacing: 12) {
            if model.junkState.isScanning {
                ScanMiniProgress(title: "Junk", progress: model.junkProgress)
            }
            if model.largeState.isScanning {
                ScanMiniProgress(title: "Large files", progress: model.largeProgress)
            }
            if model.unusedState.isScanning {
                ScanMiniProgress(title: "Unused files", progress: model.unusedProgress)
            }
        }
    }

    // MARK: - Stat cards

    private var statGrid: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 170), spacing: 14)],
            spacing: 14
        ) {
            StatCard(
                title: "Junk Found",
                value: model.lastJunkScanDate == nil ? "—" : ByteFormat.string(model.junkTotalBytes),
                subtitle: model.lastJunkScanDate == nil
                    ? "Caches, logs, and more"
                    : "\(CountFormat.items(model.junkTotalItems)) found",
                icon: "sparkles",
                color: .orange
            ) {
                model.selectedSection = .junk
            }

            StatCard(
                title: "Large Files",
                value: model.lastLargeScanDate == nil ? "—" : ByteFormat.string(model.largeTotalBytes),
                subtitle: model.lastLargeScanDate == nil
                    ? "Files over \(ByteFormat.string(model.largeMinSize))"
                    : "\(CountFormat.files(model.largeFiles.count)) over \(ByteFormat.string(model.largeMinSize))",
                icon: "externaldrive.fill",
                color: .purple
            ) {
                model.selectedSection = .largeFiles
            }

            StatCard(
                title: "Unused Files",
                value: model.lastUnusedScanDate == nil ? "—" : ByteFormat.string(model.unusedTotalBytes),
                subtitle: model.lastUnusedScanDate == nil
                    ? "Not used in \(model.unusedDays) days"
                    : "\(CountFormat.files(model.unusedFiles.count)) not used in \(model.unusedDays) days",
                icon: "clock.arrow.circlepath",
                color: .teal
            ) {
                model.selectedSection = .unusedFiles
            }

            StatCard(
                title: "Freed This Session",
                value: ByteFormat.string(model.sessionFreedBytes),
                subtitle: model.sessionTrashedBytes > 0
                    ? "\(ByteFormat.string(model.sessionTrashedBytes)) moved to Trash"
                    : "\(CountFormat.items(model.sessionCleanedCount)) cleaned",
                icon: "arrow.down.circle.fill",
                color: .green
            ) {
                model.selectedSection = .junk
            }
        }
    }

    // MARK: - Junk breakdown

    private var junkBreakdownCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Junk breakdown")
                        .font(.system(size: 15, weight: .semibold))
                    Text(
                        model.lastJunkScanDate == nil
                            ? "Run a scan to see what can be cleaned."
                            : "\(ByteFormat.string(model.junkTotalBytes)) across \(CountFormat.items(model.junkTotalItems))"
                    )
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Button("Open Junk Cleaner") {
                    model.selectedSection = .junk
                }
                .buttonStyle(SoftButtonStyle(tint: .brandBlue, horizontal: 11, vertical: 6))
            }

            if model.junkBreakdown.isEmpty {
                HStack(spacing: 12) {
                    IconTile(icon: "sparkles", color: .orange, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No junk scan yet")
                            .font(.system(size: 12.5, weight: .semibold))
                        Text("Caches, logs, Xcode data, and more can be cleaned safely.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Button("Scan Now") {
                        model.scanJunk()
                    }
                    .buttonStyle(SoftButtonStyle(tint: .brandBlue, horizontal: 11, vertical: 6))
                }
                .padding(.vertical, 10)
            } else {
                let maximum = max(model.junkBreakdown.first?.totalBytes ?? 0, 1)

                VStack(spacing: 12) {
                    ForEach(Array(model.junkBreakdown.prefix(5))) { result in
                        Button {
                            model.selectedSection = .junk
                            model.selectedJunkCategoryIDs.insert(result.category.id)
                        } label: {
                            HStack(spacing: 11) {
                                IconTile(
                                    icon: result.category.iconName,
                                    color: result.category.tint,
                                    size: 34
                                )

                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 8) {
                                        Text(result.category.title)
                                            .font(.system(size: 12.5, weight: .medium))
                                            .lineLimit(1)
                                        Spacer(minLength: 4)
                                        Text(ByteFormat.string(result.totalBytes))
                                            .font(.system(size: 12, weight: .semibold))
                                            .monospacedDigit()
                                    }

                                    GeometryReader { proxy in
                                        ZStack(alignment: .leading) {
                                            Capsule()
                                                .fill(Color.primary.opacity(0.06))
                                            Capsule()
                                                .fill(result.category.tint.gradient)
                                                .frame(
                                                    width: max(
                                                        4,
                                                        proxy.size.width * CGFloat(result.totalBytes) / CGFloat(maximum)
                                                    )
                                                )
                                        }
                                    }
                                    .frame(height: 5)
                                }

                                Text(CountFormat.items(result.itemCount))
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 58, alignment: .trailing)
                                    .lineLimit(1)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    if model.junkBreakdown.count > 5 {
                        Text("+ \(model.junkBreakdown.count - 5) more categories")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .card(padding: 20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Session

    private var sessionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("This session")
                    .font(.system(size: 15, weight: .semibold))
                Text("Your cleanup activity on this Mac")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                SessionMetric(
                    value: ByteFormat.string(model.sessionFreedBytes),
                    label: "Freed",
                    icon: "arrow.down.circle.fill",
                    color: .green
                )
                SessionMetric(
                    value: ByteFormat.string(model.sessionTrashedBytes),
                    label: "In Trash",
                    icon: "trash.fill",
                    color: .orange
                )
                SessionMetric(
                    value: "\(model.sessionCleanedCount)",
                    label: "Cleaned",
                    icon: "checkmark.circle.fill",
                    color: .brandBlue
                )
            }

            Divider()
                .opacity(0.5)

            if model.recentActivity.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("You're in control", systemImage: "hand.raised.fill")
                        .font(.system(size: 12.5, weight: .semibold))
                    Text("Personal files are moved to the Trash and can be restored. Junk is only removed after you confirm.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(model.recentActivity.prefix(4))) { item in
                        HStack(spacing: 9) {
                            Image(systemName: item.kind == .cleaned ? "sparkles" : "trash.fill")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(item.kind == .cleaned ? .green : .orange)
                                .frame(width: 22, height: 22)
                                .background(
                                    Circle()
                                        .fill((item.kind == .cleaned ? Color.green : Color.orange).opacity(0.12))
                                )

                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title)
                                    .font(.system(size: 11.5, weight: .medium))
                                Text(item.detail)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 4)

                            Text(DateFormat.relative(item.date))
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        }
        .card(padding: 20)
        .frame(width: 330)
    }
}

private struct StatCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let color: Color
    let action: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    IconTile(icon: icon, color: color, size: 36)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.tertiary)
                        .opacity(hovered ? 1 : 0.55)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(value)
                        .font(.system(size: 25, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                        .monospacedDigit()
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 152, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        hovered ? color.opacity(0.35) : Color.primary.opacity(0.07),
                        lineWidth: 1
                    )
            )
            .shadow(color: Color.black.opacity(hovered ? 0.08 : 0.04), radius: hovered ? 12 : 8, x: 0, y: 3)
            .animation(.easeOut(duration: 0.15), value: hovered)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

private struct SessionMetric: View {
    let value: String
    let label: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(color)
                Text(value)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .monospacedDigit()
            }
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
    }
}

private struct ScanMiniProgress: View {
    let title: String
    let progress: ScanProgress

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                Spacer(minLength: 4)
                if progress.scannedFiles > 0 {
                    Text("\(progress.scannedFiles.formatted(.number.grouping(.never))) files")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }

            if let fraction = progress.fraction {
                ProgressView(value: fraction)
                    .progressViewStyle(.linear)
                    .tint(Color.brandBlue)
            } else {
                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(Color.brandBlue)
            }

            Text(progress.message.isEmpty ? "Scanning…" : progress.message)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }
}
