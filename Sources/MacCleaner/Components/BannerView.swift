import SwiftUI

struct BannerView: View {
    @EnvironmentObject private var model: AppModel
    let banner: Banner

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: iconName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(color)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text(banner.title)
                    .font(.system(size: 13, weight: .semibold))
                Text(banner.message)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 10)

            if let actionTitle = banner.actionTitle {
                Button(actionTitle) {
                    model.handleBannerAction()
                }
                .buttonStyle(SoftButtonStyle(tint: color, horizontal: 11, vertical: 6))
            }

            Button {
                model.dismissBanner()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Color.primary.opacity(0.07)))
            }
            .buttonStyle(.plain)
            .help("Dismiss")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: 700)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(color.opacity(0.28), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 22, x: 0, y: 10)
        .task(id: banner.id) {
            let seconds: UInt64 = banner.style == .error ? 10 : 7
            try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
            guard !Task.isCancelled else { return }
            if model.banner?.id == banner.id {
                model.dismissBanner()
            }
        }
    }

    private var color: Color {
        switch banner.style {
        case .success: return .green
        case .info: return .blue
        case .warning: return .orange
        case .error: return .red
        }
    }

    private var iconName: String {
        switch banner.style {
        case .success: return "checkmark.circle.fill"
        case .info: return "arrow.down.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }
}
