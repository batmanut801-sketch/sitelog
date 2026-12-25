import SwiftUI

/// Navy palette for SiteLog.
enum Navy {
    static let top = Color(red: 0.039, green: 0.106, blue: 0.212)
    static let bottom = Color(red: 0.071, green: 0.188, blue: 0.373)
    static let card = Color.white.opacity(0.07)
    static let line = Color.white.opacity(0.14)
    static let text = Color(red: 0.949, green: 0.969, blue: 1.0)
    static let muted = Color(red: 0.886, green: 0.933, blue: 1.0).opacity(0.68)
    static let accent = Color(red: 0.361, green: 0.784, blue: 1.0)
    static let ad = Color(red: 0.937, green: 0.322, blue: 0.278)
    static let tracker = Color(red: 0.961, green: 0.639, blue: 0.122)
    static let redirect = Color(red: 0.180, green: 0.580, blue: 0.910)
    static let deeplink = Color(red: 0.490, green: 0.850, blue: 0.620)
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
