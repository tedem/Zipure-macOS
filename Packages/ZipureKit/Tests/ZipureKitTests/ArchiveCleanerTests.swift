//
//  ArchiveCleanerTests.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//

import Foundation
import Synchronization
import Testing

@testable import ZipureKit

struct ArchiveCleanerTests {
    /// An archive like the Finder's "Compress" command makes: `__MACOSX` and `.DS_Store`.
    private func makeFinderArchive(in sandbox: Sandbox) throws -> URL {
        let folder = sandbox.path("Project")
        try sandbox.write("hello world", to: "Project/readme.txt")
        try sandbox.write("nested", to: "Project/Sources/main.swift")
        try sandbox.write("junk", to: "Project/.DS_Store")
        try sandbox.write("junk", to: "Project/Sources/.DS_Store")
        try run(
            "/usr/bin/xattr",
            ["-w", "com.tedem.test", "1", folder.appending(path: "readme.txt").path])

        let archive = sandbox.path("Project.zip")
        try run(
            "/usr/bin/ditto",
            ["-c", "-k", "--sequesterRsrc", "--keepParent", folder.path, archive.path]
        )
        return archive
    }

    @Test func scanFindsFinderJunk() throws {
        let sandbox = try Sandbox()
        let archive = try makeFinderArchive(in: sandbox)

        let report = try ArchiveCleaner.scan(archive, rules: allRules)

        #expect(!report.isClean)
        #expect(report.junkCount(for: .finderMetadata) == 2)
        #expect(report.junkCount(for: .resourceForks) >= 3)
        #expect(
            report.junkEntries.allSatisfy {
                $0.path.contains("__MACOSX") || $0.path.hasSuffix(".DS_Store")
            })
        #expect(report.removableBytes > 0)
    }

    @Test func cleaningRemovesJunkAndKeepsEverythingElse() throws {
        let sandbox = try Sandbox()
        let archive = try makeFinderArchive(in: sandbox)
        let output = sandbox.path("clean.zip")

        let before = try entryNames(of: archive)
        let result = try ArchiveCleaner.clean(archive, to: output, rules: allRules)
        let after = try entryNames(of: output)

        #expect(try archiveIsValid(output))
        #expect(after == before.filter { !$0.contains("__MACOSX") && !$0.hasSuffix(".DS_Store") })
        #expect(after.contains("Project/readme.txt"))
        #expect(try extract("Project/readme.txt", from: output) == "hello world")
        #expect(try extract("Project/Sources/main.swift", from: output) == "nested")

        let fileSize = try #require(
            try FileManager.default.attributesOfItem(atPath: output.path)[.size] as? UInt64
        )
        #expect(result.cleanedSize == fileSize)
        #expect(result.savedBytes > 0)
        #expect(result.keptEntryCount == after.count)
    }

    @Test func scanPredictsSavingsExactly() throws {
        let sandbox = try Sandbox()
        let archive = try makeFinderArchive(in: sandbox)

        let report = try ArchiveCleaner.scan(archive, rules: allRules)
        let result = try ArchiveCleaner.clean(
            archive, to: sandbox.path("out.zip"), rules: allRules)

        #expect(result.savedBytes == report.removableBytes)
    }

    @Test func compressedArchiveFromZipTool() throws {
        let sandbox = try Sandbox()
        try sandbox.write(String(repeating: "compressible text ", count: 2_000), to: "docs/big.txt")
        try sandbox.write("x", to: "docs/.DS_Store")
        try sandbox.write("x", to: "docs/Thumbs.db")
        try sandbox.write("x", to: "docs/._big.txt")
        let archive = sandbox.path("docs.zip")
        try run("/usr/bin/zip", ["-q", "-r", "-9", archive.path, "docs"], in: sandbox.url)

        let output = sandbox.path("out.zip")
        let result = try ArchiveCleaner.clean(archive, to: output, rules: allRules)

        #expect(try archiveIsValid(output))
        #expect(try entryNames(of: output) == ["docs/", "docs/big.txt"])
        #expect(result.removedEntries.count == 3)
        #expect(try extract("docs/big.txt", from: output).count == 36_000)
    }

    @Test func alreadyCleanArchiveIsReportedClean() throws {
        let sandbox = try Sandbox()
        try sandbox.write("a", to: "folder/a.txt")
        let archive = sandbox.path("a.zip")
        try run("/usr/bin/zip", ["-q", "-r", archive.path, "folder"], in: sandbox.url)

        let report = try ArchiveCleaner.scan(archive, rules: allRules)

        #expect(report.isClean)
        #expect(report.entryCount == 2)
        #expect(report.removableBytes == 0)
    }

    @Test func disabledRulesAreKept() throws {
        let sandbox = try Sandbox()
        let archive = try makeFinderArchive(in: sandbox)
        let output = sandbox.path("out.zip")

        try ArchiveCleaner.clean(archive, to: output, rules: [.finderMetadata])
        let names = try entryNames(of: output)

        #expect(names.contains { $0.contains("__MACOSX") })
        #expect(!names.contains { $0.hasSuffix("/.DS_Store") })
    }

    @Test func zip64ArchiveWithDataDescriptors() throws {
        let sandbox = try Sandbox()
        var builder = TestZipBuilder()
        builder.zip64 = true
        builder.dataDescriptors = true
        builder.add("App/", "")
        builder.add("App/.DS_Store", "finder")
        builder.add("App/main.swift", "print(\"hi\")")
        builder.add("__MACOSX/App/._main.swift", "fork")
        builder.add("App/data.bin", String(repeating: "z", count: 5_000))
        let archive = sandbox.path("zip64.zip")
        try builder.build().write(to: archive)
        #expect(try archiveIsValid(archive))

        let output = sandbox.path("out.zip")
        try ArchiveCleaner.clean(archive, to: output, rules: allRules)

        #expect(try archiveIsValid(output))
        #expect(try entryNames(of: output) == ["App/", "App/main.swift", "App/data.bin"])
        #expect(try extract("App/data.bin", from: output).count == 5_000)

        let layout = try ZipArchiveLayout.read(from: output)
        #expect(layout.usesZip64)
        #expect(layout.entries.allSatisfy { $0.offsetField != .standard })
    }

    @Test func preservesArchiveComment() throws {
        let sandbox = try Sandbox()
        var builder = TestZipBuilder()
        builder.comment = Data("Made with care — tedem".utf8)
        builder.add("a.txt", "a")
        builder.add(".DS_Store", "x")
        let archive = sandbox.path("comment.zip")
        try builder.build().write(to: archive)

        let output = sandbox.path("out.zip")
        try ArchiveCleaner.clean(archive, to: output, rules: allRules)

        #expect(try archiveIsValid(output))
        #expect(try ZipArchiveLayout.read(from: output).comment == builder.comment)
    }

    @Test func handlesPrependedData() throws {
        let sandbox = try Sandbox()
        var builder = TestZipBuilder()
        builder.prefix = Data(repeating: 0x90, count: 1_234)
        builder.add("a.txt", "alpha")
        builder.add("__MACOSX/._a.txt", "fork")
        builder.add("b.txt", "beta")
        let archive = sandbox.path("sfx.zip")
        try builder.build().write(to: archive)

        let output = sandbox.path("out.zip")
        try ArchiveCleaner.clean(archive, to: output, rules: allRules)

        let layout = try ZipArchiveLayout.read(from: output)
        #expect(layout.offsetBias == 1_234)
        #expect(layout.entries.map(\.path) == ["a.txt", "b.txt"])
        #expect(try extract("b.txt", from: output) == "beta")
    }

    @Test func removingEverythingLeavesValidEmptyArchive() throws {
        let sandbox = try Sandbox()
        var builder = TestZipBuilder()
        builder.add(".DS_Store", "x")
        builder.add("__MACOSX/", "")
        let archive = sandbox.path("junk.zip")
        try builder.build().write(to: archive)

        let output = sandbox.path("out.zip")
        let result = try ArchiveCleaner.clean(archive, to: output, rules: allRules)

        #expect(result.keptEntryCount == 0)
        #expect(result.cleanedSize == 22)
        #expect(try ZipArchiveLayout.read(from: output).entries.isEmpty)
    }

    @Test func rejectsFilesThatAreNotArchives() throws {
        let sandbox = try Sandbox()
        let file = try sandbox.write(String(repeating: "not a zip ", count: 100), to: "fake.zip")

        #expect(throws: ZipureError.notAZipArchive) {
            try ArchiveCleaner.scan(file, rules: allRules)
        }
    }

    @Test func rejectsTruncatedArchives() throws {
        let sandbox = try Sandbox()
        let archive = try makeFinderArchive(in: sandbox)
        var data = try Data(contentsOf: archive)
        // Cut the file in the middle of the central directory, keeping the end record.
        let end = data.suffix(22)
        data = data.prefix(data.count / 2) + end
        try data.write(to: archive)

        #expect(throws: ZipureError.self) {
            try ArchiveCleaner.scan(archive, rules: allRules)
        }
    }

    @Test func refusesToOverwriteInput() throws {
        let sandbox = try Sandbox()
        let archive = try makeFinderArchive(in: sandbox)

        #expect(throws: ZipureError.sameInputAndOutput) {
            try ArchiveCleaner.clean(archive, to: archive, rules: allRules)
        }
    }

    @Test func reportsProgress() throws {
        let sandbox = try Sandbox()
        let archive = try makeFinderArchive(in: sandbox)
        let values = Mutex<[Double]>([])

        try ArchiveCleaner.clean(
            archive,
            to: sandbox.path("out.zip"),
            rules: allRules
        ) { value in
            values.withLock { $0.append(value) }
        }

        let reported = values.withLock { $0 }
        #expect(reported.first == 0)
        #expect(reported.last == 1)
        #expect(reported == reported.sorted())
    }
}
