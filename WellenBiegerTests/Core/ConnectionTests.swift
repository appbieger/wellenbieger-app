import Foundation
import Testing
@testable import WellenBieger

struct ConnectionTests {
    @Test func singleNestedStreamIsSelectedAutomatically() {
        let connection = connection(tree: [
            .group(name: "Site", children: [
                .group(name: "Gateway", children: [.stream(stream("wan"))]),
                .group(name: "Empty switch", children: []),
            ]),
        ])
        #expect(connection.automaticStream == stream("wan"))
    }

    @Test func severalStreamsKeepTreeOrderAndNeedAChoice() {
        let connection = connection(tree: [
            .group(name: "Gateway", children: [.stream(stream("wan")), .stream(stream("wan2"))]),
            .stream(stream("port")),
        ])
        #expect(connection.streams.map(\.id) == ["wan", "wan2", "port"])
        #expect(connection.automaticStream == nil)
    }

    @Test func newConnectionHasNoStateAndNoStream() {
        let connection = connection(tree: [])
        #expect(connection.state == nil)
        #expect(connection.automaticStream == nil)
    }

    private func connection(tree: [StreamNode]) -> Connection {
        Connection(id: UUID(), pluginID: "test", tree: tree)
    }

    // Foundation has a `Stream`, too.
    private func stream(_ id: String) -> WellenBieger.Stream {
        WellenBieger.Stream(id: id, name: id, pointOfView: .internetLine)
    }
}
