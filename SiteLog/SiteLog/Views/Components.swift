import SwiftUI

/// Navy palette for SiteLog.
enum Navy {
    static let top = Color(red: 0.039, green: 0.106, blue: 0.212)
    static let bottom = Color(red: 0.071, green: 0.188, blue: 0.373)
    static let deep = Color(red: 0.039, green: 0.106, blue: 0.212)
    static let card = Color.white.opacity(0.07)
    static let cardStrong = Color.white.opacity(0.12)
    static let line = Color.white.opacity(0.14)
    static let text = Color(red: 0.949, green: 0.969, blue: 1.0)
    static let muted = Color(red: 0.886, green: 0.933, blue: 1.0).opacity(0.68)
    static let accent = Color(red: 0.361, green: 0.784, blue: 1.0)
    static let ad = Color(red: 1.0, green: 0.420, blue: 0.369)
    static let tracker = Color(red: 1.0, green: 0.710, blue: 0.278)
    static let redirect = Color(red: 0.310, green: 0.765, blue: 0.969)
    static let buttonTop = Color(red: 0.184, green: 0.561, blue: 0.878)
    static let buttonBottom = Color(red: 0.122, green: 0.435, blue: 0.753)
}

extension EntryKind {
    var color: Color {
        switch self {
        case .ad: return Navy.ad
        case .tracker: return Navy.tracker
        case .redirect: return Navy.redirect
        }
    }
}

struct NavyBackground: View {
    var body: some View {
        LinearGradient(colors: [Navy.top, Navy.bottom], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 16
    let content: Content

    init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Navy.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Navy.line, lineWidth: 1)
            )
    }
}

struct SectionTitle: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(Navy.text)
            if let subtitle {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(Navy.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct KindBadge: View {
    let kind: EntryKind

    var body: some View {
        Text(kind.title)
            .font(.caption2.weight(.bold))
            .textCase(.uppercase)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(kind.color, in: Capsule())
            .foregroundStyle(Navy.deep)
    }
}

struct CountPill: View {
    let count: Int
    let kind: EntryKind

    var body: some View {
        Text("\(count) \(count == 1 ? kind.title.lowercased() : kind.pluralTitle)")
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(kind.color.opacity(0.16), in: Capsule())
            .foregroundStyle(kind.color)
    }
}

struct StepRow: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.footnote.weight(.bold))
                .monospacedDigit()
                .frame(width: 24, height: 24)
                .background(Navy.accent.opacity(0.2), in: Circle())
                .foregroundStyle(Navy.accent)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Navy.text.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
