import CryptoKit
import Foundation
import os

/// Sends requests to one device. Trusts a certificate the system rejects only if the user confirmed its fingerprint.
final class NetworkTransport: Sendable {
    private let session: URLSession
    private let host: String
    private let confirmedFingerprint: String?

    init(host: String, confirmedFingerprint: String?) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 3
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
        self.host = host
        self.confirmedFingerprint = confirmedFingerprint
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let delegate = TaskDelegate(host: host, confirmedFingerprint: confirmedFingerprint)
        do {
            let (data, response) = try await session.data(for: request, delegate: delegate)
            guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
            return (data, response)
        } catch {
            if let fingerprint = delegate.rejectedFingerprint {
                throw PluginError.untrustedCertificate(fingerprint: fingerprint)
            }
            throw error
        }
    }

    private final class TaskDelegate: NSObject, URLSessionTaskDelegate, Sendable {
        private let host: String
        private let confirmedFingerprint: String?
        private let rejected = OSAllocatedUnfairLock<String?>(initialState: nil)

        var rejectedFingerprint: String? { rejected.withLock { $0 } }

        init(host: String, confirmedFingerprint: String?) {
            self.host = host
            self.confirmedFingerprint = confirmedFingerprint
        }

        func urlSession(
            _ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge
        ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
            let space = challenge.protectionSpace
            guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust, let trust = space.serverTrust,
                !SecTrustEvaluateWithError(trust, nil)
            else { return (.performDefaultHandling, nil) }

            guard space.host.caseInsensitiveCompare(host) == .orderedSame,
                let certificate = (SecTrustCopyCertificateChain(trust) as? [SecCertificate])?.first
            else { return (.cancelAuthenticationChallenge, nil) }
            let fingerprint = SHA256.hash(data: SecCertificateCopyData(certificate) as Data)
                .map { String(format: "%02X", $0) }
                .joined(separator: ":")
            if fingerprint == confirmedFingerprint { return (.useCredential, URLCredential(trust: trust)) }
            rejected.withLock { $0 = fingerprint }
            return (.cancelAuthenticationChallenge, nil)
        }

        /// A redirect would send the API key to another address.
        func urlSession(
            _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest
        ) async -> URLRequest? {
            nil
        }
    }
}
