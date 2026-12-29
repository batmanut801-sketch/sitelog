import SwiftUI
import UIKit

private struct ExportFile: Identifiable {
    let id = UUID()
    let url: URL
}

struct ContentView: View {
    @StateObject private var bookmarks: BookmarkStore
    @StateObject private var model: BrowserModel
    @State private var showInfo = false
    @State private var showBookmarks = false
    @State private var onlyThisSite = false
    @State private var exportFile: ExportFile?
    @State private var exportError: String?

    init() {
        let store = BookmarkStore()
        _bookmarks = StateObject(wrappedValue: store)
        _model = StateObject(wrappedValue: BrowserModel(bookmarks: store))
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            BrowserView(model: model)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            panel
        }
        .background(NavyBackground())
        .tint(Navy.accent)
        .onChange(of: bookmarks.bookmarks) { _, _ in
            if model.isHome { model.loadHome() }
        }
        .sheet(isPresented: $showBookmarks) {
            BookmarksSheet(bookmarks: bookmarks) { bookmark in
                showBookmarks = false
                model.open(urlString: bookmark.url)
            }
        }
        .sheet(isPresented: $showInfo) {
            InfoSheet()
        }
        .sheet(item: $exportFile) { file in
            ShareSheet(items: [file.url])
        }
        .alert("Could not export", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) {
            Button("OK", role: .cancel) { exportError = nil }
        } message: {
            Text(exportError ?? "")
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                navButton("chevron.left", label: "Back", enabled: model.canGoBack) { model.goBack() }
                navButton("chevron.right", label: "Forward", enabled: model.canGoForward) { model.goForward() }
                navButton("house", label: "Home", enabled: true) { model.loadHome() }
                navButton("arrow.clockwise", label: "Reload", enabled: true) { model.reload() }
                Spacer(minLength: 0)
                Button {
                    toggleBookmark()
                } label: {
                    Image(systemName: model.isBookmarked ? "star.fill" : "star")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(model.canBookmark ? Navy.accent : Navy.accent.opacity(0.3))
                        .frame(width: 32, height: 32)
                }
                .disabled(!model.canBookmark)
                .accessibilityLabel(model.isBookmarked ? "Remove bookmark" : "Bookmark this page")
                Button {
                    showBookmarks = true
                } label: {
                    Image(systemName: "bookmark")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Navy.accent)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Bookmarks")
                Button {
                    showInfo = true
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Navy.accent)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Info and support")
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Navy.muted)
                TextField("Search or type a web address", text: $model.addressText)
                    .font(.subheadline)
                    .foregroundStyle(Navy.text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .keyboardType(.webSearch)
                    .submitLabel(.go)
                    .onSubmit { model.submitAddress() }
                if model.isLoading {
                    ProgressView()
                        .scaleEffect(0.7)
                        .tint(Navy.accent)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Navy.line, lineWidth: 1)
            )
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(Navy.top.opacity(0.92))
    }

    private func navButton(_ systemName: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(enabled ? Navy.accent : Navy.accent.opacity(0.3))
                .frame(width: 32, height: 32)
        }
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func toggleBookmark() {
        guard model.canBookmark else { return }
        bookmarks.toggle(url: model.pageURL, title: model.pageTitle)
    }

    // MARK: Bottom panel

    private var panel: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    countChip("Total", model.counts.total, color: Navy.accent)
                    countChip("Ads", model.counts.ad, color: Navy.ad)
                    countChip("Trackers", model.counts.tracker, color: Navy.tracker)
                    countChip("Redirects", model.counts.redirect, color: Navy.redirect)
                    countChip("Deep links", model.counts.deeplink, color: Navy.deeplink)
                    Rectangle()
                        .fill(Navy.line)
                        .frame(width: 1, height: 18)
                    filterChip("All", active: !onlyThisSite) { onlyThisSite = false }
                    filterChip("This site", active: onlyThisSite) { onlyThisSite = true }
                }
            }

            HStack(spacing: 10) {
                Button {
                    model.clear()
                } label: {
                    Label("Clear", systemImage: "trash")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.08), in: Capsule())
                        .overlay(Capsule().strokeBorder(Navy.line, lineWidth: 1))
                        .foregroundStyle(model.entries.isEmpty ? Navy.muted : Navy.text)
                }
                .disabled(model.entries.isEmpty)
                .accessibilityLabel("Clear the list")

                Button {
                    exportLog()
                } label: {
                    Label("Export .txt", systemImage: "square.and.arrow.up")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Navy.accent.opacity(0.2), in: Capsule())
                        .foregroundStyle(Navy.accent)
                }
                .accessibilityLabel("Export as text file")

                Spacer(minLength: 0)

                if !model.pageURL.isEmpty, let host = URL(string: model.pageURL)?.host {
                    Text(host)
                        .font(.caption)
                        .foregroundStyle(Navy.muted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            if shownEntries.isEmpty {
                Text(model.entries.isEmpty
                    ? "No ads, trackers, redirect links or app links yet. SiteLog lists what pages request and link to. It does not block ads."
                    : "No entries for this site so far. Tap All to see the whole log.")
                    .font(.footnote)
                    .foregroundStyle(Navy.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(shownEntries) { entry in
                            EntryRow(entry: entry)
                        }
                    }
                    .padding(.bottom, 4)
                }
                .frame(maxHeight: 250)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(red: 0.043, green: 0.114, blue: 0.227)
                .overlay(alignment: .top) { Rectangle().fill(Navy.line).frame(height: 1) }
        )
    }

    private func countChip(_ title: String, _ value: Int, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(Navy.muted)
            Text("\(value)")
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Navy.text)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Navy.card, in: Capsule())
        .overlay(Capsule().strokeBorder(Navy.line, lineWidth: 1))
    }

    private var shownEntries: [LogEntry] {
        guard onlyThisSite else { return model.entries }
        let site = SiteLogExport.site(of: model.pageHost)
        guard !site.isEmpty else { return model.entries }
        return model.entries.filter { SiteLogExport.site(of: $0.site) == site }
    }

    private func filterChip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(active ? Navy.top : Navy.text)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(active ? Navy.accent : Navy.card, in: Capsule())
                .overlay(Capsule().strokeBorder(active ? Color.clear : Navy.line, lineWidth: 1))
        }
        .accessibilityLabel(title == "All" ? "Show entries from all sites" : "Show entries for this site only")
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    // MARK: Export

    private func exportLog() {
        let text = model.exportText()
        let name = SiteLogExport.filename(host: SiteLogExport.host(of: model.pageURL))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            exportFile = ExportFile(url: url)
        } catch {
            exportError = error.localizedDescription
        }
    }
}

private struct EntryRow: View {
    let entry: LogEntry

    private var label: String {
        switch entry.kind {
        case BrowserModel.Kind.ad: return "Ad"
        case BrowserModel.Kind.tracker: return "Tracker"
        case BrowserModel.Kind.redirect: return "Redirect"
        case BrowserModel.Kind.deeplink: return "Deep link"
        default: return entry.kind
        }
    }

    private var badgeColor: Color {
        switch entry.kind {
        case BrowserModel.Kind.ad: return Navy.ad
        case BrowserModel.Kind.tracker: return Navy.tracker
        case BrowserModel.Kind.redirect: return Navy.redirect
        case BrowserModel.Kind.deeplink: return Navy.deeplink
        default: return Navy.accent
        }
    }

    private var targetLabel: String {
        switch entry.kind {
        case BrowserModel.Kind.ad, BrowserModel.Kind.tracker: return "Domain"
        case BrowserModel.Kind.deeplink: return "Opens"
        default: return "Goes to"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(label)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(badgeColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(badgeColor.opacity(0.18), in: Capsule())
                Spacer(minLength: 0)
                if !entry.site.isEmpty {
                    Text(entry.site)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Navy.muted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Text(entry.url)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Navy.text.opacity(0.95))
                .lineLimit(3)
                .truncationMode(.middle)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(targetLabel): \(entry.destination)")
                .font(.caption)
                .foregroundStyle(Navy.muted)
                .lineLimit(2)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Navy.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Navy.line, lineWidth: 1)
        )
    }
}

/// Saved bookmarks: tap to open, swipe to delete, swipe the other way to rename.
private struct BookmarksSheet: View {
    @ObservedObject var bookmarks: BookmarkStore
    let onOpen: (Bookmark) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var renameTarget: Bookmark?
    @State private var renameText = ""
    @State private var showDeleteAll = false

    var body: some View {
        ZStack {
            NavyBackground()
            VStack(spacing: 0) {
                header
                if bookmarks.bookmarks.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No bookmarks yet.")
                            .font(.headline)
                            .foregroundStyle(Navy.text)
                        Text("Open a page and tap the star to save it here.")
                            .font(.footnote)
                            .foregroundStyle(Navy.muted)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                } else {
                    List {
                        ForEach(bookmarks.bookmarks) { item in
                            Button {
                                onOpen(item)
                            } label: {
                                row(item)
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(Navy.card)
                            .listRowSeparatorTint(Navy.line)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    bookmarks.remove(id: item.id)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                Button {
                                    renameTarget = item
                                    renameText = item.title
                                } label: {
                                    Label("Rename", systemImage: "pencil")
                                }
                                .tint(Navy.accent)
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
        }
        .preferredColorScheme(.dark)
        .confirmationDialog("Delete all bookmarks?", isPresented: $showDeleteAll, titleVisibility: .visible) {
            Button("Delete All", role: .destructive) { bookmarks.removeAll() }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Rename bookmark", isPresented: Binding(get: { renameTarget != nil }, set: { if !$0 { renameTarget = nil } })) {
            TextField("Title", text: $renameText)
            Button("Save") {
                if let target = renameTarget {
                    bookmarks.rename(id: target.id, title: renameText)
                }
                renameTarget = nil
            }
            Button("Cancel", role: .cancel) { renameTarget = nil }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("Bookmarks")
                .font(.title2.bold())
                .foregroundStyle(Navy.text)
            Spacer(minLength: 0)
            if !bookmarks.bookmarks.isEmpty {
                Button("Delete All", role: .destructive) {
                    showDeleteAll = true
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Navy.ad)
                .accessibilityLabel("Delete all bookmarks")
            }
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Navy.accent)
                    .frame(width: 32, height: 32)
                    .background(Navy.card, in: Circle())
            }
            .accessibilityLabel("Close")
        }
        .padding(16)
    }

    private func row(_ item: Bookmark) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Navy.text)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(item.url)
                .font(.caption)
                .foregroundStyle(Navy.muted)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

/// Info and support sheet with the Venmo line.
struct InfoSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            NavyBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("About SiteLog")
                            .font(.title2.bold())
                            .foregroundStyle(Navy.text)
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(Navy.accent)
                                .frame(width: 32, height: 32)
                                .background(Navy.card, in: Circle())
                        }
                        .accessibilityLabel("Close")
                    }
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            bullet("SiteLog has its own small browser. Type a web address or a search word at the top.")
                            bullet("While you browse, it lists third-party ad and tracker requests, redirect links on the page, and app links.")
                            bullet("Each row shows the kind, the full URL, and the domain or destination it points to.")
                            bullet("The log is kept across pages, sites and app launches. Each row shows the site it was seen on. Clear empties the list. Export .txt opens the share sheet: choose Save to Files.")
                            bullet("The star saves the open page. The bookmarks button opens your saved pages: tap one to open it, swipe left to delete it, or swipe right to rename it.")
                            bullet("Bookmarks are saved in a small JSON file in the app's Documents folder (sitelog-bookmarks.json), visible in Files under SiteLog. The log list is saved there too (sitelog-log.json), so it stays after the app closes. No account, no cloud, no analytics.")
                        }
                    }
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
                .padding(16)
            }
        }
        .preferredColorScheme(.dark)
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
}

/// UIKit share sheet for the exported .txt file (Save to Files).
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
