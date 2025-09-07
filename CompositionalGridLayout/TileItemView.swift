import SwiftUI
import PhotosUI

// Shared state so each tile keeps its image even as layouts change.
final class TileModel: ObservableObject, Identifiable {
    let id = UUID()
    @Published var image: UIImage?
    let symbolName: String

    init(symbolName: String = "photo.on.rectangle.angled", image: UIImage? = nil) {
        self.symbolName = symbolName
        self.image = image
    }
}

struct TileItemView: View {
    @ObservedObject var model: TileModel
    @State private var pickerItem: PhotosPickerItem? = nil

    /// Called when the user chooses "Modify Layout…" on THIS tile.
    var onModifyLayout: (() -> Void)? = nil

    /// Whether the current layout is editable (only true for recipe-based layouts).
    var layoutIsEditable: Bool = false

    var body: some View {
        // Make the entire tile tappable to open the Photos picker.
        PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.95))

                if let img = model.image {
                    GeometryReader { geo in
                        Image(uiImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fill)   // center-crop to the tile
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    Image(systemName: model.symbolName)
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 12))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .compositingGroup()
        }
        .buttonStyle(.plain)

        // Long-press menu: remove photo and (if recipe) modify THIS tile's layout.
        .contextMenu {
            if model.image != nil {
                Button(role: .destructive) {
                    model.image = nil
                } label: {
                    Label("Remove Photo", systemImage: "trash")
                }
            }

            if layoutIsEditable {
                Button {
                    onModifyLayout?()
                } label: {
                    Label("Modify Layout…", systemImage: "slider.horizontal.3")
                }
            } else {
                // Disabled hint for built-in (non-recipe) layouts
                Label("Modify Layout…", systemImage: "slider.horizontal.3")
                    .foregroundStyle(.secondary)
                    .opacity(0.6)
            }
        }

        // Load selected photo into the model.
        .onChange(of: pickerItem) { _, newValue in
            guard let newValue else { return }
            Task {
                if let data = try? await newValue.loadTransferable(type: Data.self),
                   let ui = UIImage(data: data) {
                    await MainActor.run { model.image = ui }
                }
            }
        }
    }
}


/*
import SwiftUI
import PhotosUI

// Shared state so each tile keeps its image even as layouts change.
final class TileModel: ObservableObject, Identifiable {
    let id = UUID()
    @Published var image: UIImage?
    let symbolName: String

    init(symbolName: String = "photo.on.rectangle.angled", image: UIImage? = nil) {
        self.symbolName = symbolName
        self.image = image
    }
}

struct TileItemView: View {
    @ObservedObject var model: TileModel
    @State private var pickerItem: PhotosPickerItem? = nil

    // Optional callback injected by parent to open the layout editor
    var onModifyLayout: (() -> Void)? = nil
    // Whether the current layout is editable (recipe)
    var layoutIsEditable: Bool = false

    var body: some View {
        PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
            ZStack {
                // Base rounded rectangle
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.95))

                if let img = model.image {
                    GeometryReader { geo in
                        Image(uiImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fill)   // center-crop
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    Image(systemName: model.symbolName)
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 12))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .compositingGroup()
        }
        .buttonStyle(.plain)

        // Context menu: remove photo + modify layout
        .contextMenu {
            if model.image != nil {
                Button(role: .destructive) {
                    model.image = nil
                } label: {
                    Label("Remove Photo", systemImage: "trash")
                }
            }

            if layoutIsEditable {
                Button {
                    onModifyLayout?()
                } label: {
                    Label("Modify Layout…", systemImage: "slider.horizontal.3")
                }
            } else {
                // show disabled hint when in strategy mode
                Label("Modify Layout…", systemImage: "slider.horizontal.3")
                    .foregroundStyle(.secondary)
                    .opacity(0.6)
            }
        }

        // Load selected photo
        .onChange(of: pickerItem) { _, newValue in
            guard let newValue else { return }
            Task {
                if let data = try? await newValue.loadTransferable(type: Data.self),
                   let ui = UIImage(data: data) {
                    await MainActor.run { model.image = ui }
                }
            }
        }
    }
}
*/
/*
import SwiftUI
import PhotosUI

// Shared state so each tile keeps its image even as layouts change.
final class TileModel: ObservableObject, Identifiable {
    let id = UUID()
    @Published var image: UIImage?
    let symbolName: String

    init(symbolName: String = "photo.on.rectangle.angled", image: UIImage? = nil) {
        self.symbolName = symbolName
        self.image = image
    }
}

struct TileItemView: View {
    @ObservedObject var model: TileModel
    @State private var pickerItem: PhotosPickerItem? = nil

    var body: some View {
        PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.95))

                if let img = model.image {
                    GeometryReader { geo in
                        Image(uiImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fill)   // center-crop
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                } else {
                    Image(systemName: model.symbolName)
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 12))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .compositingGroup()
        }
        .buttonStyle(.plain)
        // Long-press to remove
        .contextMenu {
            if model.image != nil {
                Button(role: .destructive) {
                    model.image = nil
                } label: {
                    Label("Remove Photo", systemImage: "trash")
                }
            }
        }
        .onLongPressGesture(minimumDuration: 0.6) {
            if model.image != nil { model.image = nil }
        }
        // Load selected photo
        .onChange(of: pickerItem) { _, newValue in
            guard let newValue else { return }
            Task {
                if let data = try? await newValue.loadTransferable(type: Data.self),
                   let ui = UIImage(data: data) {
                    await MainActor.run { model.image = ui }
                }
            }
        }
    }
}

*/

/*
import SwiftUI
import PhotosUI

final class TileModel: ObservableObject, Identifiable {
    let id = UUID()
    @Published var image: UIImage?
    let symbolName: String

    init(symbolName: String = "photo.on.rectangle.angled", image: UIImage? = nil) {
        self.symbolName = symbolName
        self.image = image
    }
}

struct TileItemView: View {
    @ObservedObject var model: TileModel
    @State private var pickerItem: PhotosPickerItem? = nil

    var body: some View {
        PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
            ZStack {
                // Base rounded rectangle (ensures consistent shape)
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.95))

                if let img = model.image {
                    GeometryReader { geo in
                        Image(uiImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fill) // fill box from center
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped() // crop to frame
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12)) // crop to rounded rect
                } else {
                    // Centered SF Symbol placeholder
                    Image(systemName: model.symbolName)
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .onChange(of: pickerItem) { _, newValue in
            guard let newValue else { return }
            Task {
                if let data = try? await newValue.loadTransferable(type: Data.self),
                   let ui = UIImage(data: data) {
                    await MainActor.run { model.image = ui }
                }
            }
        }
    }
}

*/

/*
import SwiftUI
import PhotosUI

// Shared state so each tile keeps its image even as layouts change.
final class TileModel: ObservableObject, Identifiable {
    let id = UUID()
    @Published var image: UIImage?
    let symbolName: String

    init(symbolName: String = "photo.on.rectangle.angled", image: UIImage? = nil) {
        self.symbolName = symbolName
        self.image = image
    }
}

struct TileItemView: View {
    @ObservedObject var model: TileModel
    @State private var pickerItem: PhotosPickerItem? = nil

    var body: some View {
        // Wrap the ENTIRE tile in a PhotosPicker so taps anywhere trigger it.
        PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
            ZStack {
                // Base black tile
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.95))

                if let img = model.image {
                    // Fill tile but never change its layout size; clip to bounds
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .accessibilityLabel("Chosen Photo")
                } else {
                    // Centered SF Symbol (placeholder)
                    Image(systemName: model.symbolName)
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                        .accessibilityLabel("Pick a photo")
                }
            }
            // Ensure the hit target is the entire rounded rect
            .contentShape(RoundedRectangle(cornerRadius: 12))
            // Clip EVERYTHING (including any overflowing image) to the rounded rect
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .compositingGroup()
        }
        .buttonStyle(.plain) // remove default button styling
        // Load the selected photo
        .onChange(of: pickerItem) { _, newValue in
            guard let newValue else { return }
            Task {
                if let data = try? await newValue.loadTransferable(type: Data.self),
                   let ui = UIImage(data: data) {
                    await MainActor.run { model.image = ui }
                }
            }
        }
    }
}
*/

/*import SwiftUI
import PhotosUI

// Shared state so each tile keeps its image even as layouts change.
final class TileModel: ObservableObject, Identifiable {
    let id = UUID()
    @Published var image: UIImage?
    let symbolName: String

    init(symbolName: String = "photo.on.rectangle.angled", image: UIImage? = nil) {
        self.symbolName = symbolName
        self.image = image
    }
}

struct TileItemView: View {
    @ObservedObject var model: TileModel
    @State private var pickerItem: PhotosPickerItem? = nil

    var body: some View {
        ZStack {
            // Base black tile (kept even when image appears, so edges look clean)
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.black.opacity(0.95))

            if let img = model.image {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .accessibilityLabel("Chosen Photo")
            } else {
                // Centered SF Symbol that launches the picker
                PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                    Image(systemName: model.symbolName)
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                        .accessibilityLabel("Pick a photo")
                }
                .buttonStyle(.plain)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onChange(of: pickerItem) { _, newValue in
            guard let newValue else { return }
            Task {
                // Load the image data from the Photos picker
                if let data = try? await newValue.loadTransferable(type: Data.self),
                   let ui = UIImage(data: data) {
                    await MainActor.run { model.image = ui }
                }
            }
        }
    }
}
*/
