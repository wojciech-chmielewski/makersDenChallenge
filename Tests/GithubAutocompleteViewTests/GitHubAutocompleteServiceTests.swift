import Combine
import Foundation
import Testing
@testable import GithubAutocompleteView

@Suite(.serialized)
struct GitHubAutocompleteServiceTests {
    @Test
    func searchFetchesUsersAndRepositoriesWithLimitThenSortsCombinedResults() async throws {
        let requestRecorder = RequestRecorder()
        let service = GitHubAutocompleteService(
            session: makeSession { request in
                requestRecorder.record(request)

                switch request.url?.path {
                case "/search/users":
                    return try response(
                        request: request,
                        json: """
                        {
                          "items": [
                            \(mockUserJson(id: 1, name: "betaUser")),
                            \(mockUserJson(id: 2, name: "alphaUser")),
                            \(mockUserJson(id: 3, name: "gammaUser"))
                          ]
                        }
                        """
                    )
                case "/search/repositories":
                    return try response(
                        request: request,
                        json: """
                        {
                            "items": [
                                \(mockRepoJson(id: 1, name: "betaRepo")),
                                \(mockRepoJson(id: 2, name: "alphaRepo")),
                                \(mockRepoJson(id: 3, name: "gammaRepo"))
                            ]
                        }
                        """
                    )
                default:
                    return try response(request: request, statusCode: 404, json: "{}")
                }
            }
        )

        let items = try await service.search(query: "swift", limit: 2).asyncValue()

        #expect(items.map(\.displayName) == ["alphaRepo", "alphaUser", "betaRepo", "betaUser"])

        let urls = requestRecorder.requests.compactMap(\.url)
        #expect(urls.allSatisfy { queryValue("q", in: $0) == "swift" })
        #expect(urls.allSatisfy { queryValue("per_page", in: $0) == "2" })
    }

    @Test
    func searchFailsForHttpErrors() async throws {
        let service = GitHubAutocompleteService(
            session: makeSession { request in
                try response(request: request, statusCode: 403, json: #"{"message":"rate limit"}"#)
            }
        )

        do {
            _ = try await service.search(query: "swift", limit: 10).asyncValue()
            Issue.record("Expected search to throw.")
        } catch let error as GitHubAutocompleteServiceError {
            #expect(error == .httpStatus(403))
        }
    }
}

private final class RequestRecorder {
    private let lock = NSLock()
    private var storedRequests: [URLRequest] = []

    var requests: [URLRequest] {
        lock.withLock {
            storedRequests
        }
    }

    func record(_ request: URLRequest) {
        lock.withLock {
            storedRequests.append(request)
        }
    }
}

private final class URLProtocolMock: URLProtocol {
    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: GitHubAutocompleteServiceError.invalidResponse)
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private func makeSession(
    handler: @escaping (URLRequest) throws -> (HTTPURLResponse, Data)
) -> URLSession {
    URLProtocolMock.handler = handler

    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [URLProtocolMock.self]

    return URLSession(configuration: configuration)
}

private func response(
    request: URLRequest,
    statusCode: Int = 200,
    json: String
) throws -> (HTTPURLResponse, Data) {
    let url = try #require(request.url)
    let response = try #require(
        HTTPURLResponse(
            url: url,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )
    )
    let data = try #require(json.data(using: .utf8))

    return (response, data)
}

private func queryValue(_ name: String, in url: URL) -> String? {
    URLComponents(url: url, resolvingAgainstBaseURL: false)?
        .queryItems?
        .first { $0.name == name }?
        .value
}

final class CancellableBox: @unchecked Sendable {
    var cancellable: AnyCancellable?
}

private extension Publisher {
    func asyncValue() async throws -> Output {
        let box = CancellableBox()

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                box.cancellable = first()
                    .sink(
                        receiveCompletion: { completion in
                            if case .failure(let error) = completion {
                                continuation.resume(throwing: error)
                            }
                            box.cancellable = nil
                        },
                        receiveValue: { value in
                            continuation.resume(returning: value)
                        }
                    )
            }
        } onCancel: {
            box.cancellable?.cancel()
        }
    }
}

extension GitHubAutocompleteServiceTests {
    func mockUserJson(id: Int, name: String) -> String {
        """
        {
          "id": \(id),
          "login": "\(name)",
          "avatar_url": "https://example.com/\(name).png",
          "html_url": "https://github.com/\(name)"
        }
        """
    }
    
    func mockRepoJson(id: Int, name: String) -> String {
        """
        {
          "id": \(id),
          "full_name": "\(name)",
          "description": "\(name) repository",
          "html_url": "https://github.com/\(name)/repository",
          "owner": {
            "avatar_url": "https://example.com/\(name).png"
          }
        }
        """
    }
}
