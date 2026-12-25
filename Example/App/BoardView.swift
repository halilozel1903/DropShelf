import DropShelf
import SwiftUI

struct BoardView: View {
    @Environment(Trip.self) private var trip

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            ForEach(trip.days) { DayColumn(day: $0) }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            LinearGradient(colors: [.sand, .sea], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
        }
    }
}

/// A day. It takes things from the shelf and from any other app.
private struct DayColumn: View {
    let day: Trip.Day
    @Environment(Trip.self) private var trip
    @State private var isTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(day.name).font(.title2.bold())
                Text(day.place).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(day.items) { item in
                        Card(item: item)
                            .contextMenu {
                                Button("Back to the Shelf") { trip.shelve(item, from: day.id) }
                                Button("Remove", role: .destructive) { trip.remove(item, from: day.id) }
                            }
                    }
                    Label("Drop something here", systemImage: "plus")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background { RoundedRectangle(cornerRadius: 12).strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])) }
                }
            }
            .scrollIndicators(.never)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(.background.opacity(0.72), in: .rect(cornerRadius: 20))
        .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(Color.accentColor, lineWidth: isTargeted ? 3 : 0) }
        .onDrop(of: ShelfItem.dropTypes, isTargeted: $isTargeted) { providers in
            Task { trip.add(await ShelfItem.items(from: providers), to: day.id) }
            return true
        }
        .animation(.snappy, value: day.items)
    }
}

private struct Card: View {
    let item: ShelfItem

    var body: some View {
        switch item.content {
        case .file(let url), .image(let url):
            if let image = NSImage(contentsOf: url), !url.pathExtension.lowercased().hasSuffix("pdf") {
                Color.clear
                    .frame(height: 190)
                    .overlay { Image(nsImage: image).resizable().scaledToFill() }
                    .clipShape(.rect(cornerRadius: 12))
                    .overlay(alignment: .bottomLeading) {
                        Text(url.deletingPathExtension().lastPathComponent)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(.white)
                            .shadow(radius: 4)
                            .padding(12)
                    }
            } else {
                row(symbol: "doc.fill", color: .red)
            }
        case .link:
            row(symbol: "globe", color: .blue)
        case .text(let text):
            Text(text)
                .foregroundStyle(Color(red: 0.27, green: 0.22, blue: 0.08))
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(red: 1, green: 0.91, blue: 0.56), in: .rect(cornerRadius: 12))
        }
    }

    private func row(symbol: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.title2).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).lineLimit(1)
                Text(item.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.background, in: .rect(cornerRadius: 12))
    }
}

extension Color {
    static let sand = Color(red: 0.96, green: 0.80, blue: 0.62)
    static let sea = Color(red: 0.33, green: 0.62, blue: 0.70)
}
