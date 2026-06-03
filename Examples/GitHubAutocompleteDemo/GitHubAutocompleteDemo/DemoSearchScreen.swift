import GithubAutocompleteView
import SwiftUI

struct DemoSearchScreen: View {
    @State private var selectedItem: GitHubAutocompleteItem?

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    GitHubAutocompleteView(placeholder: "Search users or repositories") { item in
                        selectedItem = item
                    }

                    if let selectedItem {
                        SelectedItemView(item: selectedItem)
                    }
                }
                .padding()
            }
            .navigationTitle("GitHub Search")
        }
        .navigationViewStyle(.stack)
    }
}

private struct SelectedItemView: View {
    let item: GitHubAutocompleteItem

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Selected")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(item.displayName)
                .font(.headline)

            Text(item.kind == .user ? "GitHub user profile" : "GitHub repository")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Link(item.htmlURL.absoluteString, destination: item.htmlURL)
                .font(.footnote)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    DemoSearchScreen()
}
