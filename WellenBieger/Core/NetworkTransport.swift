import Foundation
import os

/// Sends requests to one device. Trusts a certificate the system rejects only if the user confirmed it
/// or its public key.
final class NetworkTransport: Sendable {
    private let session: URLSession
    private let host: String
    private let credentials: Credentials

    init(host: String, credentials: Credentials) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 3
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
        self.host = host
        self.credentials = credentials
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let delegate = TaskDelegate(host: host, credentials: credentials)
        do {
            let (data, response) = try await session.data(for: request, delegate: delegate)
            guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
            return (data, response)
        } catch {
            if let certificate = delegate.rejectedCertificate {
                throw PluginError.untrustedCertificate(
                    fingerprint: certificate.fingerprint, publicKey: certificate.publicKey)
            }
            throw error
        }
    }

    private final class TaskDelegate: NSObject, URLSessionTaskDelegate, Sendable {
        private let host: String
        private let credentials: Credentials
        private let rejected = OSAllocatedUnfairLock<ServerCertificate?>(initialState: nil)

        var rejectedCertificate: ServerCertificate? { rejected.withLock { $0 } }

        init(host: String, credentials: Credentials) {
            self.host = host
            self.credentials = credentials
        }

        func urlSession(
            _ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge
        ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
            let space = challenge.protectionSpace
            guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust, let trust = space.serverTrust,
                !SecTrustEvaluateWithError(trust, nil)
            else { return (.performDefaultHandling, nil) }

            guard space.host.caseInsensitiveCompare(host) == .orderedSame,
                let leaf = (SecTrustCopyCertificateChain(trust) as? [SecCertificate])?.first
            else { return (.cancelAuthenticationChallenge, nil) }
            let certificate = ServerCertificate(leaf)
            if credentials.trusts(certificate) { return (.useCredential, URLCredential(trust: trust)) }
            rejected.withLock { $0 = certificate }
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
