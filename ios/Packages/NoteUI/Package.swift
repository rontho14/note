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
    name: "NoteUI",
    platforms: [.iOS(.v26)],
    products: [.library(name: "NoteUI", targets: ["NoteUI"])],
    dependencies: [
        .package(path: "../NoteCore"), .package(path: "../NoteStore"), .package(path: "../NoteTelemetry"),
    ],
    targets: [
        .target(
            name: "NoteUI",
            dependencies: ["NoteCore", .product(name: "NoteTelemetry", package: "NoteTelemetry")],
            resources: [.copy("Fonts")],
            swiftSettings: strictSettings + [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "NoteUITests",
            dependencies: [
                "NoteUI", "NoteCore", .product(name: "NoteCoreTesting", package: "NoteCore"),
                .product(name: "NoteStore", package: "NoteStore"),
                .product(name: "NoteStoreTesting", package: "NoteStore"),
            ],
            swiftSettings: strictSettings + [.defaultIsolation(MainActor.self)]
        ),
    ]
)
