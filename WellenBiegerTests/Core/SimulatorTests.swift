import Foundation
import Testing
@testable import WellenBieger

struct SimulatorTests {
    private let simulator = try! Simulator(recording: Data(#"{"/a/b": [{"n": 1}, {"n": 2}], "/empty": []}"#.utf8))

    @Test func replaysInOrderAndStartsAgain() throws {
        let bodies = try (0..<3).map { _ in
            let (data, response) = try respond("/a/b")
            #expect(response.statusCode == 200)
            return String(decoding: data, as: UTF8.self)
        }
        #expect(bodies == [#"{"n":1}"#, #"{"n":2}"#, #"{"n":1}"#])
    }

    @Test(arguments: ["/unknown", "/empty"])
    func missingResponseGives404(path: String) throws {
        #expect(try respond(path).1.statusCode == 404)
    }

    @Test func rejectsInvalidRecording() {
        #expect(throws: (any Error).self) { try Simulator(recording: Data("[]".utf8)) }
    }

    private func respond(_ path: String) throws -> (Data, HTTPURLResponse) {
        try simulator.respond(to: URLRequest(url: #require(URL(string: "https://console.test\(path)"))))
    }
}
