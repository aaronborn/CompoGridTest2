//
//  ContentView.swift
//  CompositionalGridLayout

//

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
