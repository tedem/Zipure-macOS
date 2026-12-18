//
//  CleaningServiceTests.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation
import Testing

@testable import ZipureKit

struct CleaningServiceTests {
    private func makeArchive(in sandbox: Sandbox, name: String = "Photos.zip") throws -> URL {
        var builder = TestZipBuilder()
        builder.add("Photos/", "")
        builder.add("Photos/one.jpg", "jpeg data")
        builder.add("Photos/.DS_Store", "finder")
        builder.add("Photos/Thumbs.db", "windows")
        let archive = sandbox.path(name)
        try builder.build().write(to: archive)
        return archive
    }

    private func files(in folder: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
    }

    @Test func savesCleanedCopyAndNeverTouchesTheOriginal() throws {
        let sandbox = try Sandbox()
        let archive = try makeArchive(in: sandbox)
        let hashBefore = try sha256(of: archive)

        let result = try CleaningService.run(
            input: archive,
            destination: .folder(sandbox.url, suffix: "-cleaned"),
            rules: allRules
        )

        #expect(result.outputURL.lastPathComponent == "Photos-cleaned.zip")
        #expect(try archiveIsValid(result.outputURL))
        #expect(try entryNames(of: result.outputURL) == ["Photos/", "Photos/one.jpg"])
        #expect(try sha256(of: archive) == hashBefore)
    }

    @Test func neverOverwritesExistingFilesInFolder() throws {
        let sandbox = try Sandbox()
        let archive = try makeArchive(in: sandbox)
        try sandbox.write("keep me", to: "Photos-cleaned.zip")

        let result = try CleaningService.run(
            input: archive,
            destination: .folder(sandbox.url, suffix: "-cleaned"),
            rules: allRules
        )

        #expect(result.outputURL.lastPathComponent == "Photos-cleaned 2.zip")
        #expect(
            try String(contentsOf: sandbox.path("Photos-cleaned.zip"), encoding: .utf8)
                == "keep me")
    }

    @Test func emptySuffixFallsBackToCleaned() throws {
        let sandbox = try Sandbox()
        let archive = try makeArchive(in: sandbox)

        let result = try CleaningService.run(
            input: archive,
            destination: .folder(sandbox.url, suffix: "  "),
            rules: allRules
        )

        #expect(result.outputURL.lastPathComponent == "Photos-cleaned.zip")
    }

    @Test func savesToChosenFileReplacingIt() throws {
        let sandbox = try Sandbox()
        let archive = try makeArchive(in: sandbox)
        let target = try sandbox.write("old", to: "Chosen.zip")

        let result = try CleaningService.run(
            input: archive,
            destination: .file(target),
            rules: allRules
        )

        #expect(result.outputURL == target)
        #expect(try archiveIsValid(target))
    }

    @Test func refusesToOverwriteTheOriginal() throws {
        let sandbox = try Sandbox()
        let archive = try makeArchive(in: sandbox)
        let hashBefore = try sha256(of: archive)

        #expect(throws: ZipureError.sameInputAndOutput) {
            try CleaningService.run(input: archive, destination: .file(archive), rules: allRules)
        }
        #expect(try sha256(of: archive) == hashBefore)
    }

    @Test func checksFreeSpaceBeforeWriting() throws {
        let sandbox = try Sandbox()
        let archive = try makeArchive(in: sandbox)

        #expect(throws: ZipureError.self) {
            try CleaningService.run(
                input: archive,
                destination: .folder(sandbox.url, suffix: "-cleaned"),
                rules: allRules,
                availableCapacity: { _ in 100 }
            )
        }
        #expect(try files(in: sandbox.url) == ["Photos.zip"])
    }

    @Test func damagedArchiveLeavesFolderUntouched() throws {
        let sandbox = try Sandbox()
        let broken = try sandbox.write(String(repeating: "not a zip ", count: 50), to: "Broken.zip")

        #expect(throws: ZipureError.notAZipArchive) {
            try CleaningService.run(
                input: broken,
                destination: .folder(sandbox.url, suffix: "-cleaned"),
                rules: allRules
            )
        }
        #expect(try files(in: sandbox.url) == ["Broken.zip"])
    }

    @Test func cancellationRemovesPartialOutput() async throws {
        let sandbox = try Sandbox()
        var builder = TestZipBuilder()
        builder.add(
            TestZipBuilder.Entry(
                name: Data("big.bin".utf8), contents: Data(repeating: 7, count: 12 << 20)))
        builder.add(".DS_Store", "x")
        let archive = sandbox.path("Big.zip")
        try builder.build().write(to: archive)
        let hashBefore = try sha256(of: archive)
        let temporary = sandbox.path("tmp")
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
        let output = sandbox.path("out")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

        let task = Task {
            try CleaningService.run(
                input: archive,
                destination: .folder(output, suffix: "-cleaned"),
                rules: allRules,
                progress: { fraction in
                    // Cancel from inside, once the copy is under way.
                    if fraction > 0.05 {
                        withUnsafeCurrentTask { $0?.cancel() }
                    }
                },
                temporaryDirectory: temporary
            )
        }

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(try files(in: temporary).isEmpty)
        #expect(try files(in: output).isEmpty)
        #expect(try sha256(of: archive) == hashBefore)
    }

    @Test func leavesNoTemporaryFilesBehind() throws {
        let sandbox = try Sandbox()
        let archive = try makeArchive(in: sandbox)
        let broken = try sandbox.write("nope", to: "Broken.zip")
        let temporary = sandbox.path("tmp")
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)

        _ = try CleaningService.run(
            input: archive,
            destination: .folder(sandbox.url, suffix: "-cleaned"),
            rules: allRules,
            temporaryDirectory: temporary
        )

        #expect(throws: ZipureError.self) {
            try CleaningService.run(
                input: broken,
                destination: .folder(sandbox.url, suffix: "-cleaned"),
                rules: allRules,
                temporaryDirectory: temporary
            )
        }

        #expect(try files(in: temporary).isEmpty)
    }
}
