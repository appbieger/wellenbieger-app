import Foundation
import Security
import Testing
@testable import WellenBieger

/// The certificates are made up. The first two have the same key but another serial number, date, and address, like those
/// of a FRITZ!Box before and after a new internet connection.
struct ServerCertificateTests {
    @Test func fingerprintIsTheOneOtherToolsShow() throws {
        let bytes = try certificate(Self.first).fingerprint.split(separator: ":").joined()
        #expect(bytes == """
            BFACE63514B75CF11CE445330688F4C1\
            07450C25A23A559F1FCF8690B92E3F28
            """)
    }

    @Test func renewedCertificateOfTheSameKeyStaysTrusted() throws {
        let first = try certificate(Self.first)
        let renewed = try certificate(Self.renewed)
        #expect(first.fingerprint != renewed.fingerprint)
        #expect(first.publicKey != nil)
        let credentials = Credentials(
            values: [:], confirmedFingerprint: first.fingerprint, confirmedPublicKey: first.publicKey)
        #expect(credentials.trusts(first))
        #expect(credentials.trusts(renewed))
    }

    @Test func anotherKeyIsNotTrusted() throws {
        let first = try certificate(Self.first)
        let credentials = Credentials(
            values: [:], confirmedFingerprint: first.fingerprint, confirmedPublicKey: first.publicKey)
        #expect(try !credentials.trusts(certificate(Self.other)))
    }

    @Test func withoutAConfirmedKeyOnlyTheSameCertificateIsTrusted() throws {
        let first = try certificate(Self.first)
        let credentials = Credentials(values: [:], confirmedFingerprint: first.fingerprint)
        #expect(credentials.trusts(first))
        #expect(try !credentials.trusts(certificate(Self.renewed)))
        #expect(!Credentials(values: [:]).trusts(first))
    }

    /// Confirmations from before ADR 0020 are in the Keychain without a key.
    @Test func readsCredentialsWithoutAKey() throws {
        let data = Data(#"{"values": {"address": "router.test"}, "confirmedFingerprint": "AA"}"#.utf8)
        let credentials = try JSONDecoder().decode(Credentials.self, from: data)
        #expect(credentials.confirmedFingerprint == "AA")
        #expect(credentials.confirmedPublicKey == nil)
    }

    private func certificate(_ base64: String) throws -> ServerCertificate {
        let data = try #require(Data(base64Encoded: base64))
        return ServerCertificate(try #require(SecCertificateCreateWithData(nil, data as CFData)))
    }

    private static let first = """
        MIIDGDCCAgCgAwIBAgIBATANBgkqhkiG9w0BAQsFADAWMRQwEgYDVQQDDAtyb3V0ZXIudGVzdDAeFw0yNjEyMjQxMzA5MjBaFw0zNzEyMDYx\
        MzA5MjBaMBYxFDASBgNVBAMMC3JvdXRlci50ZXN0MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAr9xYZC4/Eepr8aF0BqkRdGKo\
        FQjjY2MdeA4EUfa/wImQpb9DGp0qIo4ilYWBcE6NyYjpw66RpudJSGRxkbgNfteuB/WFjRQj62/WNqzA2k2Lv3f7xyTUNb1Tln7ZqNG6RV/Y\
        AXuC5xiCLzgEJgRYBm8xmnrpq5H7cakuFVu1MM6qWt/j+KLN7D8CPkB72VLhHIDmF8jLUjflEw/OXJAL0tktFF6nQXwNN04iVdIN+3ERSrex\
        aWmkXlfq4WO0BLeuhpfXiHgO3wb2OYyXefKKl9JuV+olnBEN4LtwWysxxEeltpYp+qSQjjcPzjgOvOxmRkpNd4FazwCcyEU7j3U4qwIDAQAB\
        o3EwbzAdBgNVHQ4EFgQUxX9wrawM6UHmivE4DV+jnkw5mCQwHwYDVR0jBBgwFoAUxX9wrawM6UHmivE4DV+jnkw5mCQwDwYDVR0TAQH/BAUw\
        AwEB/zAcBgNVHREEFTATggtyb3V0ZXIudGVzdIcEwAACATANBgkqhkiG9w0BAQsFAAOCAQEALnIcCbVoFvSloEkeA2ixhjrU+jGKKgWozZuk\
        +MjxDfcGj4zQuSf9vSpL0YaeliDRauYHjwepJy3o8VKiXwqg+Sl4sKJo+PW64oiKJUx1dIlxHmW94QUceu8o7ePv3hN+win8EBrql1/trFT7\
        Kw/1vUFS8nDhOQEafIXUYNuHIBEH2KNpaPG97mDTvTOd5eVOXKUOxR2aZ16SI4MvddWBXBUXSwSZe7xEhvlW/B8OAjRoJMP8Ejbq2mKE3Ear\
        5/BAmnXFwcnngfGsxCa6zcXlSxUdDq8BjXHTQGFg+sQ0W+pXLTwOW6FIKNzoWYDUsyX6LTOOXtveF4734tnBWePc+A==
        """
    private static let renewed = """
        MIIDGDCCAgCgAwIBAgIBAjANBgkqhkiG9w0BAQsFADAWMRQwEgYDVQQDDAtyb3V0ZXIudGVzdDAeFw0yNjEyMjQxMzA5MjBaFw0zNzEyMDYx\
        MzA5MjBaMBYxFDASBgNVBAMMC3JvdXRlci50ZXN0MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAr9xYZC4/Eepr8aF0BqkRdGKo\
        FQjjY2MdeA4EUfa/wImQpb9DGp0qIo4ilYWBcE6NyYjpw66RpudJSGRxkbgNfteuB/WFjRQj62/WNqzA2k2Lv3f7xyTUNb1Tln7ZqNG6RV/Y\
        AXuC5xiCLzgEJgRYBm8xmnrpq5H7cakuFVu1MM6qWt/j+KLN7D8CPkB72VLhHIDmF8jLUjflEw/OXJAL0tktFF6nQXwNN04iVdIN+3ERSrex\
        aWmkXlfq4WO0BLeuhpfXiHgO3wb2OYyXefKKl9JuV+olnBEN4LtwWysxxEeltpYp+qSQjjcPzjgOvOxmRkpNd4FazwCcyEU7j3U4qwIDAQAB\
        o3EwbzAdBgNVHQ4EFgQUxX9wrawM6UHmivE4DV+jnkw5mCQwHwYDVR0jBBgwFoAUxX9wrawM6UHmivE4DV+jnkw5mCQwDwYDVR0TAQH/BAUw\
        AwEB/zAcBgNVHREEFTATggtyb3V0ZXIudGVzdIcEwAACAjANBgkqhkiG9w0BAQsFAAOCAQEAUdkrNcZ/D3cdwPTzognYrEGk6cMP3pHgDiP2\
        JvvurdTzjOswQvrXsJFULrFsDiRV84yr+t3PZ7ooihipeIWdvLUm0TBmRsACZEpllcou//ZLWHyo08zLZhgYWNeJNfcYe8byYxTba55Zs/Ev\
        QdL9PEDQxaIZ2LezD9vhlQ7yJPb+Gx0sBL4X/cXYXL1zv/ODcdhgBAUaVHJZN+LjUpRsOfDq7/wBQMF2Lf6rwTBJ7CGVGs7ZEhyDCCyelmWM\
        pVnvin8LS9tgt+E0VXgLxXcHjxLanOOkIgRrVRfuaAt+hoiK87vNGGkcvpMGEkZN+9q4f+uTbv0ffMZpUVQJWGN3kQ==
        """
    private static let other = """
        MIIDGDCCAgCgAwIBAgIBAzANBgkqhkiG9w0BAQsFADAWMRQwEgYDVQQDDAtyb3V0ZXIudGVzdDAeFw0yNjEyMjQxMzA5MjBaFw0zNzEyMDYx\
        MzA5MjBaMBYxFDASBgNVBAMMC3JvdXRlci50ZXN0MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA2amJ/ZkkgRh873wFlXGMcVye\
        fLTenSl4GYqO1E1ixLJ8H8RnqVg4breqdz6t6SWZnWYYe7WYluLWBBDtZA/bHsONuec+nLI1G93D/lNChsKSOh97Gw02g+gFxos0Pza7kp9K\
        f53kZYNJnGP+BuJeHZNqSJ6PR0b6RcbRUJeJdDl/9XHxf7c3S+GFF5LKXWmvcSN9PVTQO1GjWVDOQazIDxnQ/J73PbPvwZSRjd0Y7cLa/RtQ\
        HXQkwp6mavmJ7h8oA3/Xt7DMlP75BrIK7Qj/awBIT2w10ulJwoN1PLHCPUYByKyY9nhxgJDX6q99BKXMTJycYKCyADORxbx8tJub1QIDAQAB\
        o3EwbzAdBgNVHQ4EFgQUnO6JISFe0HZgyRZq1QVhbfzo42QwHwYDVR0jBBgwFoAUnO6JISFe0HZgyRZq1QVhbfzo42QwDwYDVR0TAQH/BAUw\
        AwEB/zAcBgNVHREEFTATggtyb3V0ZXIudGVzdIcEwAACAjANBgkqhkiG9w0BAQsFAAOCAQEA0X+dDMVHxdp5ntXN6eNmGmRidkeQ62RAqcph\
        gLV3mBq8M6SXY6Vv+tKieWZKBr/G4xL02+TVxFOIyjdMK39sFksn3QVvMHCpbT8nEMRAKiYj6y7v4I7yzbXF5aD705f41MLuzXljHTxOMJC0\
        8o2onKJmDdr9+Fv3MnBurBAUMGmQpEXX4lRoXI0uG5+lOVne5WbYCfEXmDq7gF+7YZ9S4qZrgN457AbkB1BRhJmPVqaA5ra5ffKQfXKgtLsi\
        KpgBEurY0snrl7sRenEOxD1wne7qc0lhi5neHA+W0vyUmI/SxrnAMusLW6zO3xZwWGittTojRI/foeeFrELyyHu2zA==
        """
}
