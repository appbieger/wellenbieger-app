import Foundation

/// One sign-in with one plugin (ADR 0009).
struct Connection: Identifiable, Equatable, Sendable {
    enum State: Equatable, Sendable {
        case connected
        case unreachable
        case unauthorized
    }

    let id: UUID
    let pluginID: String
    /// `nil` until the plugin reports a state for the first time.
    var state: State?
    /// What the plugin found after sign-in.
    var tree: [StreamNode] = []

    var streams: [Stream] { tree.flatMap(\.streams) }

    /// The stream to show without asking, or `nil` if the user has to choose.
    var automaticStream: Stream? { streams.count == 1 ? streams.first : nil }
}

/// A part of the tree a plugin returns: a site or device with more nodes, or a stream as a leaf.
enum StreamNode: Equatable, Sendable {
    case group(name: String, children: [StreamNode])
    case stream(Stream)

    /// All streams at or below this node, in tree order.
    var streams: [Stream] {
        switch self {
        case .group(_, let children): children.flatMap(\.streams)
        case .stream(let stream): [stream]
        }
    }
}

/// Something with upload and download, such as a WAN line or a switch port.
struct Stream: Identifiable, Equatable, Sendable {
    /// Whose point of view the received and transmitted values take.
    enum PointOfView: Equatable, Sendable {
        /// A line to the internet: what it receives is download.
        case internetLine
        /// A port that faces a local device: what it receives is the device's upload.
        case devicePort
    }

    /// Identifies the stream within its connection.
    let id: String
    let name: String
    let pointOfView: PointOfView
    /// What the router reports for the line.
    var bandwidth: Bandwidth?
}
