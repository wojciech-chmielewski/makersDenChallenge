import SwiftUI

public struct GitHubAutocompleteView: View {
    
    @StateObject private var viewModel: GitHubAutocompleteViewModel
    
    private let placeholder: String
    private let onSelect: (GitHubAutocompleteItem) -> Void

    public init(
        placeholder: String = "Search GitHub",
        viewModel: @autoclosure @escaping () -> GitHubAutocompleteViewModel = GitHubAutocompleteViewModel(),
        onSelect: @escaping (GitHubAutocompleteItem) -> Void
    ) {
        self.placeholder = placeholder
        self._viewModel = StateObject(wrappedValue: viewModel())
        self.onSelect = onSelect
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField(placeholder, text: $viewModel.query)
                .textFieldStyle(.roundedBorder)
                #if os(iOS)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                #endif

            content
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle:
            EmptyView()
        case .loading:
            HStack(spacing: 8) {
                ProgressView()
                Text("Loading...")
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 8)
        case .empty:
            Text("No results found")
                .foregroundStyle(.secondary)
                .padding(.vertical, 8)
        case .error(let message):
            Text(message)
                .foregroundStyle(.red)
                .padding(.vertical, 8)
        case .results(let items):
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(items) { item in
                        Button {
                            onSelect(item)
                        } label: {
                            GitHubAutocompleteRow(item: item)
                        }
                        .buttonStyle(.plain)

                        Divider()
                    }
                }
            }
        }
    }
}

private struct GitHubAutocompleteRow: View {
    let item: GitHubAutocompleteItem

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: item.avatarURL) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                default:
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.secondary.opacity(0.2))
                        .overlay {
                            Text(item.kind == .user ? "U" : "R")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                }
            }
            .frame(width: 36, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 4))

            VStack(alignment: .leading, spacing: 3) {
                Text(item.displayName)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(item.kind == .user ? "User" : "Repository")
                        .font(.caption.weight(.semibold))

                    if let subtitle = item.subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}
