import SwiftUI

/// A local, vector preview of a blocky avatar. Roblox's real avatar is a 3D
/// asset mesh; this view renders a friendly 2D stand-in from the public body
/// colors and scales so looks still read clearly offline.
struct BlockyAvatar: View {
    var configuration: AvatarConfiguration = .standard
    var showsPlatform: Bool = true

    private var colors: AvatarBodyColors { configuration.bodyColors }
    private var scales: AvatarScales { configuration.scales }

    var body: some View {
        GeometryReader { proxy in
            let base = CGSize(width: 120, height: 154)
            let scale = min(proxy.size.width / base.width, proxy.size.height / base.height)
            ZStack {
                if showsPlatform {
                    Ellipse()
                        .fill(RobloxColor.text.opacity(0.08))
                        .frame(width: 76, height: 12)
                        .position(x: 60, y: 146)
                }

                // Legs
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(RobloxColor.forHex(colors.leftLeg, fallback: RobloxColor.orange))
                    .frame(width: 17 * scales.width, height: 36 * scales.height)
                    .position(x: 48, y: 116)
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(RobloxColor.forHex(colors.rightLeg, fallback: RobloxColor.orange))
                    .frame(width: 17 * scales.width, height: 36 * scales.height)
                    .position(x: 72, y: 116)

                // Shoes
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(RobloxColor.forHex(colors.leftLeg, fallback: RobloxColor.orange).opacity(0.7))
                    .frame(width: 19 * scales.width, height: 7)
                    .position(x: 47, y: 132)
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(RobloxColor.forHex(colors.rightLeg, fallback: RobloxColor.orange).opacity(0.7))
                    .frame(width: 19 * scales.width, height: 7)
                    .position(x: 73, y: 132)

                // Arms
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(RobloxColor.forHex(colors.leftArm, fallback: RobloxColor.orange))
                    .frame(width: 13 * scales.width, height: 39 * scales.height)
                    .position(x: 27, y: 88)
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(RobloxColor.forHex(colors.rightArm, fallback: RobloxColor.orange))
                    .frame(width: 13 * scales.width, height: 39 * scales.height)
                    .position(x: 93, y: 88)

                // Torso
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(RobloxColor.forHex(colors.torso, fallback: RobloxColor.blue))
                    .frame(width: 44 * scales.width, height: 42 * scales.height)
                    .position(x: 60, y: 84)

                // Neck
                Rectangle()
                    .fill(RobloxColor.forHex(colors.head, fallback: RobloxColor.orange).opacity(0.9))
                    .frame(width: 14, height: 8)
                    .position(x: 60, y: 60)

                // Head
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(RobloxColor.forHex(colors.head, fallback: RobloxColor.orange))
                    .frame(width: 44 * scales.head, height: 36 * scales.head)
                    .position(x: 60, y: 42)

                face
                    .position(x: 60, y: 43)

                // Shirt cuff accents
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(RobloxColor.forHex(colors.torso, fallback: RobloxColor.blue).opacity(0.55))
                    .frame(width: 44 * scales.width, height: 7)
                    .position(x: 60, y: 66)
            }
            .frame(width: base.width, height: base.height)
            .scaleEffect(scale)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(120.0 / 154.0, contentMode: .fit)
        .accessibilityLabel("Avatar preview")
    }

    private var face: some View {
        VStack(spacing: 5) {
            HStack(spacing: 10) {
                Circle()
                    .fill(RobloxColor.text.opacity(0.82))
                    .frame(width: 3.6, height: 4.6)
                Circle()
                    .fill(RobloxColor.text.opacity(0.82))
                    .frame(width: 3.6, height: 4.6)
            }
            Capsule()
                .fill(RobloxColor.text.opacity(0.72))
                .frame(width: 11, height: 2.6)
        }
        .offset(y: 2)
    }
}

struct BlockyHead: View {
    var configuration: AvatarConfiguration = .standard
    var size: CGFloat = 48

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(RobloxColor.forHex(configuration.bodyColors.head, fallback: RobloxColor.orange))
            VStack(spacing: size * 0.08) {
                HStack(spacing: size * 0.16) {
                    Circle().fill(RobloxColor.text.opacity(0.8))
                        .frame(width: size * 0.06, height: size * 0.08)
                    Circle().fill(RobloxColor.text.opacity(0.8))
                        .frame(width: size * 0.06, height: size * 0.08)
                }
                Capsule().fill(RobloxColor.text.opacity(0.65))
                    .frame(width: size * 0.18, height: size * 0.04)
            }
            .offset(y: size * 0.03)
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .strokeBorder(Color.black.opacity(0.06), lineWidth: 1)
        )
        .accessibilityLabel("Avatar head")
    }
}
