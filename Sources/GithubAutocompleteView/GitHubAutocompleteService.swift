import Combine
import Foundation

public protocol GitHubAutocompleteServing {
    func search(query: String, limit: Int) -> AnyPublisher<[GitHubAutocompleteItem], Error>
}

public enum GitHubAutocompleteServiceError: Error, Equatable {
    case invalidURL
    case invalidResponse
    case httpStatus(Int)
}

public final class GitHubAutocompleteService: GitHubAutocompleteServing {
    private let session: URLSession
    private let baseURL: URL
    private let decoder: JSONDecoder

    public init(
        session: URLSession = .shared,
        baseURL: URL = URL(string: "https://api.github.com")!
    ) {
        self.session = session
        self.baseURL = baseURL
        self.decoder = JSONDecoder()
        self.decoder.keyDecodingStrategy = .convertFromSnakeCase
    }

    public func search(query: String, limit: Int) -> AnyPublisher<[GitHubAutocompleteItem], Error> {
        let cappedLimit = max(limit, 1)
        let users = request(
            path: "/search/users",
            query: query,
            limit: cappedLimit,
            decodeTo: GitHubUserSearchResponse.self
        )
            .map { response in
                response.items
                    .prefix(cappedLimit) // additional check if service returns too much items
                    .map { user in
                        GitHubAutocompleteItem(
                            id: "user-\(user.id)",
                            kind: .user,
                            displayName: user.login,
                            subtitle: "Profile",
                            avatarURL: user.avatarUrl,
                            htmlURL: user.htmlUrl
                        )
                    }
            }
        
        let repositories = request(
            path: "/search/repositories",
            query: query,
            limit: cappedLimit,
            decodeTo: GitHubRepositorySearchResponse.self
        )
            .map { response in
                response.items
                    .prefix(cappedLimit) // additional check if service returns too much items
                    .map { repository in
                        GitHubAutocompleteItem(
                            id: "repository-\(repository.id)",
                            kind: .repository,
                            displayName: repository.fullName,
                            subtitle: repository.description,
                            avatarURL: repository.owner.avatarUrl,
                            htmlURL: repository.htmlUrl
                        )
                    }
        }

        return Publishers.Zip(users, repositories)
            .map { users, repositories in
                (users + repositories).sortedByDisplayName()
            }
            .eraseToAnyPublisher()
    }

    private func request<Response: Decodable>(
        path: String,
        query: String,
        limit: Int,
        decodeTo type: Response.Type
    ) -> AnyPublisher<Response, Error> {
        guard var components = URLComponents(
            url: baseURL.appendingPathComponent(path),
            resolvingAgainstBaseURL: false
        ) else {
            return Fail(error: GitHubAutocompleteServiceError.invalidURL).eraseToAnyPublisher()
        }

        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "per_page", value: String(limit))
        ]

        guard let url = components.url else {
            return Fail(error: GitHubAutocompleteServiceError.invalidURL).eraseToAnyPublisher()
        }

        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

        return session.dataTaskPublisher(for: request)
            .tryMap { data, response in
                guard let httpResponse = response as? HTTPURLResponse else {
                    throw GitHubAutocompleteServiceError.invalidResponse
                }

                guard (200..<300).contains(httpResponse.statusCode) else {
                    throw GitHubAutocompleteServiceError.httpStatus(httpResponse.statusCode)
                }

                return data
            }
            .decode(type: Response.self, decoder: decoder)
            .eraseToAnyPublisher()
    }
}

private struct GitHubUserSearchResponse: Decodable {
    let items: [GitHubUser]
}

private struct GitHubUser: Decodable {
    let id: Int
    let login: String
    let avatarUrl: URL?
    let htmlUrl: URL
}

private struct GitHubRepositorySearchResponse: Decodable {
    let items: [GitHubRepository]
}

private struct GitHubRepository: Decodable {
    let id: Int
    let fullName: String
    let description: String?
    let htmlUrl: URL
    let owner: GitHubRepositoryOwner
}

private struct GitHubRepositoryOwner: Decodable {
    let avatarUrl: URL?
}

extension Array where Element == GitHubAutocompleteItem {
    func sortedByDisplayName() -> [GitHubAutocompleteItem] {
        sorted {
            let comparison = $0.displayName.localizedCaseInsensitiveCompare($1.displayName)
            if comparison == .orderedSame {
                return $0.kind.rawValue < $1.kind.rawValue
            }

            return comparison == .orderedAscending
        }
    }
}
