// swift-tools-version: 6.0
//
//  Package.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//
//  Builds the archive engine (Zipure/Services/ArchiveEngine, linked into Sources) as a
//  standalone library so it can be tested from the command line with
//  `swift test --package-path Packages/ZipureKit`. The app compiles the same files. It lives in a subfolder so that opening the project
//  folder in Xcode does not open it as a package instead of Zipure.xcodeproj.
//

import PackageDescription

let package = Package(
    name: "ZipureKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "ZipureKit", targets: ["ZipureKit"])
    ],
    targets: [
        .target(
            name: "ZipureKit",
            path: "Sources/ZipureKit"
        ),
        .testTarget(
            name: "ZipureKitTests",
            dependencies: ["ZipureKit"],
            path: "Tests/ZipureKitTests"
        ),
    ]
)
