import SwiftUI

extension CGFloat {
    mutating func snap(to values: [CGFloat], tolerance: CGFloat = 10) {
        let diff = values.map { $0 - self }.sorted { abs($0) < abs($1) }.first
        if let d = diff, abs(d) < tolerance {
            self += d
        }
    }
}

struct ResizeModifier: ViewModifier {
    var node: Node.ID
    @Binding var model: EditableGraph

    var enabled: Bool {
        model.selection[contains: node]
    }

    var positions: [UnitPoint] = [
        .topLeading, .top, .topTrailing,
        .leading, .trailing,
        .bottomLeading, .bottom, .bottomTrailing
    ]

    func body(content: Content) -> some View {
        let frameBinding = $model.translated[node: node].frame
        let frame = frameBinding.wrappedValue
        content
            .overlay {
                if enabled {
                    ForEach(positions, id: \.self) { point in
                        ResizeHandle()
                            .position(frame[point])
                            .gesture(DragGesture(minimumDistance: 0).onChanged({ value in
                                model.handleResize(node: node, point: point, value: value)
                            }).onEnded { _ in
                                model.resizeEnded()
                            })

                    }
                }
            }
            .overlay(alignment: .top) {
                if abs(frame.width - (model.currentResizeWidth ?? 0)) < 10 {
                    WidthIndicator()
                        .stroke(.yellow, lineWidth: 1)
                        .frame(height: 10)
                        .offset(y: -10)
                        .position(frame[.top])
                }
            }
    }
}

struct WidthIndicator: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: rect[.topLeading])
            p.addLine(to: rect[.bottomLeading])
            p.move(to: rect[.leading])
            p.addLine(to: rect[.trailing])
            p.move(to: rect[.topTrailing])
            p.addLine(to: rect[.bottomTrailing])
        }
    }
}

struct ResizeHandle: View {
    var body: some View {
        Rectangle()
            .fill(.white)
            .stroke(Color.black)
            .frame(width: 6, height: 6)
    }
}

struct NodeView: View {
    @Binding var node: Node
    var isSelected: Bool

    var body: some View {
        Rectangle()
            .fill(.background)
            .stroke(isSelected ? Color.accentColor : .primary, lineWidth: 2)
            .frame(width: node.frame.width, height: node.frame.height)
            .overlay {
                TextField("Title", text: $node.title)
            }
    }
}

struct Edgeview: View {
    var edge: ResolvedEdge
    let minOffset: CGFloat = 50
    var body: some View {
        Path { p in
            p.move(to: edge.from)
            var cp1 = edge.from
            let diffX = max(minOffset, abs(edge.to.x - edge.from.x))
            cp1.x += diffX * 0.5
            var cp2 = edge.to
            cp2.x -= diffX * 0.5
            p.addCurve(to: edge.to, control1: cp1, control2: cp2)
        }
        .stroke(Color.accentColor, lineWidth: 2)
    }
}

extension Set {
    subscript(contains el: Element) -> Bool {
        get { contains(el) }
        set {
            if newValue { insert(el) } else { remove(el) }
        }
    }
}

extension Graph {
    func translated(translation: CGSize, selection: Set<Node.ID>) -> Self {
        var copy = self
        for node in selection {
            let ix = nodes.firstIndex { $0.id == node }!
            copy.nodes[ix].frame.origin += translation
        }
        return copy
    }
}

struct EditableGraph {
    var graph: Graph
    var selection: Set<Node.ID> = []
    var modifiers: EventModifiers = []
    var dragTranslation: CGSize = .zero
    var resizeStart: CGPoint? = nil

    var isDragging: Bool { dragTranslation != .zero }

    var currentResizeWidth: CGFloat? {
        resizeStart == nil ? nil : translated[node: selection.first!].frame.width
    }

    func snappableWidths() -> [CGFloat] {
        graph.nodes
            .filter { !selection.contains($0.id) }
            .map(\.frame.width)
    }

    mutating func tabPressed() -> KeyPress.Result {
        guard let nodeID = graph.node(after: selection) else { return .ignored}
        selection = [nodeID]
        return .handled
    }

    mutating func tapped(node: Node.ID) {
        if !modifiers.contains(.shift) {
            selection.removeAll()
        }
        selection[contains: node].toggle()
    }

    mutating func dragChanged(node: Node.ID, translation: CGSize) {
        if !selection.contains(node) {
            selection = [node]
        }
        dragTranslation = translation
    }

    var translated: Graph {
        get {
            graph.translated(translation: dragTranslation, selection: selection)
        }
        set {
            graph = newValue.translated(translation: -dragTranslation, selection: selection)
        }
    }

    mutating func dragEnded() {
        graph = translated
        dragTranslation = .zero
    }

    mutating func handleResize(node: Node.ID, point: UnitPoint, value: DragGesture.Value) {
        guard let startPoint = resizeStart else {
            resizeStart = value.location
            selection = [node]
            return
        }
        translated[node: node].frame[point] = startPoint + value.translation
        translated[node: node].frame.size.width.snap(to: snappableWidths())
    }

    mutating func resizeEnded() {
        resizeStart = nil
    }
}

struct GraphView: View {
    @Binding var state: EditableGraph


    var body: some View {
        let translated = $state.translated
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(.rect)
                .onTapGesture {
                    state.selection = []
                }
            ForEach(translated.wrappedValue.edges) { edge in
                let resolved = translated.wrappedValue.resolve(edge)
                Edgeview(edge: resolved)
            }
            ForEach(translated.nodes) { $node in
                NodeView(node: $node, isSelected: state.selection[contains: node.id])
                    .offset(x: node.frame.minX, y: node.frame.minY)
                    .gesture(DragGesture().onChanged({ value in
                        state.dragChanged(node: node.id, translation: value.translation)
                    }).onEnded({ _ in
                        state.dragEnded()
                    }))
                    .modifier(ResizeModifier(node: node.id, model: $state))
                    .onTapGesture {
                        state.tapped(node: node.id)
                    }
            }
        }
        .onModifierKeysChanged { old, new in
            state.modifiers = new
        }
        .onKeyPress { press in
            if press.key == .tab {
                return state.tabPressed()
            }
            return .ignored
        }
    }
}

var exampleGraph: Graph {
    var result = Graph(nodes: [
        .init(title: "My First Node", frame: .init(origin: .zero, size: .init(width: 100, height: 40))),
        .init(title: "Another Node", frame: .init(origin: .init(x: 100, y: 80), size: .init(width: 120, height: 80))),
        .init(title: "Third Node", frame: .init(origin: .init(x: 100, y: 160), size: .init(width: 120, height: 80))),
    ], edges: [])
    result.edges.append(contentsOf: [
        .init(
            source: result.nodes[0].id,
            destination: result.nodes[1].id
        ),
        .init(
            source: result.nodes[0].id,
            destination: result.nodes[2].id
        ),
    ])
    return result
}

struct ContentView: View {
    @State var graph = EditableGraph(graph: exampleGraph)
    var body: some View {
        GraphView(state: $graph)
            .padding()
    }
}

#Preview {
    ContentView()
}
