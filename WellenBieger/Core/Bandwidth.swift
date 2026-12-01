/// What a line can carry at most, in bits per second.
struct Bandwidth: Equatable, Sendable {
    let download: Double
    let upload: Double

    /// Returns `nil` for values that can't be the maximum of a graph.
    init?(download: Double, upload: Double) {
        guard download.isFinite, upload.isFinite, download > 0, upload > 0 else { return nil }
        self.download = download
        self.upload = upload
    }

    /// The maximum of the graph: what the user set, then what the router reports. Never auto-range (ADR 0011).
    static func scale(manual: Bandwidth?, router: Bandwidth?) -> Bandwidth? {
        manual ?? router
    }
}
