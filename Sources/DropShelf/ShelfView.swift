import QuickLook
import SwiftUI

/// The content of a shelf. `dropShelf(_:isPresented:options:)` shows it in a floating panel. Use it
/// directly to make a shelf a part of your own window.
public struct ShelfView: View {
    private let shelf: Shelf
    private let options: ShelfOptions
    private let onClose: (() -> Void)?

    @State private var isTargeted = false
    @State private var preview: URL?

    /// - Parameter onClose: Shows a button to close it.
    public init(_ shelf: Shelf, options: ShelfOptions = ShelfOptions(), onClose: (() -> Void)? = nil) {
        self.shelf = shelf
        self.options = options
        self.onClose = onClose
    }

    public var body: some View {
        VStack(spacing: 0) {
            header
            if shelf.isEmpty {
                prompt
            } else if options.isStrip {
                strip
            } else {
                grid
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(Color.accentColor, lineWidth: 3)
                .padding(2)
                .opacity(isTargeted ? 1 : 0)
                .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .onDrop(of: ShelfItem.dropTypes, isTargeted: $isTargeted) { providers in
            guard !shelf.isDraggingOut else { return false }
            shelf.add(providers)
            return true
        }
        .onPasteCommand(of: ShelfItem.dropTypes) { shelf.add($0) }
        .quickLookPreview($preview, in: shelf.items.compactMap(\.fileURL))
        .animation(.snappy(duration: 0.25), value: shelf.items)
        .animation(.easeOut(duration: 0.15), value: isTargeted)
    }

    private var header: some View {
        HStack(spacing: 8) {
            if let onClose {
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).frame(width: 20, height: 20).background(.quaternary, in: .circle)
                }
                .accessibilityLabel("Close")
            }
            Text(options.title).font(.headline)
            if shelf.isLoading {
                ProgressView().controlSize(.mini)
            }
            Spacer()
            if !shelf.isEmpty {
                everything
                Button { shelf.removeAll() } label: {
                    Image(systemName: "trash").frame(width: 24, height: 24)
                }
                .help("Clear the shelf")
                .accessibilityLabel("Clear the shelf")
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .frame(height: 44)
    }

    /// Drags all items at once.
    private var everything: some View {
        Label("\(shelf.items.count)", systemImage: "square.stack.3d.up.fill")
            .font(.callout.weight(.semibold).monospacedDigit())
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(.quaternary, in: .capsule)
            .overlay { DragSource(shelf: shelf, options: options, items: shelf.items, pictureSize: CGSize(width: 72, height: 60)) }
            .help("Drag all of them")
            .accessibilityLabel("\(shelf.items.count) items")
    }

    private var prompt: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray.and.arrow.down").font(.system(size: options.isStrip ? 24 : 34, weight: .light))
            Text(options.prompt).font(.callout).multilineTextAlignment(.center)
        }
        .foregroundStyle(.secondary)
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 14).strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
        }
        .padding([.horizontal, .bottom], 14)
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) { tiles }
                .padding([.horizontal, .bottom], 12)
        }
    }

    private var strip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) { tiles }
                .padding(.horizontal, 12)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var tiles: some View {
        ForEach(shelf.items) { item in
            ShelfTile(shelf: shelf, options: options, item: item) { preview = $0.fileURL }
                .frame(width: options.isStrip ? 104 : nil)
                .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
    }
}

private struct ShelfTile: View {
    let shelf: Shelf
    let options: ShelfOptions
    let item: ShelfItem
    let onPreview: (ShelfItem) -> Void

    @State private var isHovering = false

    private static let picture = CGSize(width: 84, height: 62)

    var body: some View {
        VStack(spacing: 6) {
            ItemPicture(item: item, size: Self.picture)
            Text(item.title)
                .font(.caption)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.center)
                .truncationMode(.middle)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity)
        .background(.quaternary.opacity(isHovering ? 1 : 0), in: .rect(cornerRadius: 12))
        .overlay { DragSource(shelf: shelf, options: options, items: [item], pictureSize: Self.picture, onPreview: onPreview) }
        .overlay(alignment: .topTrailing) {
            if isHovering {
                Button { shelf.remove(item.id) } label: {
                    Image(systemName: "xmark.circle.fill").font(.title3).symbolRenderingMode(.palette).foregroundStyle(.white, .gray)
                }
                .buttonStyle(.plain)
                .padding(3)
                .accessibilityLabel("Remove from shelf")
            }
        }
        .onHover { isHovering = $0 }
        .help("\(item.title)\n\(item.detail)")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title), \(item.detail)")
        .accessibilityAction { shelf.open(item) }
        .accessibilityAction(named: "Remove") { shelf.remove(item.id) }
    }
}
