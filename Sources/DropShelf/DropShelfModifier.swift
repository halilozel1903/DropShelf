import SwiftUI

extension View {
    /// Adds a floating shelf to the app. Put it on the view of your window.
    ///
    /// ```swift
    /// @State private var shelf = Shelf()
    /// @State private var isShelfOpen = false
    ///
    /// ContentView()
    ///     .dropShelf(shelf, isPresented: $isShelfOpen)
    ///     .toolbar {
    ///         Toggle("Shelf", systemImage: "tray.full", isOn: $isShelfOpen)
    ///     }
    /// ```
    ///
    /// - Parameter isPresented: Whether it is open. It also changes when a person opens the shelf by shaking the pointer
    ///   during a drag, or closes it.
    public func dropShelf(_ shelf: Shelf, isPresented: Binding<Bool>, options: ShelfOptions = ShelfOptions()) -> some View {
        modifier(DropShelfModifier(shelf: shelf, isPresented: isPresented, options: options))
    }
}

private struct DropShelfModifier: ViewModifier {
    let shelf: Shelf
    @Binding var isPresented: Bool
    let options: ShelfOptions

    @State private var controller: ShelfController?

    func body(content: Content) -> some View {
        content
            .onAppear {
                let controller = ShelfController(shelf: shelf, options: options)
                controller.onVisibilityChange = { isPresented = $0 }
                self.controller = controller
                if isPresented { controller.show() }
            }
            .onDisappear {
                controller?.invalidate()
                controller = nil
            }
            .onChange(of: isPresented) { _, isPresented in
                guard let controller, controller.isVisible != isPresented else { return }
                controller.toggle()
            }
            .onChange(of: options) { _, options in
                controller?.options = options
            }
    }
}
