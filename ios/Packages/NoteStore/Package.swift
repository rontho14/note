// swift-tools-version: 6.2
import PackageDescription

let strictSettings: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .strictMemorySafety(),
    .treatAllWarnings(as: .error),
]

let package = Package(
    name: "NoteStore",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "NoteStore", targets: ["NoteStore"]),
        .library(name: "NoteStoreTesting", targets: ["NoteStoreTesting"]),
    ],
    dependencies: [
        .package(path: "../NoteCore"),
        .package(url: "https://github.com/groue/GRDB.swift.git", exact: "7.12.0"),
    ],
    targets: [
        .target(
            name: "NoteStore",
            dependencies: ["NoteCore", .product(name: "GRDB", package: "GRDB.swift")],
            swiftSettings: strictSettings
        ),
        .target(
            name: "NoteStoreTesting",
            dependencies: ["NoteStore", "NoteCore", .product(name: "GRDB", package: "GRDB.swift")],
            swiftSettings: strictSettings
        ),
        .executableTarget(
            name: "NoteInvariants",
            dependencies: ["NoteStore", "NoteCore"],
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "NoteStoreTests",
            dependencies: [
                "NoteStore", "NoteStoreTesting", "NoteCore", .product(name: "NoteCoreTesting", package: "NoteCore"),
                .product(name: "GRDB", package: "GRDB.swift"),
            ],
            resources: [.copy("SearchSamples")],
            swiftSettings: strictSettings
        ),
    ]
)
