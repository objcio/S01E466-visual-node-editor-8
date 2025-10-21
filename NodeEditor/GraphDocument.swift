import SwiftUI
import UniformTypeIdentifiers

struct GraphDocument: FileDocument {
    var model = EditableGraph(graph: exampleGraph)

    init() { }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadUnknown)
        }
        let graph = try JSONDecoder().decode(Graph.self, from: data)
        model = EditableGraph(graph: graph)
    }

    static var readableContentTypes: [UTType] {
        return [.init("io.objc.graph")!]
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let data = try JSONEncoder().encode(model.graph)
        return .init(regularFileWithContents: data)
    }
}
