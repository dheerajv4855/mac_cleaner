import MacCleanerCore
import SwiftUI

extension Color {
    static let brandBlue = Color(red: 0.16, green: 0.44, blue: 0.96)
    static let brandTeal = Color(red: 0.08, green: 0.72, blue: 0.66)
    static let brandIndigo = Color(red: 0.36, green: 0.30, blue: 0.94)

    static let brandGradient = LinearGradient(
        colors: [brandBlue, brandTeal],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let brandGradientSoft = LinearGradient(
        colors: [brandBlue.opacity(0.14), brandTeal.opacity(0.10)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

extension JunkCategory {
    var tint: Color {
        switch kind {
        case .userCaches: return .blue
        case .homebrewCache: return .orange
        case .userLogs: return .gray
        case .trash: return .red
        case .xcodeDerivedData: return .indigo
        case .xcodeDeviceSupport: return .purple
        case .simulatorCaches: return .teal
        case .npmCache: return .pink
        case .gradleCache: return .green
        case .savedState: return .cyan
        }
    }
}

struct CardModifier: ViewModifier {
    var padding: CGFloat
    var cornerRadius: CGFloat
    var fill: Color

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 3)
    }
}

extension View {
    func card(
        padding: CGFloat = 20,
        cornerRadius: CGFloat = 18,
        fill: Color = Color(nsColor: .controlBackgroundColor)
    ) -> some View {
        modifier(CardModifier(padding: padding, cornerRadius: cornerRadius, fill: fill))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = .brandBlue
    var horizontal: CGFloat = 16
    var vertical: CGFloat = 10

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, horizontal)
            .padding(.vertical, vertical)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tint, tint.opacity(0.82)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
            )
            .shadow(
                color: tint.opacity(configuration.isPressed ? 0.08 : 0.28),
                radius: configuration.isPressed ? 3 : 8,
                x: 0,
                y: configuration.isPressed ? 1 : 3
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct SoftButtonStyle: ButtonStyle {
    var tint: Color = .primary
    var horizontal: CGFloat = 14
    var vertical: CGFloat = 9

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(tint)
            .padding(.horizontal, horizontal)
            .padding(.vertical, vertical)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.13 : 0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct DangerButtonStyle: ButtonStyle {
    var horizontal: CGFloat = 16
    var vertical: CGFloat = 10

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, horizontal)
            .padding(.vertical, vertical)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.red.opacity(configuration.isPressed ? 0.78 : 0.92),
                                Color.red.opacity(configuration.isPressed ? 0.70 : 0.82)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
            )
            .shadow(
                color: Color.red.opacity(configuration.isPressed ? 0.08 : 0.24),
                radius: configuration.isPressed ? 3 : 8,
                x: 0,
                y: configuration.isPressed ? 1 : 3
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct PillLabel: View {
    let text: String
    var icon: String?
    var color: Color = .secondary

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .bold))
            }
            Text(text)
                .font(.system(size: 10, weight: .semibold))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            Capsule(style: .continuous)
                .fill(color.opacity(0.12))
        )
    }
}

struct IconTile: View {
    let icon: String
    let color: Color
    var size: CGFloat = 38

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [color.opacity(0.22), color.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Image(systemName: icon)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(color)
        }
        .frame(width: size, height: size)
    }
}

struct PageHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var trailing: () -> Trailing

    init(
        title: String,
        subtitle: String,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 16)
            trailing()
        }
    }
}

extension PageHeader where Trailing == EmptyView {
    init(title: String, subtitle: String) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

struct InlineNotice: View {
    let text: String
    var icon: String = "info.circle.fill"
    var color: Color = .orange

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(color)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(color.opacity(0.09))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(color.opacity(0.18), lineWidth: 1)
        )
    }
}

struct ProgressBanner: View {
    let title: String
    let progress: ScanProgress
    var onCancel: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                    Text(statusText)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 12)
                if let onCancel {
                    Button("Cancel", action: onCancel)
                        .buttonStyle(SoftButtonStyle(horizontal: 11, vertical: 6))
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
        }
        .card(padding: 16, cornerRadius: 14)
    }

    private var statusText: String {
        var parts: [String] = []

        if progress.totalUnits > 0 {
            parts.append("\(min(progress.completedUnits + 1, progress.totalUnits)) of \(progress.totalUnits)")
        }

        if progress.scannedFiles > 0 {
            parts.append("\(progress.scannedFiles.formatted(.number.grouping(.never))) files")
        }

        if progress.scannedBytes > 0 {
            parts.append(ByteFormat.string(progress.scannedBytes))
        }

        if !progress.message.isEmpty {
            parts.append(progress.message)
        }

        return parts.joined(separator: " • ")
    }
}
