import SwiftUI

// MARK: - Picker Types

enum LayoutChoiceCount: Int, CaseIterable, Identifiable, Hashable {
    case one = 1, two, three, four
    var id: Int { rawValue }
    var label: String { "Count = \(rawValue)" }
}

struct LayoutOption: Identifiable, Equatable, Hashable {
    let id: String
    let label: String
    let model: LayoutModel
    static func == (lhs: LayoutOption, rhs: LayoutOption) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

// MARK: - Catalog (strategies + JSON recipes)

final class LayoutCatalog: ObservableObject {
    @Published var options: [LayoutOption] = []
    @Published var selected: LayoutOption? = nil
    init() { reload() }

    func reload() {
        var opts: [LayoutOption] = [
            .init(id: "auto", label: "Auto", model: .strategy("auto")),
            .init(id: "L1",   label: "L1",   model: .strategy("L1")),
            .init(id: "L2",   label: "L2",   model: .strategy("L2")),
            .init(id: "L3",   label: "L3",   model: .strategy("L3")),
            .init(id: "L4",   label: "L4",   model: .strategy("L4")),
        ]
        for r in RecipeLoader.loadAll() {
            opts.append(.init(id: "recipe:\(r.id)", label: r.id, model: .recipe(r)))
        }
        options = opts
        if selected == nil { selected = options.first }
    }
}

// MARK: - View

struct ContentView: View {
    @State private var count: LayoutChoiceCount = .three
    @StateObject private var catalog = LayoutCatalog()

    // Persist up to 4 tile models so chosen photos survive layout switches.
    @State private var tiles: [TileModel] = [
        TileModel(symbolName: "photo.on.rectangle.angled"),
        TileModel(symbolName: "camera.fill"),
        TileModel(symbolName: "photo"),
        TileModel(symbolName: "square.stack.3d.down.right")
    ]

    // Export feedback
    @State private var showAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""

    // Live (in-memory) overrides of the current recipe + spacing.
    @State private var editedRecipe: LayoutRecipe? = nil
    @State private var spacing: CGFloat = 6

    // Per-tile edit sheet
    @State private var showEditor = false
    @State private var editingCellIndex: Int? = nil
    @State private var tempCellHeight: CGFloat = 160   // in points for THIS tile
    @State private var tempSpacing: CGFloat = 6

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {

                // Count picker
                Picker("", selection: $count) {
                    ForEach(LayoutChoiceCount.allCases) { c in
                        Text(c.label).tag(c)
                    }
                }
                .pickerStyle(.segmented)

                // Layout picker (strategies + JSON recipes)
                if !catalog.options.isEmpty {
                    Picker("", selection: $catalog.selected) {
                        ForEach(catalog.options) { opt in
                            Text(opt.label).tag(Optional(opt))
                        }
                    }
                    .pickerStyle(.segmented)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .onChange(of: catalog.selected) { _, _ in
                        // Reset overrides when switching to a different layout
                        editedRecipe = nil
                        editingCellIndex = nil
                    }
                }

                // One preview of the chosen layout
                if let chosen = catalog.selected {
                    composedView(model: effectiveModel(from: chosen.model))
                        .id("\(count.rawValue)-\(chosen.id)-\(spacingKey)-\(heightKey)")
                        .animation(.bouncy, value: count)
                        .animation(.bouncy, value: chosen.id)
                }

                Spacer(minLength: 0)
            }
            .padding(16)
            .navigationTitle("Compositional Grid")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        saveComposedImageToPhotos()
                    } label: {
                        Label("Save to Photos", systemImage: "square.and.arrow.down")
                    }
                }
            }
            .alert(alertTitle, isPresented: $showAlert) {
                Button("OK", role: .cancel) {}
            } message: { Text(alertMessage) }

            // Per-tile editor (height for this cell + global spacing)
            .sheet(isPresented: $showEditor) {
                NavigationStack {
                    Form {
                        if case .recipe(let recipe) = currentModel, let idx = editingCellIndex, idx < recipe.cells.count {
                            Section("Tile \(idx + 1) in “\(recipe.id)”") {
                                Slider(value: $tempCellHeight, in: 60...900, step: 1) {
                                    Text("Tile Height")
                                } minimumValueLabel: { Text("60") } maximumValueLabel: { Text("900") }
                                Text("Tile height: \(Int(tempCellHeight)) pt")

                                Slider(value: $tempSpacing, in: 0...32, step: 1) {
                                    Text("Spacing")
                                } minimumValueLabel: { Text("0") } maximumValueLabel: { Text("32") }
                                Text("Spacing: \(Int(tempSpacing)) pt")
                            }
                            Section(footer: Text("Height edits apply only to this tile in the current layout. Spacing is global.")) { EmptyView() }
                        } else {
                            Section {
                                Text("This built-in layout isn’t directly editable.\nPick a JSON recipe to modify.")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .navigationTitle("Modify Tile")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showEditor = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Apply") { applyPerTileEdits() }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    // MARK: - Compose view with live spacing + overrides

    private var currentModel: LayoutModel {
        catalog.selected?.model ?? .strategy("auto")
    }

    private var spacingKey: Int { Int(spacing * 10) }
    private var heightKey: Int {
        if case .recipe(let r) = effectiveModel(from: currentModel) { return Int(r.height) }
        return 0
    }

    @ViewBuilder
    private func composedView(model: LayoutModel) -> some View {
        CompositionalLayout(
            count: count.rawValue,
            spacing: spacing,
            model: model
        ) {
            // Enumerate tiles inline; no helper needed
            ForEach(Array(tiles.prefix(count.rawValue).enumerated()), id: \.element.id) { pair in
                let idx = pair.offset
                let m = pair.element
                TileItemView(
                    model: m,
                    onModifyLayout: { openEditorIfPossible(for: idx) },
                    layoutIsEditable: isEditingARecipe
                )
            }
        }
    }

    private var isEditingARecipe: Bool {
        if case .recipe = currentModel { return true }
        return false
    }

    // Open the editor for ONE tile (by index within current count)
    private func openEditorIfPossible(for index: Int) {
        guard case .recipe(let r) = effectiveModel(from: currentModel) else { return }
        guard index < r.cells.count else { return }

        // Convert the cell's normalized height (0..1) into points for the slider.
        let cell = r.cells[index]
        tempCellHeight = cell.h * r.height
        tempSpacing = spacing
        editingCellIndex = index
        showEditor = true
    }

    // Apply per-tile height + global spacing
    private func applyPerTileEdits() {
        // Global spacing
        spacing = tempSpacing

        guard case .recipe(let r) = currentModel,
              let idx = editingCellIndex, idx < r.cells.count else {
            showEditor = false
            return
        }

        // Modify ONLY this cell's height (h), keeping x/y/w the same.
        var cells = r.cells
        let old = cells[idx]
        let newH = max(0.0, min(1.0, tempCellHeight / r.height)) // clamp 0..1
        cells[idx] = LayoutRecipe.Cell(slot: old.slot, x: old.x, y: old.y, w: old.w, h: newH)

        // Keep recipe height as-is; only cell h changed.
        editedRecipe = LayoutRecipe(id: r.id, height: r.height, cells: cells)

        showEditor = false
    }

    private func effectiveModel(from model: LayoutModel) -> LayoutModel {
        switch model {
        case .strategy:
            return model
        case .recipe(let r):
            if let override = editedRecipe, override.id == r.id {
                return .recipe(override)
            } else {
                return .recipe(r)
            }
        }
    }

    // MARK: - High-res export (shows real pixel size in alert)

    private func saveComposedImageToPhotos() {
        guard let chosen = catalog.selected else { return }

        let baseLogicalWidth = UIScreen.main.bounds.width - 32  // 16pt padding each side
        let targetPixelWidth: CGFloat = 3000
        let scale = max(1, targetPixelWidth / baseLogicalWidth)

        let view = composedView(model: effectiveModel(from: chosen.model))
            .frame(width: baseLogicalWidth)
            .background(Color.white)

        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        renderer.proposedSize = .init(CGSize(width: baseLogicalWidth, height: .infinity))

        guard let uiImage = renderer.uiImage else {
            alertTitle = "Error"
            alertMessage = "Could not render image."
            showAlert = true
            return
        }

        PhotoLibrarySaver.save(uiImage) { result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    let pxW = Int(uiImage.size.width  * uiImage.scale)
                    let pxH = Int(uiImage.size.height * uiImage.scale)
                    alertTitle = "Saved"
                    alertMessage = "Image saved to Photos (\(pxW)×\(pxH) px)."
                case .failure(let error):
                    alertTitle = "Not Saved"
                    alertMessage = error.localizedDescription
                }
                showAlert = true
            }
        }
    }
}

#Preview { ContentView() }



/*
import SwiftUI

// UI enum for the count picker label only.
enum LayoutChoiceCount: Int, CaseIterable, Identifiable, Hashable {
    case one = 1, two, three, four
    var id: Int { rawValue }
    var label: String { "Count = \(rawValue)" }
}

// Picker option (id-based hash/eq so we don't need LayoutModel Equatable)
struct LayoutOption: Identifiable, Equatable, Hashable {
    let id: String
    let label: String
    let model: LayoutModel
    static func == (lhs: LayoutOption, rhs: LayoutOption) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

// Catalog merges built-in strategies with JSON recipes
final class LayoutCatalog: ObservableObject {
    @Published var options: [LayoutOption] = []
    @Published var selected: LayoutOption? = nil
    init() { reload() }

    func reload() {
        var opts: [LayoutOption] = [
            .init(id: "auto", label: "Auto", model: .strategy("auto")),
            .init(id: "L1",   label: "L1",   model: .strategy("L1")),
            .init(id: "L2",   label: "L2",   model: .strategy("L2")),
            .init(id: "L3",   label: "L3",   model: .strategy("L3")),
            .init(id: "L4",   label: "L4",   model: .strategy("L4")),
        ]
        for r in RecipeLoader.loadAll() {
            opts.append(.init(id: "recipe:\(r.id)", label: r.id, model: .recipe(r)))
        }
        options = opts
        if selected == nil { selected = options.first }
    }
}

struct ContentView: View {
    @State private var count: LayoutChoiceCount = .three
    @StateObject private var catalog = LayoutCatalog()

    // Keep 4 tile models so chosen photos persist when switching layouts
    @State private var tiles: [TileModel] = [
        TileModel(symbolName: "photo.on.rectangle.angled"),
        TileModel(symbolName: "camera.fill"),
        TileModel(symbolName: "photo"),
        TileModel(symbolName: "square.stack.3d.down.right")
    ]

    // Export alert
    @State private var showAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""

    // Live (in-memory) edits to the current recipe and spacing
    @State private var editedRecipe: LayoutRecipe? = nil
    @State private var spacing: CGFloat = 6

    // Layout editor sheet
    @State private var showEditor = false
    @State private var tempHeight: CGFloat = 240      // temp controls bound to sliders
    @State private var tempSpacing: CGFloat = 6

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {

                // Count picker
                Picker("", selection: $count) {
                    ForEach(LayoutChoiceCount.allCases) { c in
                        Text(c.label).tag(c)
                    }
                }
                .pickerStyle(.segmented)

                // Layout picker (strategies + JSON recipes)
                if !catalog.options.isEmpty {
                    Picker("", selection: $catalog.selected) {
                        ForEach(catalog.options) { opt in
                            Text(opt.label).tag(Optional(opt))
                        }
                    }
                    .pickerStyle(.segmented)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .onChange(of: catalog.selected) { _, _ in
                        // reset edits when switching layouts
                        editedRecipe = nil
                    }
                }

                // One preview of the chosen layout
                if let chosen = catalog.selected {
                    composedView(model: effectiveModel(from: chosen.model))
                        .id("\(count.rawValue)-\(chosen.id)-\(spacingKey)-\(heightKey)")
                        .animation(.bouncy, value: count)
                        .animation(.bouncy, value: chosen.id)
                }

                Spacer(minLength: 0)
            }
            .padding(16)
            .navigationTitle("Compositional Grid")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        saveComposedImageToPhotos()
                    } label: {
                        Label("Save to Photos", systemImage: "square.and.arrow.down")
                    }
                }
            }
            .alert(alertTitle, isPresented: $showAlert) {
                Button("OK", role: .cancel) {}
            } message: { Text(alertMessage) }

            // Simple layout editor sheet (height + spacing)
            .sheet(isPresented: $showEditor) {
                NavigationStack {
                    Form {
                        if case .recipe(let recipe) = currentModel {
                            Section("Layout: \(recipe.id)") {
                                Slider(value: $tempHeight, in: 120...900, step: 1) {
                                    Text("Height")
                                } minimumValueLabel: {
                                    Text("120")
                                } maximumValueLabel: {
                                    Text("900")
                                }
                                Text("Height: \(Int(tempHeight)) pt")

                                Slider(value: $tempSpacing, in: 0...32, step: 1) {
                                    Text("Spacing")
                                } minimumValueLabel: {
                                    Text("0")
                                } maximumValueLabel: {
                                    Text("32")
                                }
                                Text("Spacing: \(Int(tempSpacing)) pt")
                            }
                        } else {
                            Section {
                                Text("This built-in layout isn’t directly editable.\nPick a JSON recipe to modify.")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .navigationTitle("Modify Layout")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showEditor = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Apply") { applyEdits() }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    // MARK: - Compose View with live spacing + editable recipe
    private var currentModel: LayoutModel {
        catalog.selected?.model ?? .strategy("auto")
    }

    private var spacingKey: Int { Int(spacing * 10) }
    private var heightKey: Int {
        if case .recipe(let r) = effectiveModel(from: currentModel) { return Int(r.height) }
        return 0
    }

    @ViewBuilder
    private func composedView(model: LayoutModel) -> some View {
        CompositionalLayout(
            count: count.rawValue,
            spacing: spacing,
            model: model
        ) {
            ForEach(Array(tiles.prefix(count.rawValue))) { m in
                TileItemView(
                    model: m,
                    onModifyLayout: { openEditorIfPossible() },
                    layoutIsEditable: isEditingARecipe
                )
            }
        }
    }

    private var isEditingARecipe: Bool {
        if case .recipe = currentModel { return true }
        return false
    }

    private func openEditorIfPossible() {
        guard case .recipe(let r) = effectiveModel(from: currentModel) else { return }
        // Preload temp controls from current state
        tempHeight = r.height
        tempSpacing = spacing
        showEditor = true
    }

    private func applyEdits() {
        // Apply spacing always
        spacing = tempSpacing

        // If current is a recipe, override its height in-memory
        if case .recipe(let r) = currentModel {
            var copy = r
            copy = LayoutRecipe(id: r.id, height: tempHeight, cells: r.cells)
            editedRecipe = copy
        }
        showEditor = false
    }

    private func effectiveModel(from model: LayoutModel) -> LayoutModel {
        switch model {
        case .strategy:
            return model
        case .recipe(let r):
            if let override = editedRecipe, override.id == r.id {
                return .recipe(override)
            } else {
                return .recipe(r)
            }
        }
    }

    // MARK: - High-res export (same as before, shows real pixels in alert)
    private func saveComposedImageToPhotos() {
        guard let chosen = catalog.selected else { return }

        let baseLogicalWidth = UIScreen.main.bounds.width - 32  // padding 16 on each side
        let targetPixelWidth: CGFloat = 3000
        let scale = max(1, targetPixelWidth / baseLogicalWidth)

        let view = composedView(model: effectiveModel(from: chosen.model))
            .frame(width: baseLogicalWidth)
            .background(Color.white)

        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        renderer.proposedSize = .init(CGSize(width: baseLogicalWidth, height: .infinity))

        guard let uiImage = renderer.uiImage else {
            alertTitle = "Error"
            alertMessage = "Could not render image."
            showAlert = true
            return
        }

        PhotoLibrarySaver.save(uiImage) { result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    let pxW = Int(uiImage.size.width  * uiImage.scale)
                    let pxH = Int(uiImage.size.height * uiImage.scale)
                    alertTitle = "Saved"
                    alertMessage = "Image saved to Photos (\(pxW)×\(pxH) px)."
                case .failure(let error):
                    alertTitle = "Not Saved"
                    alertMessage = error.localizedDescription
                }
                showAlert = true
            }
        }
    }
}

#Preview { ContentView() }
*/
/*
import SwiftUI

// UI enum for the count picker label only.
enum LayoutChoiceCount: Int, CaseIterable, Identifiable, Hashable {
    case one = 1, two, three, four
    var id: Int { rawValue }
    var label: String { "Count = \(rawValue)" }
}

// Picker option (id-based hash/eq so we don't need LayoutModel Equatable)
struct LayoutOption: Identifiable, Equatable, Hashable {
    let id: String
    let label: String
    let model: LayoutModel
    static func == (lhs: LayoutOption, rhs: LayoutOption) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

// Catalog merges built-in strategies with JSON recipes
final class LayoutCatalog: ObservableObject {
    @Published var options: [LayoutOption] = []
    @Published var selected: LayoutOption? = nil
    init() { reload() }

    func reload() {
        var opts: [LayoutOption] = [
            .init(id: "auto", label: "Auto", model: .strategy("auto")),
            .init(id: "L1",   label: "L1",   model: .strategy("L1")),
            .init(id: "L2",   label: "L2",   model: .strategy("L2")),
            .init(id: "L3",   label: "L3",   model: .strategy("L3")),
            .init(id: "L4",   label: "L4",   model: .strategy("L4")),
        ]
        for r in RecipeLoader.loadAll() {
            opts.append(.init(id: "recipe:\(r.id)", label: r.id, model: .recipe(r)))
        }
        options = opts
        if selected == nil { selected = options.first }
    }
}

struct ContentView: View {
    @State private var count: LayoutChoiceCount = .three
    @StateObject private var catalog = LayoutCatalog()

    // Keep 4 tile models so chosen photos persist when switching layouts
    @State private var tiles: [TileModel] = [
        TileModel(symbolName: "photo.on.rectangle.angled"),
        TileModel(symbolName: "camera.fill"),
        TileModel(symbolName: "photo"),
        TileModel(symbolName: "square.stack.3d.down.right")
    ]

    // Save-to-Photos alert
    @State private var showAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {

                // Count picker
                Picker("", selection: $count) {
                    ForEach(LayoutChoiceCount.allCases) { c in
                        Text(c.label).tag(c)
                    }
                }
                .pickerStyle(.segmented)

                // Layout picker (strategies + JSON recipes)
                if !catalog.options.isEmpty {
                    Picker("", selection: $catalog.selected) {
                        ForEach(catalog.options) { opt in
                            Text(opt.label).tag(Optional(opt))
                        }
                    }
                    .pickerStyle(.segmented)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }

                // One preview of the chosen layout
                if let chosen = catalog.selected {
                    composedView(model: chosen.model)
                        .id("\(count.rawValue)-\(chosen.id)")
                        .animation(.bouncy, value: count)
                        .animation(.bouncy, value: chosen.id)
                }

                Spacer(minLength: 0)
            }
            .padding(16)
            .navigationTitle("Compositional Grid")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        saveComposedImageToPhotos()
                    } label: {
                        Label("Save to Photos", systemImage: "square.and.arrow.down")
                    }
                }
            }
            .alert(alertTitle, isPresented: $showAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
    }

    // The exact view we show/save
    @ViewBuilder
    private func composedView(model: LayoutModel) -> some View {
        CompositionalLayout(
            count: count.rawValue,
            model: model
        ) {
            ForEach(Array(tiles.prefix(count.rawValue))) { model in
                TileItemView(model: model)
            }
        }
    }

    /// Render the composed view to a very high-resolution UIImage and save to Photos.
    private func saveComposedImageToPhotos() {
        guard let chosen = catalog.selected else { return }

        // 1) Base logical width we lay out at (match on-screen width minus padding)
        let baseLogicalWidth = UIScreen.main.bounds.width - 32  // 16pt padding left/right

        // 2) Desired target pixel width for export (tweak as you like)
        let targetPixelWidth: CGFloat = 3000  // e.g. ~3K px wide output

        // 3) Compute renderer scale to reach target pixel width
        let scale = max(1, targetPixelWidth / baseLogicalWidth)

        // 4) Build the same view you show on screen, but fix the width and give a background
        let view = composedView(model: chosen.model)
            .frame(width: baseLogicalWidth)        // fixes measured width for layout
            .background(Color.white)               // solid background (no transparency)

        // 5) Render with ImageRenderer at computed scale
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        renderer.proposedSize = .init(CGSize(width: baseLogicalWidth, height: .infinity))
        // ^ Propose the fixed width; height is computed from your layout

        guard let uiImage = renderer.uiImage else {
            alertTitle = "Error"
            alertMessage = "Could not render image."
            showAlert = true
            return
        }   
        PhotoLibrarySaver.save(uiImage) { result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    let pxW = Int(uiImage.size.width  * uiImage.scale)
                    let pxH = Int(uiImage.size.height * uiImage.scale)
                    alertTitle = "Saved"
                    alertMessage = "Image saved to Photos (\(pxW)×\(pxH) px)."
                case .failure(let error):
                    alertTitle = "Not Saved"
                    alertMessage = error.localizedDescription
                }
                showAlert = true
            }
        }


    }
}

#Preview { ContentView() }

*/

/*
import SwiftUI

// UI enum for the count picker label only.
enum LayoutChoiceCount: Int, CaseIterable, Identifiable, Hashable {
    case one = 1, two, three, four
    var id: Int { rawValue }
    var label: String { "Count = \(rawValue)" }
}

// Picker option (id-based hash/eq so we don't need LayoutModel Equatable)
struct LayoutOption: Identifiable, Equatable, Hashable {
    let id: String
    let label: String
    let model: LayoutModel
    static func == (lhs: LayoutOption, rhs: LayoutOption) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

// Catalog merges built-in strategies with JSON recipes
final class LayoutCatalog: ObservableObject {
    @Published var options: [LayoutOption] = []
    @Published var selected: LayoutOption? = nil
    init() { reload() }

    func reload() {
        var opts: [LayoutOption] = [
            .init(id: "auto", label: "Auto", model: .strategy("auto")),
            .init(id: "L1",   label: "L1",   model: .strategy("L1")),
            .init(id: "L2",   label: "L2",   model: .strategy("L2")),
            .init(id: "L3",   label: "L3",   model: .strategy("L3")),
            .init(id: "L4",   label: "L4",   model: .strategy("L4")),
        ]
        for r in RecipeLoader.loadAll() {
            opts.append(.init(id: "recipe:\(r.id)", label: r.id, model: .recipe(r)))
        }
        options = opts
        if selected == nil { selected = options.first }
    }
}

struct ContentView: View {
    @State private var count: LayoutChoiceCount = .three
    @StateObject private var catalog = LayoutCatalog()

    // Keep 4 tile models so chosen photos persist when switching layouts
    @State private var tiles: [TileModel] = [
        TileModel(symbolName: "photo.on.rectangle.angled"),
        TileModel(symbolName: "camera.fill"),
        TileModel(symbolName: "photo"),
        TileModel(symbolName: "square.stack.3d.down.right")
    ]

    // Save-to-Photos alert
    @State private var showAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {

                // Count picker
                Picker("", selection: $count) {
                    ForEach(LayoutChoiceCount.allCases) { c in
                        Text(c.label).tag(c)
                    }
                }
                .pickerStyle(.segmented)

                // Layout picker (strategies + JSON recipes)
                if !catalog.options.isEmpty {
                    Picker("", selection: $catalog.selected) {
                        ForEach(catalog.options) { opt in
                            Text(opt.label).tag(Optional(opt))
                        }
                    }
                    .pickerStyle(.segmented)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }

                // One preview of the chosen layout
                if let chosen = catalog.selected {
                    composedView(model: chosen.model)
                        .id("\(count.rawValue)-\(chosen.id)")
                        .animation(.bouncy, value: count)
                        .animation(.bouncy, value: chosen.id)
                }

                Spacer(minLength: 0)
            }
            .padding(16)
            .navigationTitle("Compositional Grid")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        saveComposedImageToPhotos()
                    } label: {
                        Label("Save to Photos", systemImage: "square.and.arrow.down")
                    }
                }
            }
            .alert(alertTitle, isPresented: $showAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
    }

    // The exact view we show/save
    @ViewBuilder
    private func composedView(model: LayoutModel) -> some View {
        CompositionalLayout(
            count: count.rawValue,
            model: model
        ) {
            ForEach(Array(tiles.prefix(count.rawValue))) { model in
                TileItemView(model: model)
            }
        }
    }

    // Render the composed view to UIImage and save to Photos
    private func saveComposedImageToPhotos() {
        guard let chosen = catalog.selected else { return }
        let view = composedView(model: chosen.model)

        // iOS 16+: SwiftUI ImageRenderer to capture the view
        let renderer = ImageRenderer(content: view)
        renderer.scale = UIScreen.main.scale

        guard let uiImage = renderer.uiImage else {
            alertTitle = "Error"
            alertMessage = "Could not render image."
            showAlert = true
            return
        }

        PhotoLibrarySaver.save(uiImage) { result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    alertTitle = "Saved"
                    alertMessage = "Image saved to your Photos."
                case .failure(let error):
                    alertTitle = "Not Saved"
                    alertMessage = error.localizedDescription
                }
                showAlert = true
            }
        }
    }
}

#Preview { ContentView() }

*/
/*
import SwiftUI

// UI enum for the count picker label only.
enum LayoutChoiceCount: Int, CaseIterable, Identifiable, Hashable {
    case one = 1, two, three, four
    var id: Int { rawValue }
    var label: String { "Count = \(rawValue)" }
}

// Picker option (id-based hash/eq so we don't need LayoutModel Equatable)
struct LayoutOption: Identifiable, Equatable, Hashable {
    let id: String
    let label: String
    let model: LayoutModel
    static func == (lhs: LayoutOption, rhs: LayoutOption) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

// Catalog merges built-in strategies with JSON recipes
final class LayoutCatalog: ObservableObject {
    @Published var options: [LayoutOption] = []
    @Published var selected: LayoutOption? = nil
    init() { reload() }

    func reload() {
        var opts: [LayoutOption] = [
            .init(id: "auto", label: "Auto", model: .strategy("auto")),
            .init(id: "L1",   label: "L1",   model: .strategy("L1")),
            .init(id: "L2",   label: "L2",   model: .strategy("L2")),
            .init(id: "L3",   label: "L3",   model: .strategy("L3")),
            .init(id: "L4",   label: "L4",   model: .strategy("L4")),
        ]
        for r in RecipeLoader.loadAll() {
            opts.append(.init(id: "recipe:\(r.id)", label: r.id, model: .recipe(r)))
        }
        options = opts
        if selected == nil { selected = options.first }
    }
}

struct ContentView: View {
    @State private var count: LayoutChoiceCount = .three
    @StateObject private var catalog = LayoutCatalog()

    // Keep 4 tile models so chosen photos persist when switching layouts
    @State private var tiles: [TileModel] = [
        TileModel(symbolName: "photo.on.rectangle.angled"),
        TileModel(symbolName: "camera.fill"),
        TileModel(symbolName: "photo"),
        TileModel(symbolName: "square.stack.3d.down.right")
    ]

    // Share sheet state
    @State private var shareItems: [Any] = []
    @State private var isSharing = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {

                // Count picker
                Picker("", selection: $count) {
                    ForEach(LayoutChoiceCount.allCases) { c in
                        Text(c.label).tag(c)
                    }
                }
                .pickerStyle(.segmented)

                // Layout picker (strategies + JSON recipes)
                if !catalog.options.isEmpty {
                    Picker("", selection: $catalog.selected) {
                        ForEach(catalog.options) { opt in
                            Text(opt.label).tag(Optional(opt))
                        }
                    }
                    .pickerStyle(.segmented)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }

                // One preview of the chosen layout
                if let chosen = catalog.selected {
                    composedView(model: chosen.model)
                        .id("\(count.rawValue)-\(chosen.id)")
                        .animation(.bouncy, value: count)
                        .animation(.bouncy, value: chosen.id)
                }

                Spacer(minLength: 0)
            }
            .padding(16)
            .navigationTitle("Compositional Grid")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        exportComposedImage()
                    } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .sheet(isPresented: $isSharing) {
                ShareSheet(items: shareItems)
            }
        }
    }

    // The exact view we show/export
    @ViewBuilder
    private func composedView(model: LayoutModel) -> some View {
        CompositionalLayout(
            count: count.rawValue,
            model: model
        ) {
            ForEach(Array(tiles.prefix(count.rawValue))) { model in
                TileItemView(model: model)
            }
        }
    }

    // Render the composed view to UIImage and open system share sheet
    private func exportComposedImage() {
        guard let chosen = catalog.selected else { return }
        let view = composedView(model: chosen.model)

        // Use SwiftUI ImageRenderer (iOS 16+)
        let renderer = ImageRenderer(content: view)
        renderer.scale = UIScreen.main.scale
        if let uiImage = renderer.uiImage {
            shareItems = [uiImage]
            isSharing = true
        }
    }
}

#Preview { ContentView() }
*/
/*
import SwiftUI

// UI enum for the count picker label only.
enum LayoutChoiceCount: Int, CaseIterable, Identifiable, Hashable {
    case one = 1, two, three, four
    var id: Int { rawValue }
    var label: String { "Count = \(rawValue)" }
}

// A picker option that points to a model defined in CompositionalLayout.swift
struct LayoutOption: Identifiable, Equatable, Hashable {
    let id: String      // stable id shown in picker
    let label: String   // human-friendly
    let model: LayoutModel

    // Equality + hashing are id-based, so we don't need LayoutModel to conform.
    static func == (lhs: LayoutOption, rhs: LayoutOption) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

// Catalog that merges built-in strategies with any JSON recipes found in the bundle.
final class LayoutCatalog: ObservableObject {
    @Published var options: [LayoutOption] = []
    @Published var selected: LayoutOption? = nil

    init() { reload() }

    func reload() {
        var opts: [LayoutOption] = []

        // Built-in strategy options
        opts.append(.init(id: "auto", label: "Auto", model: .strategy("auto")))
        opts.append(.init(id: "L1",   label: "L1",   model: .strategy("L1")))
        opts.append(.init(id: "L2",   label: "L2",   model: .strategy("L2")))
        opts.append(.init(id: "L3",   label: "L3",   model: .strategy("L3")))
        opts.append(.init(id: "L4",   label: "L4",   model: .strategy("L4")))

        // JSON recipes discovered in bundle
        let recipes = RecipeLoader.loadAll() // from CompositionalLayout.swift
        for r in recipes {
            opts.append(.init(id: "recipe:\(r.id)", label: r.id, model: .recipe(r)))
        }

        options = opts
        if selected == nil { selected = options.first }
    }
}

struct ContentView: View {
    @State private var count: LayoutChoiceCount = .three
    @StateObject private var catalog = LayoutCatalog()

    // Keep 4 tile models around so state (picked images) persists across layout changes.
    @State private var tiles: [TileModel] = [
        TileModel(symbolName: "photo.on.rectangle.angled"),
        TileModel(symbolName: "camera.fill"),
        TileModel(symbolName: "photo"),
        TileModel(symbolName: "square.stack.3d.down.right")
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {

                // Count picker
                Picker("", selection: $count) {
                    ForEach(LayoutChoiceCount.allCases) { c in
                        Text(c.label).tag(c)
                    }
                }
                .pickerStyle(.segmented)

                // Layout picker (strategies + JSON recipes)
                if !catalog.options.isEmpty {
                    Picker("", selection: $catalog.selected) {
                        ForEach(catalog.options) { opt in
                            Text(opt.label).tag(Optional(opt))
                        }
                    }
                    .pickerStyle(.segmented)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }

                // Exactly one preview of the chosen layout
                if let chosen = catalog.selected {
                    CompositionalLayout(
                        count: count.rawValue,
                        model: chosen.model
                    ) {
                        // Provide exactly `count` custom tiles
                        ForEach(Array(tiles.prefix(count.rawValue))) { model in
                            TileItemView(model: model)
                        }
                    }
                    // Force recomposition if either count or selected layout changes
                    .id("\(count.rawValue)-\(chosen.id)")
                    .animation(.bouncy, value: count)
                    .animation(.bouncy, value: chosen.id)
                }

                Spacer(minLength: 0)
            }
            .padding(16)
            .navigationTitle("Compositional Grid")
        }
    }
}

#Preview {
    ContentView()
}

*/

/*
import SwiftUI

// UI enum for the count picker label only.
enum LayoutChoiceCount: Int, CaseIterable, Identifiable, Hashable {
    case one = 1, two, three, four
    var id: Int { rawValue }
    var label: String { "Count = \(rawValue)" }
}

struct LayoutOption: Identifiable, Equatable, Hashable {
    let id: String      // stable id shown in picker
    let label: String   // human-friendly
    let model: LayoutModel

    // Equality + hashing are id-based, so we don't need LayoutModel to conform.
    static func == (lhs: LayoutOption, rhs: LayoutOption) -> Bool {
        lhs.id == rhs.id
    }
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}


// Catalog that merges built-in strategies with any JSON recipes found in the bundle.
final class LayoutCatalog: ObservableObject {
    @Published var options: [LayoutOption] = []
    @Published var selected: LayoutOption? = nil

    init() {
        reload()
    }

    func reload() {
        var opts: [LayoutOption] = []

        // Built-in strategy options
        opts.append(.init(id: "auto", label: "Auto", model: .strategy("auto")))
        opts.append(.init(id: "L1",   label: "L1",   model: .strategy("L1")))
        opts.append(.init(id: "L2",   label: "L2",   model: .strategy("L2")))
        opts.append(.init(id: "L3",   label: "L3",   model: .strategy("L3")))
        opts.append(.init(id: "L4",   label: "L4",   model: .strategy("L4")))

        // JSON recipes discovered in bundle
        let recipes = RecipeLoader.loadAll() // from CompositionalLayout.swift
        for r in recipes {
            opts.append(.init(id: "recipe:\(r.id)", label: r.id, model: .recipe(r)))
        }

        options = opts
        if selected == nil { selected = options.first }
    }
}

struct ContentView: View {
    @State private var count: LayoutChoiceCount = .three
    @StateObject private var catalog = LayoutCatalog()

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {

                // Count picker
                Picker("", selection: $count) {
                    ForEach(LayoutChoiceCount.allCases) { c in
                        Text(c.label).tag(c)
                    }
                }
                .pickerStyle(.segmented)

                // Layout picker (strategies + JSON recipes)
                if !catalog.options.isEmpty {
                    // Bind directly to the @Published optional; works because LayoutOption is Hashable
                    Picker("", selection: $catalog.selected) {
                        ForEach(catalog.options) { opt in
                            Text(opt.label).tag(Optional(opt))
                        }
                    }
                    .pickerStyle(.segmented)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }

                // Exactly one preview of the chosen layout
                if let chosen = catalog.selected {
                    CompositionalLayout(
                        count: count.rawValue,
                        model: chosen.model
                    ) {
                        // Provide exactly `count` tiles
                        ForEach(0..<count.rawValue, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 12)
                                .fill(.black.opacity(0.9).gradient)
                        }
                    }
                    // force recomposition if either count or selected layout changes
                    .id("\(count.rawValue)-\(chosen.id)")
                    .animation(.bouncy, value: count)
                    .animation(.bouncy, value: chosen.id)
                }

                Spacer(minLength: 0)
            }
            .padding(16)
            .navigationTitle("Compositional Grid")
        }
    }
}

#Preview {
    ContentView()
}

*/

/*
import SwiftUI

enum LayoutChoice: Int, CaseIterable, Identifiable {
    case auto = -1
    case one = 0
    case two = 1
    case three = 2
    case four = 3

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .auto:  return "Auto"
        case .one:   return "L1"
        case .two:   return "L2"
        case .three: return "L3"
        case .four:  return "L4"
        }
    }
}

struct ContentView: View {
    @State private var count: Int = 3
    @State private var layoutChoice: LayoutChoice = .auto

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {

                // Count picker
                Picker("", selection: $count) {
                    ForEach(1...4, id: \.self) { n in
                        Text("Count = \(n)").tag(n)
                    }
                }
                .pickerStyle(.segmented)

                // Layout picker
                Picker("", selection: $layoutChoice) {
                    ForEach(LayoutChoice.allCases) { choice in
                        Text(choice.label).tag(choice)
                    }
                }
                .pickerStyle(.segmented)

                // Exactly one preview of the chosen layout
                CompositionalLayout(
                    count: count,
                    layout: layoutChoice
                ) {
                    // Provide exactly `count` tiles
                    ForEach(0..<count, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 12)
                            .fill(.black.opacity(0.9).gradient)
                    }
                }
                .id("\(count)-\(layoutChoice.rawValue)") // force recompute when either changes
                .animation(.bouncy, value: count)
                .animation(.bouncy, value: layoutChoice)

                Spacer(minLength: 0)
            }
            .padding(16)
            .navigationTitle("Compositional Grid")
        }
    }
}

#Preview {
    ContentView()
}
*/

/*
import SwiftUI

enum LayoutChoice: Int, CaseIterable, Identifiable {
    case auto = -1
    case one = 0
    case two = 1
    case three = 2
    case four = 3

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .auto:  return "Auto"
        case .one:   return "L1"
        case .two:   return "L2"
        case .three: return "L3"
        case .four:  return "L4"
        }
    }
}

struct ContentView: View {
    @State private var count: Int = 3
    @State private var layoutChoice: LayoutChoice = .auto

    var body: some View {
        NavigationStack {
            ScrollView(.vertical) {
                LazyVStack(spacing: 12) {

                    // Count picker
                    Picker("", selection: $count) {
                        ForEach(1...4, id: \.self) { n in
                            Text("Count = \(n)").tag(n)
                        }
                    }
                    .pickerStyle(.segmented)

                    // Layout picker
                    Picker("", selection: $layoutChoice) {
                        ForEach(LayoutChoice.allCases) { choice in
                            Text(choice.label).tag(choice)
                        }
                    }
                    .pickerStyle(.segmented)

                    CompositionalLayout(
                        count: count,
                        layout: layoutChoice
                    ) {
                        ForEach(0...20, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 10)
                                .fill(.black.opacity(0.9).gradient)
                        }
                    }
                    // Force a fresh composition when layout changes
                    .id(layoutChoice)
                    .animation(.bouncy, value: count)
                    .animation(.bouncy, value: layoutChoice)
                }
                .padding(16)
            }
            .navigationTitle("Compositional Grid")
        }
    }
}

#Preview {
    ContentView()
}
*/
/*
import SwiftUI

enum LayoutChoice: Int, CaseIterable, Identifiable {
    case auto = -1
    case one = 0
    case two = 1
    case three = 2
    case four = 3

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .auto: return "Auto"
        case .one: return "L1"
        case .two: return "L2"
        case .three: return "L3"
        case .four: return "L4"
        }
    }
}

struct ContentView: View {
    @State private var count: Int = 3
    @State private var layoutChoice: LayoutChoice = .auto

    var body: some View {
        NavigationStack {
            ScrollView(.vertical) {
                LazyVStack(spacing: 6) {
                    // Count picker
                    Picker("", selection: $count) {
                        ForEach(1...4, id: \.self) {
                            Text("Count = \($0)").tag($0)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.bottom, 10)

                    // Layout picker
                    Picker("", selection: $layoutChoice) {
                        ForEach(LayoutChoice.allCases) { choice in
                            Text(choice.label).tag(choice)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.bottom, 10)

                    CompositionalLayout(
                        count: count,
                        layout: layoutChoice
                    ) {
                        ForEach(0...20, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 10)
                                .fill(.black.opacity(0.9).gradient)
                        }
                    }
                    .animation(.bouncy, value: count)
                    .animation(.bouncy, value: layoutChoice)
                }
                .padding(15)
            }
            .navigationTitle("Compositional Grid")
        }
    }
}

#Preview {
    ContentView()
}
*/
/*
import SwiftUI

struct ContentView: View {
    @State private var count: Int = 3
    var body: some View {
        NavigationStack {
            ScrollView(.vertical) {
                LazyVStack(spacing: 6) {
                    PickerView()
                        .padding(.bottom, 10)
                    
                    CompositionalLayout(count: count) {
                        ForEach(0...20, id: \.self) { item in
                            RoundedRectangle(cornerRadius: 10)
                                .fill(.black.opacity(0.9).gradient)
                        }
                    }
                    .animation(.bouncy, value: count)
                }
                .padding(15)
            }
            .navigationTitle("Compositional Grid")
        }
    }
    
    @ViewBuilder
    func PickerView() -> some View {
        Picker("", selection: $count) {
            ForEach(1...4, id: \.self) {
                Text("Count = \($0)")
                    .tag($0)
            }
        }
        .pickerStyle(.segmented)
    }
}

#Preview {
    ContentView()
}
*/
