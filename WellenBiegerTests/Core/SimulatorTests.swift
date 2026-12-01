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

    @Test func replaysTextByAction() throws {
        let simulator = try Simulator(recording: Data(##"{"/a": ["plain"], "/a#Get": ["<x/>"]}"##.utf8))
        var request = URLRequest(url: try #require(URL(string: "https://console.test/a")))
        #expect(try simulator.respond(to: request).0 == Data("plain".utf8))
        request.setValue("urn:x:1#Get", forHTTPHeaderField: "SOAPAction")
        #expect(try simulator.respond(to: request).0 == Data("<x/>".utf8))
        request.setValue("urn:x:1#Set", forHTTPHeaderField: "SOAPAction")
        #expect(try simulator.respond(to: request).1.statusCode == 404)
    }

    @Test(arguments: ["[]", #"{"/a": [1]}"#])
    func rejectsInvalidRecording(json: String) {
        #expect(throws: (any Error).self) { try Simulator(recording: Data(json.utf8)) }
    }

    private func respond(_ path: String) throws -> (Data, HTTPURLResponse) {
        try simulator.respond(to: URLRequest(url: #require(URL(string: "https://console.test\(path)"))))
    }
}
