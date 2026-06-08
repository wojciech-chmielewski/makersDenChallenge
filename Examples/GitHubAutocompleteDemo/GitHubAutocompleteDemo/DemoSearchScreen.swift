import GithubAutocompleteView
import SwiftUI

struct DemoSearchScreen: View {
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading) {
                    GitHubAutocompleteView(placeholder: "Search users or repositories")
                }
                .padding()
            }
            .navigationTitle("GitHub Search")
        }
        .navigationViewStyle(.stack)
    }
}

#Preview {
    DemoSearchScreen()
}
