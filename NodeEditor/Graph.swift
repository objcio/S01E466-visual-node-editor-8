import Foundation
import SwiftUI

struct Graph: Codable {
    var nodes: [Node]
    var edges: [Edge]

//    func node(with id: Node.ID) -> Node {
//        nodes.first { $0.id == id }!
//    }

    subscript(node node: Node.ID) -> Node {
        get {
            nodes.first { $0.id == node }!
        }
        set {
            let ix = nodes.firstIndex { $0.id == node }!
            nodes[ix] = newValue
        }
    }

    func resolve(_ edge: Edge) -> ResolvedEdge {
        let s = self[node: edge.source]
        let d = self[node: edge.destination]
        let sPoint = s.frame[.trailing]
        let dPoint = d.frame[.leading]
        return ResolvedEdge(from: sPoint, to: dPoint)
    }

    func node(after selection: Set<Node.ID>) -> Node.ID? {
        guard !selection.isEmpty else {
            return nodes.first?.id
        }
        let ixs = nodes.indices { selection.contains($0.id) }
        guard let maxIdx = ixs.ranges.map({ $0.max()! }).max(),
            maxIdx < nodes.endIndex-1
        else { return nodes.first?.id }
        return nodes[maxIdx + 1].id
    }
}

extension CGRect {
    subscript(_ point: UnitPoint) -> CGPoint {
        get {
            return .init(x: minX + point.x * width, y: minY + point.y * height)
        }
        set {
            var oldValue = self
            switch point.x {
            case 1:
                size.width += newValue.x - maxX
            case 0:
                let newWidth = maxX - newValue.x
                origin.x = newValue.x
                size.width = newWidth
            default:
                ()
            }
            if size.width < 50 {
                self = oldValue
            }
            oldValue = self
            switch point.y {
            case 1:
                size.height += newValue.y - maxY
            case 0:
                let newHeight = maxY - newValue.y
                origin.y = newValue.y
                size.height = newHeight
            default: ()
            }
            if size.height < 50 {
                self = oldValue
            }
        }
    }
}

struct ResolvedEdge {
    var from: CGPoint
    var to: CGPoint
}

struct Node: Identifiable, Codable {
    var id: UUID = UUID()
    var title: String
    var frame: CGRect
    // todo: anchor points
}

struct Edge: Identifiable, Codable {
    var id: UUID = UUID()
    var source: Node.ID
    var destination: Node.ID
    // todo: anchor points
}
