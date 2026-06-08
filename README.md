# GithubAutocompleteView

Reusable iOS SwiftUI autocomplete component for GitHub users and repositories.

## Requirements covered

- No existing autocomplete library.
- Searches start after at least 3 characters.
- Fetches both GitHub users and repositories.
- Combines both result types into one list and sorts alphabetically by profile login or repository name.
- Caps requests and displayed results at 50 items.
- Shows loading, empty, and error feedback.
- Uses Combine `debounce`, `removeDuplicates`, and `switchToLatest` to handle rapid input changes.
- Reusable view model, service protocol, and SwiftUI component.

## Usage

```swift
import SwiftUI
import GithubAutocompleteView

struct SearchScreen: View {
    var body: some View {
        GitHubAutocompleteView()
        .padding()
    }
}
```

You can inject a custom service for tests, previews, or authenticated GitHub requests:

```swift
let viewModel = GitHubAutocompleteViewModel(service: MyAutocompleteService())

GitHubAutocompleteView(viewModel: viewModel)
```

Customize the behavior with a single optional configuration:

```swift
let viewModel = GitHubAutocompleteViewModel(
    configuration: GitHubAutocompleteViewModel.Configuration(
        minimumSearchLength: 3,
        limit: 50,
        debounceInterval: .milliseconds(300)
    )
)
```

When no configuration is passed, the view model uses `GitHubAutocompleteViewModel.Configuration.default`.

## Tests

Package contains unit tests for all requirments.
Run the full test suite with:

```sh
xcodebuild test -scheme GithubAutocompleteView -destination "platform=iOS Simulator,name=iPhone 17,OS=latest"
```

## Demo app

For manuall test open the one-screen iOS demo app in Xcode:

```sh
open Examples/GitHubAutocompleteDemo/GitHubAutocompleteDemo.xcodeproj
```

Select the `GitHubAutocompleteDemo` scheme and run it on an iPhone or iPad simulator.
