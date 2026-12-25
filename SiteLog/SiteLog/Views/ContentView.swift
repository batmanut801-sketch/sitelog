import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                NavyBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        enableCard
                        logNoteCard
                        howItWorksCard
                        supportCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .tint(Navy.accent)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image("Logo")
                .resizable()
                .interpolation(.high)
                .frame(width: 54, height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(Navy.line, lineWidth: 1)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text("SiteLog")
                    .font(.title.bold())
                    .foregroundStyle(Navy.text)
                Text("Ads, trackers and redirect links in Safari")
                    .font(.footnote)
                    .foregroundStyle(Navy.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 4)
    }

    private var enableCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "safari")
                        .foregroundStyle(Navy.accent)
                    Text("Turn on SiteLog in Safari")
                        .font(.headline)
                        .foregroundStyle(Navy.text)
                }
                StepRow(number: 1, text: "Open Settings, then Safari, then Extensions, then SiteLog.")
                StepRow(number: 2, text: "Turn SiteLog on, then allow it for All Websites.")
                StepRow(number: 3, text: "Open a website in Safari. Tap the SiteLog button in the toolbar menu to see the list for that page.")
                Text("SiteLog only lists what a page requests and links to. It does not block ads.")
                    .font(.footnote)
                    .foregroundStyle(Navy.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var logNoteCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text("The log lives in Safari. Open the SiteLog popup to export it.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Navy.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("SiteLog keeps the list for the current page in Safari. This app does not store a log.")
                    .font(.footnote)
                    .foregroundStyle(Navy.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var howItWorksCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "How it works")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    bullet("SiteLog runs as a Safari extension. It reads the page you are viewing.")
                    bullet("It lists ad and tracker requests, and redirect and app links on that page.")
                    bullet("Tap SiteLog in Safari to see counts and the list for that page. Tap Clear to empty the list for that page.")
                    bullet("Tap Export .txt to open the share sheet. Choose Save to Files to keep the .txt file.")
                }
            }
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(Navy.accent)
                .frame(width: 5, height: 5)
                .padding(.top, 6)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Navy.text.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var supportCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("Support")
                    .font(.headline)
                    .foregroundStyle(Navy.text)
                (Text("I'm here helping the community and would appreciate your help. Venmo me at ")
                    .foregroundStyle(Navy.text.opacity(0.92))
                    + Text("https://venmo.com/u/Frank-Contreras-80")
                    .foregroundStyle(Navy.accent))
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                if let venmo = URL(string: "https://venmo.com/u/Frank-Contreras-80") {
                    Link(destination: venmo) {
                        Label("Open Venmo", systemImage: "arrow.up.right")
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Navy.accent.opacity(0.16), in: Capsule())
                            .foregroundStyle(Navy.accent)
                    }
                }
            }
        }
    }
}
