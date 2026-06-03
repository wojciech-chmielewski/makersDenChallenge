// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GithubAutocompleteView",
    platforms: [
        .iOS(.v15),
        .macOS(.v12)
    ],
    products: [
        .library(
            name: "GithubAutocompleteView",
            targets: ["GithubAutocompleteView"]
        )
    ],
    targets: [
        .target(
            name: "GithubAutocompleteView"
        ),
        .testTarget(
            name: "GithubAutocompleteViewTests",
            dependencies: ["GithubAutocompleteView"]
        )
    ]
)
