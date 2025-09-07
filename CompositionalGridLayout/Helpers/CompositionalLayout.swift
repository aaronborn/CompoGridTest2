//
//  CompositionalLayout.swift
//  CompositionalGridLayout
//

//



import SwiftUI

// MARK: - Dynamic Layout Model

/// Either a Swift strategy (code) or a JSON recipe.
enum LayoutModel {
    case strategy(String)        // e.g., "L1", "auto"
    case recipe(LayoutRecipe)    // loaded from JSON
}

// MARK: - Strategy Pattern

protocol LayoutStrategy {
    var id: String { get }
    func render(_ items: [SubviewsCollection.Element], spacing: CGFloat) -> AnyView
}

final class LayoutRegistry {
    static let shared = LayoutRegistry()
    private var map: [String: any LayoutStrategy] = [:]

    init() {
        // Register built-ins
        register(AutoStrategy())
        register(L1Strategy())
        register(L2Strategy())
        register(L3Strategy())
        register(L4Strategy())
    }

    func register(_ s: any LayoutStrategy) { map[s.id] = s }
    func strategy(_ id: String) -> (any LayoutStrategy)? { map[id] }
}

// MARK: Built-in Strategies (mirror your previous Layout1..4)

struct L1Strategy: LayoutStrategy {
    let id = "L1"

    func render(_ c: [SubviewsCollection.Element], spacing: CGFloat) -> AnyView {
        AnyView(
            GeometryReader { geo in
                let width = geo.size.width - spacing

                HStack(spacing: spacing) {
                    if let first = c.first {
                        first
                    }
                    if c.count > 1 {
                        VStack(spacing: spacing) {
                            ForEach(c.dropFirst()) {
                                $0.frame(width: width * 0.33)
                            }
                        }
                    }
                }
            }
            .frame(height: 200)
        )
    }
}

struct L2Strategy: LayoutStrategy {
    let id = "L2"

    func render(_ c: [SubviewsCollection.Element], spacing: CGFloat) -> AnyView {
        AnyView(
            HStack(spacing: spacing) {
                ForEach(c) { $0 }
            }
            .frame(height: c.count == 1 ? 200 : 100)
        )
    }
}

struct L3Strategy: LayoutStrategy {
    let id = "L3"

    func render(_ c: [SubviewsCollection.Element], spacing: CGFloat) -> AnyView {
        AnyView(
            GeometryReader { geo in
                let width = geo.size.width - spacing

                HStack(spacing: spacing) {
                    if c.count == 4 {
                        HStack(spacing: spacing) {
                            VStack(spacing: spacing) {
                                ForEach(c.prefix(2)) { $0 }
                            }
                            VStack(spacing: spacing) {
                                ForEach(c.dropFirst().dropFirst()) { $0 }
                            }
                        }
                    } else {
                        if let first = c.first {
                            first.frame(width: c.count == 1 ? nil : width * 0.33)
                        }
                        if c.count > 1 {
                            VStack(spacing: spacing) {
                                ForEach(c.dropFirst()) { $0 }
                            }
                        }
                    }
                }
            }
            .frame(height: c.count == 4 ? 300 : 200)
        )
    }
}

struct L4Strategy: LayoutStrategy {
    let id = "L4"

    func render(_ c: [SubviewsCollection.Element], spacing: CGFloat) -> AnyView {
        AnyView(
            HStack(spacing: spacing) {
                ForEach(c) { $0 }
            }
            .frame(height: 230)
        )
    }
}

/// Special "auto" strategy: choose one based on `items.count`.
struct AutoStrategy: LayoutStrategy {
    let id = "auto"

    func render(_ c: [SubviewsCollection.Element], spacing: CGFloat) -> AnyView {
        guard !c.isEmpty else { return AnyView(EmptyView()) }
        let pick = (max(1, c.count) - 1) % 4
        let chosen: any LayoutStrategy
        switch pick {
        case 0: chosen = L1Strategy()
        case 1: chosen = L2Strategy()
        case 2: chosen = L3Strategy()
        default: chosen = L4Strategy()
        }
        return chosen.render(c, spacing: spacing)
    }
}

// MARK: - Recipe Engine (JSON-driven)

struct LayoutRecipe: Decodable, Identifiable {
    struct Cell: Decodable {
        let slot: Int      // which item index goes here
        let x: CGFloat     // 0..1
        let y: CGFloat     // 0..1
        let w: CGFloat     // 0..1
        let h: CGFloat     // 0..1
    }

    let id: String         // user-facing id / name
    let height: CGFloat    // rendered height in points
    let cells: [Cell]
}

struct RecipeRenderer: View {
    let recipe: LayoutRecipe
    let spacing: CGFloat
    let items: [SubviewsCollection.Element]

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                ForEach(0..<recipe.cells.count, id: \.self) { i in
                    let c = recipe.cells[i]
                    if c.slot < items.count {
                        let view = items[c.slot]

                        // Full rect in pixels from normalized recipe
                        let full = CGRect(
                            x: c.x * geo.size.width,
                            y: c.y * geo.size.height,
                            width: c.w * geo.size.width,
                            height: c.h * geo.size.height
                        )
                        // Inset by spacing/2 on all sides -> exact spacing between touching cells
                        let r = full.insetBy(dx: spacing / 2, dy: spacing / 2)

                        view
                            .frame(width: r.width, height: r.height)
                            .position(x: r.midX, y: r.midY)
                    }
                }
            }
        }
        .frame(height: recipe.height)
        .clipped()
    }
}

enum RecipeLoader {
    /// Loads any `*.layout.json` in the main bundle.
    static func loadAll() -> [LayoutRecipe] {
        guard let allJSON = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) else {
            return []
        }
        let recipeURLs = allJSON.filter { $0.lastPathComponent.hasSuffix(".layout.json") }
        var out: [LayoutRecipe] = []
        let decoder = JSONDecoder()
        for url in recipeURLs {
            if let data = try? Data(contentsOf: url),
               let recipe = try? decoder.decode(LayoutRecipe.self, from: data) {
                out.append(recipe)
            }
        }
        return out
    }
}

// MARK: - CompositionalLayout (single-preview renderer)

struct CompositionalLayout<Content: View>: View {
    var count: Int = 3
    var spacing: CGFloat = 6
    var model: LayoutModel = .strategy("auto")
    @ViewBuilder var content: Content

    var body: some View {
        Group(subviews: content) { collection in
            let items = Array(collection.prefix(max(0, count)))

            switch model {
            case .strategy(let id):
                if let s = LayoutRegistry.shared.strategy(id) {
                    s.render(items, spacing: spacing)
                } else {
                    Text("Unknown strategy: \(id)")
                        .font(.callout).foregroundStyle(.secondary)
                }

            case .recipe(let r):
                RecipeRenderer(recipe: r, spacing: spacing, items: items)
            }
        }
    }
}
