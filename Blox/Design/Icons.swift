import SwiftUI

/// Glyph map for the Builder Icons font that ships with Roblox.
/// Codepoints were read directly from the bundled font's cmap table.
enum BuilderIcon: String {
    case house = "\u{F174}"
    case marketplace = "\u{F1D8}"
    case studio = "\u{F1F1}"
    case robux = "\u{F1D2}"
    case chat = "\u{F3FC}"
    case person = "\u{F19F}"
    case search = "\u{F182}"
    case bell = "\u{F115}"
    case settings = "\u{F15C}"
    case check = "\u{F120}"
    case close = "\u{0078}"
    case plus = "\u{F1B8}"
    case minus = "\u{F18B}"
    case trash = "\u{F202}"
    case edit = "\u{F19D}"
    case camera = "\u{F23D}"
    case image = "\u{F175}"
    case friends = "\u{F20E}"
    case groups = "\u{F1FB}"
    case games = "\u{F317}"
    case play = "\u{F1B6}"
    case playSmall = "\u{F1B7}"
    case pause = "\u{F19C}"
    case heart = "\u{F173}"
    case star = "\u{F1F0}"
    case clock = "\u{F134}"
    case gift = "\u{F27E}"
    case premium = "\u{F1BA}"
    case verified = "\u{F213}"
    case shield = "\u{F1D3}"
    case lock = "\u{F180}"
    case globe = "\u{F160}"
    case compass = "\u{F13A}"
    case link = "\u{F11E}"
    case copy = "\u{F210}"
    case share = "\u{F112}"
    case download = "\u{F139}"
    case upload = "\u{F2F1}"
    case filter = "\u{F1FC}"
    case list = "\u{F17D}"
    case grid = "\u{F161}"
    case chart = "\u{F276}"
    case wallet = "\u{F21B}"
    case card = "\u{F350}"
    case eye = "\u{F146}"
    case eyeSlash = "\u{F147}"
    case sparkles = "\u{F3B3}"
    case flame = "\u{F14F}"
    case trophy = "\u{F204}"
    case crown = "\u{F2F2}"
    case tag = "\u{F33C}"
    case shirt = "\u{F1D5}"
    case pants = "\u{F198}"
    case hat = "\u{F167}"
    case head = "\u{F169}"
    case body = "\u{F201}"
    case leg = "\u{F17B}"
    case arm = "\u{F102}"
    case personRunning = "\u{F2DF}"
    case tshirt = "\u{F205}"
    case info = "\u{F12B}"
    case question = "\u{F12F}"
    case warning = "\u{F203}"
    case success = "\u{F12A}"
    case error = "\u{F133}"
    case mail = "\u{F145}"
    case phone = "\u{F1AB}"
    case mic = "\u{F188}"
    case send = "\u{F199}"
    case emote = "\u{F406}"
    case store = "\u{F119}"
    case moon = "\u{F18E}"
    case sun = "\u{F1F2}"
    case more = "\u{F1F9}"
    case moreVertical = "\u{F1FA}"
    case chevronLeft = "\u{F123}"
    case chevronRight = "\u{F124}"
    case chevronDown = "\u{F126}"
    case chevronUp = "\u{F129}"
    case back = "\u{F105}"
    case refresh = "\u{F109}"
    case reset = "\u{F323}"
    case mute = "\u{F2A3}"
    case searchPlus = "\u{F184}"
    case searchMinus = "\u{F183}"
    case personPlus = "\u{F1A9}"
    case personCheck = "\u{F1A1}"
    case personRemove = "\u{F1AA}"
    case circlePlus = "\u{F12E}"
    case squareCheck = "\u{F1E5}"
    case calendar = "\u{F11B}"
    case pin = "\u{F17E}"
    case flag = "\u{F14E}"
    case diamond = "\u{F2F3}"
    case bolt = "\u{F17C}"
    case robloxPlus = "\u{F327}"
    case outfit = "\u{F1D6}"
    case hanger = "\u{F137}"
    case paintBucket = "\u{F2CB}"
    case brush = "\u{F2CA}"
    case ruler = "\u{F3D2}"
    case face = "\u{F14A}"
    case female = "\u{F16A}"
    case male = "\u{F16C}"
    case lips = "\u{F292}"
    case nose = "\u{F196}"
    case hexagon = "\u{F3BD}"
    case headphones = "\u{F16E}"
}

struct RobloxIcon: View {
    let icon: BuilderIcon
    var size: CGFloat = 20
    var filled: Bool = false
    var color: Color = RobloxColor.text
    var weight: Font.Weight? = nil

    var body: some View {
        Text(verbatim: icon.rawValue)
            .font(filled ? RobloxFont.iconFilled(size) : RobloxFont.icon(size))
            .foregroundStyle(color)
            .frame(width: size * 1.18, height: size * 1.22)
            .accessibilityHidden(true)
    }
}

struct IconBadge: View {
    let icon: BuilderIcon
    var size: CGFloat = 38
    var background: Color = RobloxColor.field
    var foreground: Color = RobloxColor.text

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
                .fill(background)
            RobloxIcon(icon: icon, size: size * 0.48, color: foreground)
        }
        .frame(width: size, height: size)
    }
}

struct RobloxWordmark: View {
    var size: CGFloat = 24
    var color: Color = RobloxColor.text

    var body: some View {
        HStack(spacing: 0) {
            Text("BLOX")
                .font(RobloxFont.extraBold(size))
                .tracking(-0.5)
            Text(".")
                .font(RobloxFont.extraBold(size))
                .foregroundStyle(RobloxColor.blue)
        }
        .foregroundStyle(color)
        .accessibilityLabel("Blox")
    }
}
