import Testing
@testable import WellenBieger

struct BandwidthTests {
    private let manual = Bandwidth(download: 100, upload: 40)
    private let router = Bandwidth(download: 250, upload: 50)

    @Test func manualComesBeforeRouterAndThereIsNoAutoRange() {
        #expect(Bandwidth.scale(manual: manual, router: router) == manual)
        #expect(Bandwidth.scale(manual: nil, router: router) == router)
        #expect(Bandwidth.scale(manual: nil, router: nil) == nil)
    }

    @Test(arguments: [0, -1, .nan, .infinity])
    func invalidValuesAreRejected(value: Double) {
        #expect(Bandwidth(download: value, upload: 1) == nil)
        #expect(Bandwidth(download: 1, upload: value) == nil)
    }
}
