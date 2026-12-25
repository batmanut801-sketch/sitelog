import SwiftUI

struct PageDetailView: View {
    let page: PageRecord

    var body: some View {
        ZStack {
            NavyBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    summary
                    if page.entries.isEmpty {
                        Card {
                            Text("No entries were recorded for this page.")
                                .font(.footnote)
                                .foregroundStyle(Navy.muted)
                        }
                    } else {
                        ForEach(EntryKind.allCases, id: \.self) { kind in
                            let group = page.entries.filter { $0.entryKind == kind }
                            if !group.isEmpty {
                                groupSection(kind: kind, entries: group)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
        }
        .navigationTitle(page.displayHost)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Navy.top, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    private var summary: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                if !page.title.isEmpty {
                    Text(page.title)
                        .font(.headline)
                        .foregroundStyle(Navy.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(page.url)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Navy.muted)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Recorded " + PageCard.timeText(page.date))
                    .font(.caption)
                    .foregroundStyle(Navy.muted)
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
                }
            }
        }
    }

    private func groupSection(kind: EntryKind, entries: [LogEntry]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(kind.groupTitle) (\(entries.count))")
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .foregroundStyle(Navy.muted)
                .padding(.top, 4)
            ForEach(entries) { entry in
                EntryRow(entry: entry)
            }
        }
    }
}

struct EntryRow: View {
    let entry: LogEntry

    var body: some View {
        Card(padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    KindBadge(kind: entry.entryKind)
                    Spacer(minLength: 0)
                }
                Text(entry.url)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Navy.text)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if entry.isAppLink {
                    Text("Opens the app link above")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Navy.accent)
                } else {
                    (Text(entry.entryKind.destinationLabel + ": ")
                        .foregroundStyle(Navy.muted)
                        + Text(entry.destinationOrDash)
                        .foregroundStyle(entry.entryKind == .redirect ? Navy.accent : Navy.text.opacity(0.85)))
                        .font(.caption)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
