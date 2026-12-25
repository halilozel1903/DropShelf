import AppKit
import QuickLookThumbnailing
import SwiftUI

/// Small pictures of files, as Finder shows them.
@MainActor
enum Thumbnails {
    private static let cache = NSCache<NSURL, NSImage>()

    /// The picture that is already there: a finished one, or the icon of the file.
    static func current(for url: URL) -> NSImage {
        cache.object(forKey: url as NSURL) ?? NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false))
    }

    static func image(for url: URL, size: CGSize) async -> NSImage {
        if let image = cache.object(forKey: url as NSURL) { return image }
        let request = QLThumbnailGenerator.Request(fileAt: url, size: size, scale: 2, representationTypes: .thumbnail)
        let picture: Picture? = await withCheckedContinuation { continuation in
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { thumbnail, _ in
                continuation.resume(returning: thumbnail.map { Picture(image: $0.cgImage) })
            }
        }
        guard let picture else { return current(for: url) }
        let image = NSImage(cgImage: picture.image, size: CGSize(width: picture.image.width / 2, height: picture.image.height / 2))
        cache.setObject(image, forKey: url as NSURL)
        return image
    }

    /// Pictures never change once they are made, so they can go from one thread to another.
    private struct Picture: @unchecked Sendable {
        let image: CGImage
    }
}

/// The picture of an item: a thumbnail for files, a note for text and a globe for links.
struct ItemPicture: View {
    let item: ShelfItem
    let size: CGSize
    @State private var image: NSImage?

    var body: some View {
        Group {
            switch item.content {
            case .file(let url), .image(let url):
                Image(nsImage: image ?? Thumbnails.current(for: url))
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: 5))
                    .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
                    .task(id: url) { image = await Thumbnails.image(for: url, size: size) }
            case .text(let text):
                Text(text.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.system(size: 9))
                    .foregroundStyle(Color(red: 0.27, green: 0.22, blue: 0.08))
                    .padding(7)
                    .frame(width: size.height, height: size.height, alignment: .topLeading)
                    .background(Color(red: 1, green: 0.91, blue: 0.56), in: .rect(cornerRadius: 5))
                    .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
            case .link:
                Image(systemName: "globe")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(.white)
                    .frame(width: size.height, height: size.height)
                    .background(Color.blue.gradient, in: .rect(cornerRadius: 14))
                    .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}
