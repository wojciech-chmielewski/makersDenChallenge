import Combine
import Foundation

public final class GitHubAutocompleteViewModel: ObservableObject {
    public struct Configuration: Equatable {
        public let minimumSearchLength: Int
        public let limit: Int
        public let debounceInterval: DispatchQueue.SchedulerTimeType.Stride

        public static let `default` = Configuration(
            minimumSearchLength: 3,
            limit: 50,
            debounceInterval: .milliseconds(300)
        )

        public init(
            minimumSearchLength: Int,
            limit: Int,
            debounceInterval: DispatchQueue.SchedulerTimeType.Stride
        ) {
            self.minimumSearchLength = max(minimumSearchLength, 1)
            self.limit = max(limit, 1)
            self.debounceInterval = debounceInterval
        }
    }

    public enum State: Equatable {
        case idle
        case loading
        case results([GitHubAutocompleteItem])
        case empty
        case error(Error)

        public static func == (lhs: State, rhs: State) -> Bool {
            switch (lhs, rhs) {
            case (.idle, .idle), (.loading, .loading), (.empty, .empty):
                return true
            case (.results(let lhsItems), .results(let rhsItems)):
                return lhsItems == rhsItems
            case (.error(let lhsError), .error(let rhsError)):
                return lhsError.message == rhsError.message
            default:
                return false
            }
        }
    }

    @Published public var query: String
    @Published public private(set) var state: State = .idle

    private let service: GitHubAutocompleteServing
    private let configuration: Configuration
    private var cancellables = Set<AnyCancellable>()

    public init(
        service: GitHubAutocompleteServing = GitHubAutocompleteService(),
        query: String = "",
        configuration: Configuration = .default
    ) {
        self.service = service
        self.query = query
        self.configuration = configuration

        bind()
    }

    private func bind() {
        $query
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .removeDuplicates()
            .debounce(for: configuration.debounceInterval, scheduler: DispatchQueue.main)
            .map { [weak self] query -> AnyPublisher<State, Never> in
                guard let self else {
                    return Just(.idle).eraseToAnyPublisher()
                }

                guard query.count >= configuration.minimumSearchLength else {
                    return Just(.idle).eraseToAnyPublisher()
                }

                let results = service.search(query: query, limit: configuration.limit)
                    .map { items in
                        return items.isEmpty ? State.empty : State.results(items)
                    }
                    .catch { error in
                        Just(.error(error))
                    }

                return Just(.loading)
                    .append(results)
                    .eraseToAnyPublisher()
            }
            .switchToLatest()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.state = state
            }
            .store(in: &cancellables)
    }
}

extension Error {
    var message: String {
        guard let serviceError = self as? GitHubAutocompleteServiceError else {
            return "GitHub search failed. Please try again."
        }

        switch serviceError {
        case .invalidURL:
            return "Invalid GitHub search URL."
        case .invalidResponse:
            return "GitHub returned an invalid response."
        case .httpStatus(let statusCode):
            return "GitHub search failed with status \(statusCode)."
        }
    }
}
