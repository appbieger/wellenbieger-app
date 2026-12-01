import Foundation
import os

/// Replays recorded responses in place of the network (ADR 0012).
///
/// A recording maps each URL path to its responses in the order they were recorded: JSON objects, or any other text as
/// a string: `{"/path": [{…}, {…}], "/path#action": ["<xml/>"]}`. All actions of a SOAP service share a path, so the
/// action follows it. After the last response, a path starts again with the first one.
final class Simulator: Sendable {
    private let responses: [String: [Data]]
    private let nextIndex = OSAllocatedUnfairLock(initialState: [String: Int]())

    init(recording: Data) throws {
        guard let paths = try JSONSerialization.jsonObject(with: recording) as? [String: [Any]] else {
            throw CocoaError(.propertyListReadCorrupt)
        }
        responses = try paths.mapValues {
            try $0.map { response in
                if let text = response as? String { return Data(text.utf8) }
                guard let object = response as? [String: Any] else { throw CocoaError(.propertyListReadCorrupt) }
                return try JSONSerialization.data(withJSONObject: object)
            }
        }
    }

    /// Answers with 404 if the recording has no response for the path.
    func respond(to request: URLRequest) throws -> (Data, HTTPURLResponse) {
        guard let url = request.url else { throw URLError(.badURL) }
        let action = request.value(forHTTPHeaderField: "SOAPAction")?.split(separator: "#").last
        let key = url.path() + (action.map { "#\($0)" } ?? "")
        let recorded = responses[key] ?? []
        var body: Data?
        if !recorded.isEmpty {
            body = nextIndex.withLock { next in
                defer { next[key, default: 0] += 1 }
                return recorded[next[key, default: 0] % recorded.count]
            }
        }
        guard let response = HTTPURLResponse(
            url: url, statusCode: body == nil ? 404 : 200, httpVersion: nil, headerFields: nil)
        else { throw URLError(.badServerResponse) }
        return (body ?? Data(), response)
    }
}
