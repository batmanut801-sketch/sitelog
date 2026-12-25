import Foundation

/// One saved page.
struct Bookmark: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var url: String
    var createdAt: Date

    init(id: UUID = UUID(), title: String, url: String, createdAt: Date = Date()) {
        self.id = id
        self.title = title
        self.url = url
        self.createdAt = createdAt
    }
}

/// Saves bookmarks in a small JSON file in the app's Documents folder.
final class BookmarkStore: ObservableObject {
    static let fileName = "sitelog-bookmarks.json"

    @Published private(set) var bookmarks: [Bookmark] = []
    private let fileURL: URL

    init(fileURL: URL? = nil) {
        if let fileURL = fileURL {
            self.fileURL = fileURL
        } else {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            self.fileURL = (docs ?? URL(fileURLWithPath: NSTemporaryDirectory())).appendingPathComponent(Self.fileName)
        }
        load()
    }

    /// Title for the page: the web view title, or the host when there is no title.
    static func title(forPageTitle pageTitle: String, url: String) -> String {
        let trimmed = pageTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        let host = SiteLogExport.host(of: url)
        return host.isEmpty ? url : host
    }

    func contains(url: String) -> Bool {
        let key = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return false }
        return bookmarks.contains { Self.sameURL($0.url, key) }
    }

    private static func sameURL(_ a: String, _ b: String) -> Bool {
        a.trimmingCharacters(in: .whitespacesAndNewlines) == b.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Adds the page, or removes it when it is already saved. Returns true when it is saved now.
    @discardableResult
    func toggle(url: String, title: String) -> Bool {
        let clean = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return false }
        if let index = bookmarks.firstIndex(where: { Self.sameURL($0.url, clean) }) {
            bookmarks.remove(at: index)
            save()
            return false
        }
        let name = Self.title(forPageTitle: title, url: clean)
        bookmarks.append(Bookmark(title: name, url: clean))
        save()
        return true
    }

    func remove(id: UUID) {
        bookmarks.removeAll { $0.id == id }
        save()
    }

    func removeAll() {
        if bookmarks.isEmpty { return }
        bookmarks = []
        save()
    }

    func rename(id: UUID, title: String) {
        guard let index = bookmarks.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            bookmarks[index].title = Self.title(forPageTitle: "", url: bookmarks[index].url)
        } else {
            bookmarks[index].title = trimmed
        }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL), !data.isEmpty else {
            bookmarks = []
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let list = try? decoder.decode([Bookmark].self, from: data) {
            bookmarks = list.filter { !$0.url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        } else {
            bookmarks = []
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        do {
            let data = try encoder.encode(bookmarks)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            // Keep the app running if the file cannot be written.
        }
    }
}
