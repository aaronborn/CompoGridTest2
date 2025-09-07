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
