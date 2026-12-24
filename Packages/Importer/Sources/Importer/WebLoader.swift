import Foundation

/// Lädt Seiten und Bilder mit Größenlimit und übersetzt Netzwerkfehler.
struct WebLoader: Sendable {
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 60
        return URLSession(configuration: configuration)
    }()

    func load(_ url: URL, maxBytes: Int) async throws -> LoadedResource {
        var request = URLRequest(url: url)
        request.setValue("de-DE,de;q=0.9,en;q=0.5", forHTTPHeaderField: "Accept-Language")
        do {
            let (bytes, response) = try await Self.session.bytes(for: request, delegate: RedirectGuard())
            if let http = response as? HTTPURLResponse { try Self.check(http) }
            guard response.expectedContentLength <= Int64(maxBytes) else { throw ImportError.tooLarge }
            var data = Data()
            for try await byte in bytes {
                data.append(byte)
                if data.count > maxBytes { throw ImportError.tooLarge }
            }
            return LoadedResource(data: data, url: response.url ?? url, mimeType: response.mimeType)
        } catch let error as URLError {
            switch error.code {
            case .cancelled: throw CancellationError()
            case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff: throw ImportError.offline
            case .timedOut: throw ImportError.timeout
            case .badURL, .unsupportedURL: throw ImportError.unsupportedLink
            default: throw ImportError.connectionFailed
            }
        }
    }

    private static func check(_ response: HTTPURLResponse) throws {
        switch response.statusCode {
        case 200..<300: return
        case 300..<400: throw ImportError.instagramLink // nur `RedirectGuard` hält Weiterleitungen an
        case 401, 402, 403, 429, 451: throw ImportError.accessDenied
        case 404, 410: throw ImportError.pageNotFound
        default: throw ImportError.serverError(response.statusCode)
        }
    }
}

/// Kurzlinks dürfen nicht über Umwege zu Instagram führen.
private final class RedirectGuard: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest
    ) async -> URLRequest? {
        guard let url = request.url, !WebLink.isInstagram(url) else { return nil }
        return request
    }
}
