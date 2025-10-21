//

import SwiftUI

@main
struct NodeEditorApp: App {
    var body: some Scene {
        DocumentGroup(newDocument: GraphDocument()) { configuration in
            GraphView(state: configuration.$document.model)
        }
    }
}
