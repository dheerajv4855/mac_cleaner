import MacCleanerCore
import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showPermissions = false

    var body: some View {
        VStack(spacing: 0) {
            header

            List(selection: $model.selectedSection) {
                ForEach(SidebarSection.allCases) { section in
                    SidebarRow(section: section, badge: badge(for: section))
                        .tag(section)
                        .listRowInsets(EdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 8))
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)

            footer
        }
        .sheet(isPresented: $showPermissions) {
            PermissionsSheet()
                .environmentObject(model)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                AppLogoView(size: 36)

                VStack(alignment: .leading, spacing: 1) {
                    Text("MacCleaner")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                    Text("Storage cleanup")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 44)

            Divider()
                .opacity(0.55)
                .padding(.horizontal, 14)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
                .opacity(0.55)

            HStack(spacing: 8) {
                Image(systemName: "internaldrive.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 1) {
                    Text("\(ByteFormat.string(model.diskInfo.availableBytes)) free")
                        .font(.system(size: 12, weight: .semibold))
                    Text("of \(ByteFormat.string(model.diskInfo.totalBytes))")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 4)

                Button {
                    model.refreshDiskInfo()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.primary.opacity(0.06)))
                }
                .buttonStyle(.plain)
                .help("Refresh disk information")
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(Color.brandGradient)
                        .frame(width: max(4, proxy.size.width * model.diskInfo.usedFraction))
                }
            }
            .frame(height: 5)

            Button {
                showPermissions = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 11))
                    Text("Full Disk Access")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.primary.opacity(0.055))
                )
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .padding(.top, 2)
    }

    private func badge(for section: SidebarSection) -> String? {
        switch section {
        case .dashboard:
            return nil
        case .junk:
            return model.junkTotalBytes > 0 ? ByteFormat.string(model.junkTotalBytes) : nil
        case .largeFiles:
            return model.largeFiles.isEmpty ? nil : "\(model.largeFiles.count)"
        case .unusedFiles:
            return model.unusedFiles.isEmpty ? nil : "\(model.unusedFiles.count)"
        }
    }
}

private struct SidebarRow: View {
    let section: SidebarSection
    let badge: String?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: section.icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(section.color)
                .frame(width: 20)

            Text(section.title)
                .font(.system(size: 13, weight: .medium))

            Spacer(minLength: 4)

            if let badge {
                Text(badge)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.primary.opacity(0.07)))
            }
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 4)
        .contentShape(Rectangle())
    }
}

struct AppLogoView: View {
    var size: CGFloat = 36

    var body: some View {
        Group {
            if let icon = NSImage(named: NSImage.applicationIconName) {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                        .fill(Color.brandGradient)
                    Image(systemName: "sparkles")
                        .font(.system(size: size * 0.42, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .shadow(color: Color.black.opacity(0.14), radius: 5, x: 0, y: 2)
    }
}

private struct PermissionsSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                IconTile(icon: "lock.shield.fill", color: .brandBlue, size: 44)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Full Disk Access")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                    Text("For complete scan results")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            Text("MacCleaner scans folders on this Mac only. Some locations, like caches and logs, are protected by macOS until you grant access.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 11) {
                PermissionStep(number: "1", text: "Open System Settings → Privacy & Security → Full Disk Access.")
                PermissionStep(number: "2", text: "Enable MacCleaner. If it isn't listed, add it from Applications.")
                PermissionStep(number: "3", text: "Return to MacCleaner and scan again.")
            }

            InlineNotice(
                text: "You can also allow access to Desktop, Documents, and Downloads when macOS asks. Nothing is uploaded — every scan runs locally.",
                icon: "hand.raised.fill",
                color: .brandTeal
            )

            HStack(spacing: 10) {
                Text("Your files stay on this Mac.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

                Spacer()

                Button("Done") {
                    dismiss()
                }
                .buttonStyle(SoftButtonStyle())

                Button("Open System Settings") {
                    model.openFullDiskAccessSettings()
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(24)
        .frame(width: 540)
    }
}

private struct PermissionStep: View {
    let number: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Circle().fill(Color.brandBlue))

            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(.primary.opacity(0.86))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
