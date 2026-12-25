import AppKit
import UniformTypeIdentifiers

extension ShelfItem {
    /// The kinds of things that a shelf takes. Use it for `onDrop(of:isTargeted:perform:)` in your own views.
    public static let dropTypes: [UTType] = [.fileURL, .image, .url, .plainText]

    /// Reads what was dropped. Use it to take things from a shelf, or from any other app, in your own views.
    ///
    /// ```swift
    /// .onDrop(of: ShelfItem.dropTypes, isTargeted: nil) { providers in
    ///     Task { cards += await ShelfItem.items(from: providers) }
    ///     return true
    /// }
    /// ```
    @MainActor
    public static func items(from providers: [NSItemProvider]) async -> [ShelfItem] {
        var items: [ShelfItem] = []
        for provider in providers {
            if let item = await item(from: provider) { items.append(item) }
        }
        return items
    }

    /// The best that a provider has. An image from a website also comes with its address, and a link also as text.
    @MainActor
    private static func item(from provider: NSItemProvider) async -> ShelfItem? {
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier),
           let url = await url(from: provider), url.isFileURL {
            return ShelfItem(.file(url))
        }
        if let type = provider.registeredTypeIdentifiers.lazy.compactMap({ UTType($0) }).first(where: { $0.conforms(to: .image) }),
           let data = await data(from: provider, type: type),
           let url = try? ImageFolder.save(data, name: provider.suggestedName, type: type) {
            return ShelfItem(.image(url))
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
           let url = await url(from: provider) {
            return ShelfItem(url.isFileURL ? .file(url) : .link(url))
        }
        if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
           let data = await data(from: provider, type: .plainText),
           let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .utf16),
           !text.allSatisfy(\.isWhitespace) {
            return ShelfItem(text: text)
        }
        return nil
    }

    /// Text that is nothing but an address becomes a link.
    public init(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.wholeMatch(of: #/https?://\S+/#) != nil, let url = URL(string: trimmed) {
            self.init(.link(url))
        } else {
            self.init(.text(text))
        }
    }

    @MainActor
    private static func url(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                continuation.resume(returning: url)
            }
        }
    }

    @MainActor
    private static func data(from provider: NSItemProvider, type: UTType) async -> Data? {
        await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in
                continuation.resume(returning: data)
            }
        }
    }
}

/// Where images live that came without a file. The system empties it when it needs the space.
enum ImageFolder {
    static func save(_ data: Data, name: String?, type: UTType) throws -> URL {
        // A folder for each image, so that two can have the same name.
        let folder = FileManager.default.temporaryDirectory.appending(path: "DropShelf/\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: fileName(for: name, type: type))
        try data.write(to: url)
        return url
    }

    static func fileName(for name: String?, type: UTType) -> String {
        // Names can come from a website, so nothing in them may lead to another folder.
        let safe = (name ?? "").replacing(#/[\/:\\]/#, with: "-").trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ".")))
        let base = safe.isEmpty ? "Image" : safe
        guard let ending = type.preferredFilenameExtension else { return base }
        if let given = UTType(filenameExtension: (base as NSString).pathExtension), given.conforms(to: .image) { return base }
        return "\(base).\(ending)"
    }
}
