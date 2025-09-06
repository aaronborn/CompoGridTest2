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
                                $0
                                    .frame(width: width * 0.33)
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


/*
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
                        view
                            .frame(
                                width: geo.size.width * c.w - spacing,
                                height: geo.size.height * c.h - spacing
                            )
                            .position(
                                x: geo.size.width * (c.x + c.w/2),
                                y: geo.size.height * (c.y + c.h/2)
                            )
                    }
                }
            }
        }
        .frame(height: recipe.height)
        .clipped()
    }
}*/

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

/*
import SwiftUI

struct CompositionalLayout<Content: View>: View {
    var count: Int = 3
    var spacing: CGFloat = 6
    var layout: LayoutChoice = .auto

    @ViewBuilder var content: Content
    @Namespace private var animation

    var body: some View {
        Group(subviews: content) { collection in
            // Use only the first `count` items and render ONE layout preview
            let items = Array(collection.prefix(count))

            // Choose layout: if Auto, rotate by count (or default to 0)
            let layoutIndex: Int = {
                if layout == .auto {
                    // simple deterministic pick so Auto changes when count changes
                    return (max(1, count) - 1) % 4
                } else {
                    return max(0, layout.rawValue) // map L1..L4 to 0..3
                }
            }()

            Group {
                switch layoutIndex {
                case 0: Layout1(items)
                case 1: Layout2(items)
                case 2: Layout3(items)
                default: Layout4(items)
                }
            }
            .id("single-\(layoutIndex)-\(items.count)")
        }
    }

    // MARK: - Layouts

    @ViewBuilder
    private func Layout1(_ collection: [SubviewsCollection.Element]) -> some View {
        GeometryReader {
            let width = $0.size.width - spacing

            HStack(spacing: spacing) {
                if let first = collection.first {
                    first.matchedGeometryEffect(id: first.id, in: animation)
                }

                if collection.count > 1 {
                    VStack(spacing: spacing) {
                        ForEach(collection.dropFirst()) {
                            $0
                                .matchedGeometryEffect(id: $0.id, in: animation)
                                .frame(width: width * 0.33)
                        }
                    }
                }
            }
        }
        .frame(height: 200)
    }

    @ViewBuilder
    private func Layout2(_ collection: [SubviewsCollection.Element]) -> some View {
        HStack(spacing: spacing) {
            ForEach(collection) {
                $0.matchedGeometryEffect(id: $0.id, in: animation)
            }
        }
        .frame(height: collection.count == 1 ? 200 : 100)
    }

    @ViewBuilder
    private func Layout3(_ collection: [SubviewsCollection.Element]) -> some View {
        GeometryReader {
            let width = $0.size.width - spacing

            HStack(spacing: spacing) {
                if collection.count == 4 {
                    HStack(spacing: spacing) {
                        VStack(spacing: spacing) {
                            ForEach(collection.prefix(2)) {
                                $0.matchedGeometryEffect(id: $0.id, in: animation)
                            }
                        }
                        VStack(spacing: spacing) {
                            ForEach(collection.dropFirst().dropFirst()) {
                                $0.matchedGeometryEffect(id: $0.id, in: animation)
                            }
                        }
                    }
                } else {
                    if let first = collection.first {
                        first
                            .matchedGeometryEffect(id: first.id, in: animation)
                            .frame(width: collection.count == 1 ? nil : width * 0.33)
                    }
                    if collection.count > 1 {
                        VStack(spacing: spacing) {
                            ForEach(collection.dropFirst()) {
                                $0.matchedGeometryEffect(id: $0.id, in: animation)
                            }
                        }
                    }
                }
            }
        }
        .frame(height: collection.count == 4 ? 300 : 200)
    }

    @ViewBuilder
    private func Layout4(_ collection: [SubviewsCollection.Element]) -> some View {
        HStack(spacing: spacing) {
            ForEach(collection) {
                $0.matchedGeometryEffect(id: $0.id, in: animation)
            }
        }
        .frame(height: 230)
    }
}
*/
/*
import SwiftUI

struct CompositionalLayout<Content: View>: View {
    var count: Int = 3
    var spacing: CGFloat = 6
    var layout: LayoutChoice = .auto

    @ViewBuilder var content: Content
    @Namespace private var animation

    var body: some View {
        Group(subviews: content) { collection in
            let chunked = collection.chunked(count)

            // Key each row with index+layout so SwiftUI rebuilds structure when layout changes
            ForEach(chunked.indices, id: \.self) { i in
                let chunk = chunked[i]

                let layoutIndex: Int = {
                    if layout == .auto {
                        return chunk.layoutID
                    } else {
                        return max(0, layout.rawValue) // map L1..L4 to 0..3
                    }
                }()

                Group {
                    switch layoutIndex {
                    case 0: Layout1(chunk.collection)
                    case 1: Layout2(chunk.collection)
                    case 2: Layout3(chunk.collection)
                    default: Layout4(chunk.collection)
                    }
                }
                .id("\(i)-\(layoutIndex)")    // row identity varies with chosen layout
            }
        }
    }

    // MARK: - Layouts

    @ViewBuilder
    private func Layout1(_ collection: [SubviewsCollection.Element]) -> some View {
        GeometryReader {
            let width = $0.size.width - spacing

            HStack(spacing: spacing) {
                if let first = collection.first {
                    first.matchedGeometryEffect(id: first.id, in: animation)
                }

                if collection.count != 1 {
                    VStack(spacing: spacing) {
                        ForEach(collection.dropFirst()) {
                            $0
                                .matchedGeometryEffect(id: $0.id, in: animation)
                                .frame(width: width * 0.33)
                        }
                    }
                }
            }
        }
        .frame(height: 200)
    }

    @ViewBuilder
    private func Layout2(_ collection: [SubviewsCollection.Element]) -> some View {
        HStack(spacing: spacing) {
            ForEach(collection) {
                $0.matchedGeometryEffect(id: $0.id, in: animation)
            }
        }
        .frame(height: collection.count == 1 ? 200 : 100)
    }

    @ViewBuilder
    private func Layout3(_ collection: [SubviewsCollection.Element]) -> some View {
        GeometryReader {
            let width = $0.size.width - spacing

            HStack(spacing: spacing) {
                if collection.count == 4 {
                    HStack(spacing: spacing) {
                        VStack(spacing: spacing) {
                            ForEach(collection.prefix(2)) {
                                $0.matchedGeometryEffect(id: $0.id, in: animation)
                            }
                        }
                        VStack(spacing: spacing) {
                            ForEach(collection.dropFirst().dropFirst()) {
                                $0.matchedGeometryEffect(id: $0.id, in: animation)
                            }
                        }
                    }
                } else {
                    if let first = collection.first {
                        first
                            .matchedGeometryEffect(id: first.id, in: animation)
                            .frame(width: collection.count == 1 ? nil : width * 0.33)
                    }
                    if collection.count != 1 {
                        VStack(spacing: spacing) {
                            ForEach(collection.dropFirst()) {
                                $0.matchedGeometryEffect(id: $0.id, in: animation)
                            }
                        }
                    }
                }
            }
        }
        .frame(height: collection.count == 4 ? 300 : 200)
    }

    @ViewBuilder
    private func Layout4(_ collection: [SubviewsCollection.Element]) -> some View {
        HStack(spacing: spacing) {
            ForEach(collection) {
                $0.matchedGeometryEffect(id: $0.id, in: animation)
            }
        }
        .frame(height: 230)
    }
}

// MARK: - Helpers

fileprivate extension SubviewsCollection {
    func chunked(_ size: Int) -> [ChunkedCollection] {
        guard size > 0 else { return [] }
        return stride(from: 0, to: count, by: size).map { start in
            let end = Swift.min(start + size, count)
            let collection = Array(self[start..<end])
            let layoutID = (start / size) % 4
            return .init(layoutID: layoutID, collection: collection)
        }
    }

    struct ChunkedCollection: Identifiable {
        var id: UUID = .init()
        var layoutID: Int
        var collection: [SubviewsCollection.Element]
    }
}
*/

/*
import SwiftUI

struct CompositionalLayout<Content: View>: View {
    var count: Int = 3
    var spacing: CGFloat = 6
    var layout: LayoutChoice = .auto
    @ViewBuilder var content: Content
    @Namespace private var animation

    var body: some View {
        Group(subviews: content) { collection in
            let chunked = collection.chunked(count)

            ForEach(chunked) { chunk in
                // Decide which layout to use: forced selection or the original rotating one
                let layoutIndex: Int = {
                    if layout == .auto {
                        return chunk.layoutID
                    } else {
                        return max(0, layout.rawValue) // map L1..L4 to 0..3
                    }
                }()

                switch layoutIndex {
                case 0: Layout1(chunk.collection)
                case 1: Layout2(chunk.collection)
                case 2: Layout3(chunk.collection)
                default: Layout4(chunk.collection)
                }
            }
        }
    }

    @ViewBuilder
    func Layout1(_ collection: [SubviewsCollection.Element]) -> some View {
        GeometryReader {
            let width = $0.size.width - spacing

            HStack(spacing: spacing) {
                if let first = collection.first {
                    first
                        .matchedGeometryEffect(id: first.id, in: animation)
                }

                if collection.count != 1 {
                    VStack(spacing: spacing) {
                        ForEach(collection.dropFirst()) {
                            $0
                                .matchedGeometryEffect(id: $0.id, in: animation)
                                .frame(width: width * 0.33)
                        }
                    }
                }
            }
        }
        .frame(height: 200)
    }

    @ViewBuilder
    func Layout2(_ collection: [SubviewsCollection.Element]) -> some View {
        HStack(spacing: spacing) {
            ForEach(collection) {
                $0
                    .matchedGeometryEffect(id: $0.id, in: animation)
            }
        }
        .frame(height: collection.count == 1 ? 200 : 100)
    }

    @ViewBuilder
    func Layout3(_ collection: [SubviewsCollection.Element]) -> some View {
        GeometryReader {
            let width = $0.size.width - spacing

            HStack(spacing: spacing) {
                if collection.count == 4 {
                    Group {
                        HStack(spacing: spacing) {
                            VStack(spacing: spacing) {
                                ForEach(collection.prefix(2)) {
                                    $0
                                        .matchedGeometryEffect(id: $0.id, in: animation)
                                }
                            }

                            VStack(spacing: spacing) {
                                ForEach(collection.dropFirst().dropFirst()) {
                                    $0
                                        .matchedGeometryEffect(id: $0.id, in: animation)
                                }
                            }
                        }
                    }
                } else {
                    Group {
                        if let first = collection.first {
                            first
                                .matchedGeometryEffect(id: first.id, in: animation)
                                .frame(width: collection.count == 1 ? nil : width * 0.33)
                        }

                        if collection.count != 1 {
                            VStack(spacing: spacing) {
                                ForEach(collection.dropFirst()) {
                                    $0
                                        .matchedGeometryEffect(id: $0.id, in: animation)
                                }
                            }
                        }
                    }
                }
            }
        }
        .frame(height: collection.count == 4 ? 300 : 200)
    }

    @ViewBuilder
    func Layout4(_ collection: [SubviewsCollection.Element]) -> some View {
        HStack(spacing: spacing) {
            ForEach(collection) {
                $0
                    .matchedGeometryEffect(id: $0.id, in: animation)
            }
        }
        .frame(height: 230)
    }
}

fileprivate extension SubviewsCollection {
    func chunked(_ size: Int) -> [ChunkedCollection] {
        stride(from: 0, to: count, by: size).map {
            let collection = Array(self[$0..<Swift.min($0 + size, count)])
            let layoutID = ($0/size) % 4
            return .init(layoutID: layoutID, collection: collection)
        }
    }

    struct ChunkedCollection: Identifiable {
        var id: UUID = .init()
        var layoutID: Int
        var collection: [SubviewsCollection.Element]
    }
}
*/
/*
import SwiftUI

struct CompositionalLayout<Content: View>: View {
    var count: Int = 3
    var spacing: CGFloat = 6
    @ViewBuilder var content: Content
    @Namespace private var animation
    var body: some View {
        Group(subviews: content) { collection in
            let chunked = collection.chunked(count)
            
            ForEach(chunked) { chunk in
                switch chunk.layoutID {
                case 0: Layout1(chunk.collection)
                case 1: Layout2(chunk.collection)
                case 2: Layout3(chunk.collection)
                default: Layout4(chunk.collection)
                }
            }
        }
    }
    
    @ViewBuilder
    func Layout1(_ collection: [SubviewsCollection.Element]) -> some View {
        GeometryReader {
            let width = $0.size.width - spacing
            
            HStack(spacing: spacing) {
                if let first = collection.first {
                    first
                        .matchedGeometryEffect(id: first.id, in: animation)
                }
                
                if collection.count != 1 {
                    VStack(spacing: spacing) {
                        ForEach(collection.dropFirst()) {
                            $0
                                .matchedGeometryEffect(id: $0.id, in: animation)
                                .frame(width: width * 0.33)
                        }
                    }
                }
            }
        }
        .frame(height: 200)
    }
    
    @ViewBuilder
    func Layout2(_ collection: [SubviewsCollection.Element]) -> some View {
        HStack(spacing: spacing) {
            ForEach(collection) {
                $0
                    .matchedGeometryEffect(id: $0.id, in: animation)
            }
        }
        .frame(height: collection.count == 1 ? 200 : 100)
    }
    
    @ViewBuilder
    func Layout3(_ collection: [SubviewsCollection.Element]) -> some View {
        GeometryReader {
            let width = $0.size.width - spacing
            
            HStack(spacing: spacing) {
                if collection.count == 4 {
                    Group {
                        HStack(spacing: spacing) {
                            VStack(spacing: spacing) {
                                ForEach(collection.prefix(2)) {
                                    $0
                                        .matchedGeometryEffect(id: $0.id, in: animation)
                                }
                            }
                            
                            VStack(spacing: spacing) {
                                ForEach(collection.dropFirst().dropFirst()) {
                                    $0
                                        .matchedGeometryEffect(id: $0.id, in: animation)
                                }
                            }
                        }
                    }
                } else {
                    Group {
                        if let first = collection.first {
                            first
                                .matchedGeometryEffect(id: first.id, in: animation)
                                .frame(width: collection.count == 1 ? nil : width * 0.33)
                        }
                        
                        if collection.count != 1 {
                            VStack(spacing: spacing) {
                                ForEach(collection.dropFirst()) {
                                    $0
                                        .matchedGeometryEffect(id: $0.id, in: animation)
                                }
                            }
                        }
                    }
                }
            }
        }
        .frame(height: collection.count == 4 ? 300 : 200)
    }
    
    @ViewBuilder
    func Layout4(_ collection: [SubviewsCollection.Element]) -> some View {
        HStack(spacing: spacing) {
            ForEach(collection) {
                $0
                    .matchedGeometryEffect(id: $0.id, in: animation)
            }
        }
        .frame(height: 230)
    }
}

fileprivate extension SubviewsCollection {
    func chunked(_ size: Int) -> [ChunkedCollection] {
        stride(from: 0, to: count, by: size).map {
            let collection = Array(self[$0..<Swift.min($0 + size, count)])
            let layoutID = ($0/size) % 4
            return .init(layoutID: layoutID, collection: collection)
        }
    }
    
    struct ChunkedCollection: Identifiable {
        var id: UUID = .init()
        var layoutID: Int
        var collection: [SubviewsCollection.Element]
    }
}

#Preview {
    ContentView()
}
*/
