import Combine
import Foundation
import Testing
@testable import GithubAutocompleteView

@Suite
struct GitHubAutocompleteViewModelTests {
    @Test
    func doesNotSearchBeforeMinimumQueryLength() async throws {
        let service = MockAutocompleteService()
        let viewModel = GitHubAutocompleteViewModel(
            service: service,
            configuration: testConfiguration(debounceInterval: .milliseconds(1))
        )

        viewModel.query = "sw"

        try await Task.sleep(for: .milliseconds(50))

        #expect(service.queries == [])
        #expect(viewModel.state == .idle)
    }

    @Test
    func searchEmitsResultsAndPassesRequestLimit() async throws {
        let service = MockAutocompleteService()
        service.results = [
            item("a", kind: .repository),
            item("b", kind: .user),
            item("c", kind: .repository)
        ]

        let viewModel = GitHubAutocompleteViewModel(
            service: service,
            configuration: testConfiguration(
                limit: 2,
                debounceInterval: .milliseconds(1)
            )
        )

        viewModel.query = "swift"

        let state = try await waitForState(viewModel) {
            if case .results = $0 { return true }
            return false
        }

        guard case .results(let items) = state else {
            Issue.record("Expected results state.")
            return
        }

        #expect(service.queries == ["swift"])
        #expect(service.limits == [2])
        #expect(items.map(\.displayName) == ["a", "b", "c"])
    }

    @Test
    func rapidInputChangesUseLatestQueryOnly() async throws {
        let service = MockAutocompleteService()
        service.results = [item("swift", kind: .repository)]

        let viewModel = GitHubAutocompleteViewModel(
            service: service,
            configuration: testConfiguration(debounceInterval: .milliseconds(30))
        )

        viewModel.query = "swi"
        viewModel.query = "swif"
        viewModel.query = "swift"

        _ = try await waitForState(viewModel) {
            if case .results = $0 { return true }
            return false
        }

        #expect(service.queries == ["swift"])
    }

    @Test
    func errorStateShowsFeedback() async throws {
        let service = MockAutocompleteService()
        service.error = GitHubAutocompleteServiceError.httpStatus(403)

        let viewModel = GitHubAutocompleteViewModel(
            service: service,
            configuration: testConfiguration(debounceInterval: .milliseconds(1))
        )

        viewModel.query = "swift"

        let state = try await waitForState(viewModel) {
            if case .error = $0 { return true }
            return false
        }

        guard case .error(let error) = state else {
            Issue.record("Expected error state.")
            return
        }

        #expect(error.message == "GitHub search failed with status 403.")
    }
}

private func testConfiguration(
    minimumSearchLength: Int = 3,
    limit: Int = 50,
    debounceInterval: DispatchQueue.SchedulerTimeType.Stride
) -> GitHubAutocompleteViewModel.Configuration {
    GitHubAutocompleteViewModel.Configuration(
        minimumSearchLength: minimumSearchLength,
        limit: limit,
        debounceInterval: debounceInterval
    )
}

private func waitForState(
    _ viewModel: GitHubAutocompleteViewModel,
    timeout: Duration = .seconds(1),
    matching predicate: (GitHubAutocompleteViewModel.State) -> Bool
) async throws -> GitHubAutocompleteViewModel.State {
    let clock = ContinuousClock()
    let deadline = clock.now.advanced(by: timeout)

    while clock.now < deadline {
        let state = viewModel.state
        if predicate(state) {
            return state
        }

        try await Task.sleep(for: .milliseconds(10))
    }

    Issue.record("Timed out waiting for expected state. Last state: \(viewModel.state)")
    return viewModel.state
}

private final class MockAutocompleteService: GitHubAutocompleteServing {
    var results: [GitHubAutocompleteItem] = []
    var error: Error?
    private(set) var queries: [String] = []
    private(set) var limits: [Int] = []

    func search(query: String, limit: Int) -> AnyPublisher<[GitHubAutocompleteItem], Error> {
        queries.append(query)
        limits.append(limit)

        if let error {
            return Fail(error: error).eraseToAnyPublisher()
        }

        return Just(results)
            .setFailureType(to: Error.self)
            .eraseToAnyPublisher()
    }
}

private func item(_ displayName: String, kind: GitHubAutocompleteItem.Kind) -> GitHubAutocompleteItem {
    GitHubAutocompleteItem(
        id: "\(kind.rawValue)-\(displayName)",
        kind: kind,
        displayName: displayName,
        subtitle: nil,
        avatarURL: nil,
        htmlURL: URL(string: "https://github.com/\(displayName)")!
    )
}
