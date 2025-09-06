//
//  CompositionalLayout.swift
//  CompositionalGridLayout
//

//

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
