import AppKit
import UniformTypeIdentifiers

/// Something that lies on a shelf: a file, an image, a link or a piece of text.
public struct ShelfItem: Identifiable, Hashable, Sendable {
    public enum Content: Hashable, Sendable {
        /// A file or a folder. It stays where it is, the shelf only points to it.
        case file(URL)
        /// An image that came without a file, for example from a website. The shelf keeps it in a temporary folder.
        case image(URL)
        case link(URL)
        case text(String)
    }

    public let id: UUID
    public let content: Content
    /// The name of the file, the address of the link or the beginning of the text.
    public let title: String
    public let addedAt: Date

    /// - Parameter title: `nil` for one that fits the content.
    public init(_ content: Content, title: String? = nil, id: UUID = UUID(), addedAt: Date = .now) {
        self.id = id
        self.content = content
        self.title = title ?? Self.title(of: content)
        self.addedAt = addedAt
    }

    /// The file behind it, for files and images.
    public var fileURL: URL? {
        switch content {
        case .file(let url), .image(let url): url
        case .link, .text: nil
        }
    }

    /// What it is, in a few words: "PDF document, 240 KB", "12 words" or the name of the website.
    public var detail: String {
        switch content {
        case .file(let url), .image(let url):
            let values = try? url.resourceValues(forKeys: [.contentTypeKey, .fileSizeKey, .isDirectoryKey])
            let kind = values?.contentType?.localizedDescription ?? url.pathExtension.uppercased()
            guard values?.isDirectory != true, let size = values?.fileSize else { return kind }
            return "\(kind), \(size.formatted(.byteCount(style: .file)))"
        case .link(let url):
            return url.host() ?? url.absoluteString
        case .text(let text):
            let count = text.split(whereSeparator: \.isWhitespace).count
            return count == 1 ? "1 word" : "\(count) words"
        }
    }

    /// Whether both are the same thing, so that a shelf holds it only once.
    func isSame(as other: ShelfItem) -> Bool {
        switch (content, other.content) {
        case (.file(let url), .file(let otherURL)): url.standardizedFileURL == otherURL.standardizedFileURL
        default: content == other.content
        }
    }

    /// What other apps get when it is dropped on them.
    var pasteboardWriter: any NSPasteboardWriting {
        switch content {
        case .file(let url), .image(let url), .link(let url): url as NSURL
        case .text(let text): text as NSString
        }
    }

    private static func title(of content: Content) -> String {
        switch content {
        case .file(let url):
            return (try? url.resourceValues(forKeys: [.localizedNameKey]))?.localizedName ?? url.lastPathComponent
        case .image(let url):
            return url.lastPathComponent
        case .link(let url):
            let host = (url.host() ?? "").replacing(#/^www\./#, with: "")
            let path = url.path() == "/" ? "" : url.path()
            return host.isEmpty ? url.absoluteString : host + path
        case .text(let text):
            let line = text.split(whereSeparator: \.isNewline).first { !$0.allSatisfy(\.isWhitespace) } ?? ""
            return String(line.trimmingPrefix(while: \.isWhitespace).prefix(80))
        }
    }
}
