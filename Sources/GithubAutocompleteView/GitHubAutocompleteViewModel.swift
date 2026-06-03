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
            self.limit = min(max(limit, 1), 50)
            self.debounceInterval = debounceInterval
        }
    }

    public enum State: Equatable {
        case idle
        case loading
        case results([GitHubAutocompleteItem])
        case empty
        case error(String)
    }

    @Published public var query: String
    @Published public private(set) var state: State = .idle

    private let service: GitHubAutocompleteServing
    private let minimumSearchLength: Int
    private let limit: Int
    private let debounceInterval: DispatchQueue.SchedulerTimeType.Stride
    private var cancellables = Set<AnyCancellable>()

    public init(
        service: GitHubAutocompleteServing = GitHubAutocompleteService(),
        query: String = "",
        configuration: Configuration = .default
    ) {
        self.service = service
        self.query = query
        self.minimumSearchLength = configuration.minimumSearchLength
        self.limit = configuration.limit
        self.debounceInterval = configuration.debounceInterval

        bind()
    }

    private func bind() {
        $query
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .removeDuplicates()
            .debounce(for: debounceInterval, scheduler: DispatchQueue.main)
            .map { [weak self] query -> AnyPublisher<State, Never> in
                guard let self else {
                    return Just(State.idle).eraseToAnyPublisher()
                }

                guard query.count >= minimumSearchLength else {
                    return Just(State.idle).eraseToAnyPublisher()
                }

                let loading = Just(State.loading)
                let results = service.search(query: query, limit: limit)
                    .map { items in
                        let sortedItems = Array(items.sortedByDisplayName().prefix(self.limit))
                        return sortedItems.isEmpty ? State.empty : State.results(sortedItems)
                    }
                    .catch { error in
                        Just(State.error(Self.message(for: error)))
                    }

                return loading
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

    private static func message(for error: Error) -> String {
        if let serviceError = error as? GitHubAutocompleteServiceError {
            switch serviceError {
            case .invalidURL:
                return "Invalid GitHub search URL."
            case .invalidResponse:
                return "GitHub returned an invalid response."
            case .httpStatus(let statusCode):
                return "GitHub search failed with status \(statusCode)."
            }
        }

        return "GitHub search failed. Please try again."
    }
}
