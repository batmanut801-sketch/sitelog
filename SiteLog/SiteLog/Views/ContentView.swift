import SwiftUI

@MainActor
final class LogStore: ObservableObject {
    @Published var pages: [PageRecord] = []
    @Published var isSharedStorageAvailable = true
    @Published var exportURL: URL?

    func reload() {
        isSharedStorageAvailable = SharedStore.isSharedStorageAvailable
        let loaded = SharedStore.loadPages()
        pages = loaded
        exportURL = Exporter.exportURL(for: loaded)
    }

    var totalEntries: Int {
        pages.reduce(0) { $0 + $1.entries.count }
    }
}

struct ContentView: View {
    @StateObject private var store = LogStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ZStack {
                NavyBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        enableCard
                        if !store.isSharedStorageAvailable {
                            storageCard
                        }
                        exportRow
                        logSection
                        supportCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: PageRecord.self) { page in
                PageDetailView(page: page)
            }
        }
        .tint(Navy.accent)
        .task { store.reload() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                store.reload()
            }
        }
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

    private var storageCard: some View {
        Card {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Navy.tracker)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Shared log is not active")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Navy.text)
                    Text("This build is missing the shared App Group. Sign the app and the extension with the group.com.frankie.sitelog entitlement so the recent log shows here.")
                        .font(.footnote)
                        .foregroundStyle(Navy.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var exportRow: some View {
        Group {
            if let url = store.exportURL {
                ShareLink(item: url) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                        Text("Export .txt")
                        Spacer(minLength: 8)
                        Text(exportSummary)
                            .font(.footnote)
                            .foregroundStyle(Navy.deep.opacity(0.78))
                    }
                    .font(.headline)
                    .foregroundStyle(Navy.deep)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity)
                    .background(
                        LinearGradient(colors: [Navy.buttonTop, Navy.buttonBottom], startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                }
                .accessibilityLabel("Export txt file")
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                    Text("Export .txt")
                    Spacer(minLength: 8)
                    Text("Nothing logged yet")
                        .font(.footnote)
                        .foregroundStyle(Navy.muted)
                }
                .font(.headline)
                .foregroundStyle(Navy.text.opacity(0.5))
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .background(Navy.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Navy.line, lineWidth: 1)
                )
            }
        }
    }

    private var exportSummary: String {
        let pages = store.pages.count
        let entries = store.totalEntries
        return "\(pages) \(pages == 1 ? "page" : "pages") · \(entries) \(entries == 1 ? "entry" : "entries")"
    }

    private var logSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(
                title: "Recent log",
                subtitle: "Pages with at least one entry, newest first. Stored on this iPhone in shared App Group storage."
            )
            if store.pages.isEmpty {
                Card {
                    VStack(spacing: 8) {
                        Image(systemName: "list.bullet.rectangle")
                            .font(.system(size: 32))
                            .foregroundStyle(Navy.muted)
                        Text("No pages logged yet")
                            .font(.headline)
                            .foregroundStyle(Navy.text)
                        Text("Turn on SiteLog in Safari and browse a website. Pages with ad or tracker requests or redirect links appear here.")
                            .font(.footnote)
                            .foregroundStyle(Navy.muted)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
            } else {
                ForEach(store.pages) { page in
                    NavigationLink(value: page) {
                        PageCard(page: page)
                    }
                    .buttonStyle(.plain)
                }
            }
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

struct PageCard: View {
    let page: PageRecord

    var body: some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(page.displayHost)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Navy.text)
                            .lineLimit(1)
                        Text(page.displayTitle)
                            .font(.caption)
                            .foregroundStyle(Navy.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    Text(Self.timeText(page.date))
                        .font(.caption2)
                        .foregroundStyle(Navy.muted)
                }
                HStack(spacing: 6) {
                    if page.adCount > 0 {
                        CountPill(count: page.adCount, kind: .ad)
                    }
                    if page.trackerCount > 0 {
                        CountPill(count: page.trackerCount, kind: .tracker)
                    }
                    if page.redirectCount > 0 {
                        CountPill(count: page.redirectCount, kind: .redirect)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Navy.muted)
                }
            }
        }
    }

    static func timeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
