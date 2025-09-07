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
