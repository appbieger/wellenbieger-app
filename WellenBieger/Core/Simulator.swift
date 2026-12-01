import Foundation
import os

/// Replays recorded responses in place of the network (ADR 0012).
///
/// A recording maps each URL path to its JSON responses in the order they were recorded:
/// `{"/path": [{…}, {…}]}`. After the last response, a path starts again with the first one.
final class Simulator: Sendable {
    private let responses: [String: [Data]]
    private let nextIndex = OSAllocatedUnfairLock(initialState: [String: Int]())

    init(recording: Data) throws {
        guard let paths = try JSONSerialization.jsonObject(with: recording) as? [String: [[String: Any]]] else {
            throw CocoaError(.propertyListReadCorrupt)
        }
        responses = try paths.mapValues { try $0.map { try JSONSerialization.data(withJSONObject: $0) } }
    }

    /// Answers with 404 if the recording has no response for the path.
    func respond(to request: URLRequest) throws -> (Data, HTTPURLResponse) {
        guard let url = request.url else { throw URLError(.badURL) }
        let recorded = responses[url.path()] ?? []
        var body: Data?
        if !recorded.isEmpty {
            body = nextIndex.withLock { next in
                defer { next[url.path(), default: 0] += 1 }
                return recorded[next[url.path(), default: 0] % recorded.count]
            }
        }
        guard let response = HTTPURLResponse(
            url: url, statusCode: body == nil ? 404 : 200, httpVersion: nil, headerFields: nil)
        else { throw URLError(.badServerResponse) }
        return (body ?? Data(), response)
    }
}
