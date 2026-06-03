import Foundation

public struct GitHubAutocompleteItem: Identifiable, Equatable {
    public enum Kind: String, Equatable {
        case user
        case repository
    }

    public let id: String
    public let kind: Kind
    public let displayName: String
    public let subtitle: String?
    public let avatarURL: URL?
    public let htmlURL: URL

    public init(
        id: String,
        kind: Kind,
        displayName: String,
        subtitle: String?,
        avatarURL: URL?,
        htmlURL: URL
    ) {
        self.id = id
        self.kind = kind
        self.displayName = displayName
        self.subtitle = subtitle
        self.avatarURL = avatarURL
        self.htmlURL = htmlURL
    }
}
