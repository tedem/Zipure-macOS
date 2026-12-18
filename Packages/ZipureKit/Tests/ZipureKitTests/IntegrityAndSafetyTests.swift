//
//  IntegrityAndSafetyTests.swift
//  Zipure
//
//  Copyright © 2026 tedem. Licensed under the MIT License.
//
//  Covers the roadmap's test matrix: CRC verification, damaged and hostile archives,
//  encryption, special characters, path traversal, many files, and other tools.
//

import Foundation
import Testing

@testable import ZipureKit

struct IntegrityAndSafetyTests {
    // MARK: - CRC verification

    @Test func everyKeptEntryIsChecksumVerified() throws {
        let sandbox = try Sandbox()
        try sandbox.write(String(repeating: "deflate me ", count: 5_000), to: "docs/a.txt")
        try sandbox.write("short", to: "docs/b.txt")
        try sandbox.write("x", to: "docs/.DS_Store")
        let archive = sandbox.path("docs.zip")
        try run("/usr/bin/zip", ["-q", "-r", archive.path, "docs"], in: sandbox.url)

        let result = try ArchiveCleaner.clean(
            archive, to: sandbox.path("out.zip"), rules: CleanupRule.defaultRules)

        // Two files; the directory entry has no data.
        #expect(result.verification == VerificationSummary(checksumVerified: 2, byteCompared: 0))
    }

    @Test func damagedEntryDataIsReportedAndNothingIsKept() throws {
        let sandbox = try Sandbox()
        var builder = TestZipBuilder()
        builder.add("good.txt", "all fine here")
        builder.add("bad.txt", "this text will be damaged", method: 8)
        builder.add(".DS_Store", "x")
        var data = builder.build()
        // Flip a byte inside bad.txt's compressed data (just after its local header).
        let headerEnd = data.range(of: Data("bad.txt".utf8))!.upperBound
        data[headerEnd + 2] ^= 0xFF
        let archive = sandbox.path("damaged.zip")
        try data.write(to: archive)
        let hashBefore = try sha256(of: archive)

        #expect(throws: ZipureError.self) {
            try CleaningService.run(
                input: archive,
                destination: .folder(sandbox.url, suffix: "-cleaned"),
                rules: allRules
            )
        }

        #expect(
            try FileManager.default.contentsOfDirectory(atPath: sandbox.url.path) == ["damaged.zip"]
        )
        #expect(try sha256(of: archive) == hashBefore)
    }

    @Test func entriesThatExpandBeyondTheirDeclaredSizeAreRejected() throws {
        let sandbox = try Sandbox()
        var builder = TestZipBuilder()
        // A "compression bomb" in miniature: 1 MB of zeros that claims to be 10 bytes.
        builder.add(
            TestZipBuilder.Entry(
                name: Data("bomb.bin".utf8),
                contents: Data(repeating: 0, count: 1 << 20),
                method: 8,
                declaredSize: 10
            ))
        builder.add(".DS_Store", "x")
        let archive = sandbox.path("bomb.zip")
        try builder.build().write(to: archive)

        #expect(throws: ZipureError.self) {
            try ArchiveCleaner.clean(archive, to: sandbox.path("out.zip"), rules: allRules)
        }
    }

    @Test func unusualCompressionIsComparedByteForByte() throws {
        let sandbox = try Sandbox()
        var builder = TestZipBuilder()
        // Method 12 (bzip2) cannot be decoded here, so it is compared with the original.
        var entry = TestZipBuilder.Entry(name: Data("data.bz2".utf8), contents: Data("BZh9…".utf8))
        entry.method = 12
        builder.add(entry)
        builder.add(".DS_Store", "x")
        let archive = sandbox.path("bzip.zip")
        try builder.build().write(to: archive)

        let result = try ArchiveCleaner.clean(archive, to: sandbox.path("out.zip"), rules: allRules)

        #expect(result.verification == VerificationSummary(checksumVerified: 0, byteCompared: 1))
    }

    // MARK: - Encryption

    @Test func encryptedEntriesArePreservedAndVerified() throws {
        let sandbox = try Sandbox()
        try sandbox.write("top secret", to: "vault/secret.txt")
        try sandbox.write("x", to: "vault/.DS_Store")
        let archive = sandbox.path("vault.zip")
        try run(
            "/usr/bin/zip", ["-q", "-r", "-P", "hunter2", archive.path, "vault"], in: sandbox.url)

        let report = try ArchiveCleaner.scan(archive, rules: allRules)
        #expect(report.encryptedEntryCount == 2)

        let output = sandbox.path("out.zip")
        let result = try ArchiveCleaner.clean(archive, to: output, rules: allRules)

        #expect(result.verification.byteCompared == 1)
        #expect(try entryNames(of: output) == ["vault/", "vault/secret.txt"])
        let extracted = try run(
            "/usr/bin/unzip", ["-p", "-P", "hunter2", output.path, "vault/secret.txt"])
        #expect(extracted.output == "top secret")
    }

    // MARK: - Names and paths

    @Test func specialCharactersInNamesSurvive() throws {
        let sandbox = try Sandbox()
        var builder = TestZipBuilder()
        builder.add("Belgeler/Çalışma ğüşıöç 📦.txt", "unicode")
        builder.add("Belgeler/.DS_Store", "x")
        // A legacy name in code page 437: 0x81 is "ü".
        builder.add(
            TestZipBuilder.Entry(
                name: Data([0x4D, 0x81, 0x6C, 0x6C, 0x65, 0x72, 0x2E, 0x74, 0x78, 0x74]),
                contents: Data("cp437".utf8),
                isUTF8: false
            ))
        let archive = sandbox.path("names.zip")
        try builder.build().write(to: archive)

        let report = try ArchiveCleaner.scan(archive, rules: allRules)
        #expect(report.entries.map(\.path).contains("Belgeler/Çalışma ğüşıöç 📦.txt"))
        #expect(report.entries.map(\.path).contains("Müller.txt"))

        let output = sandbox.path("out.zip")
        try ArchiveCleaner.clean(archive, to: output, rules: allRules)
        #expect(try ZipArchiveLayout.read(from: output).entries.count == 2)
        #expect(try archiveIsValid(output))
    }

    @Test func pathTraversalEntriesAreFlaggedAndNeverExtracted() throws {
        let sandbox = try Sandbox()
        let parent = sandbox.path("inside")
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        var builder = TestZipBuilder()
        builder.add("../escaped.txt", "escape")
        builder.add("/absolute.txt", "absolute")
        builder.add("safe/file.txt", "safe")
        builder.add("safe/.DS_Store", "x")
        let archive = parent.appending(path: "hostile.zip")
        try builder.build().write(to: archive)

        let report = try ArchiveCleaner.scan(archive, rules: allRules)
        #expect(report.unsafePathCount == 2)

        let result = try CleaningService.run(
            input: archive,
            destination: .folder(parent, suffix: "-cleaned"),
            rules: allRules
        )

        // Zipure never extracts, so nothing can land outside the output folder.
        #expect(try FileManager.default.contentsOfDirectory(atPath: sandbox.url.path) == ["inside"])
        #expect(
            try FileManager.default.contentsOfDirectory(atPath: parent.path).sorted()
                == ["hostile-cleaned.zip", "hostile.zip"])
        #expect(result.keptEntryCount == 3)
    }

    // MARK: - Size

    @Test func archivesWithManyFilesUseZip64() throws {
        let sandbox = try Sandbox()
        var builder = TestZipBuilder()
        for index in 0..<70_000 {
            builder.add("files/\(index).txt")
        }
        builder.add("files/.DS_Store", "x")
        let archive = sandbox.path("many.zip")
        try builder.build().write(to: archive)

        let output = sandbox.path("out.zip")
        let result = try ArchiveCleaner.clean(archive, to: output, rules: allRules)

        #expect(result.keptEntryCount == 70_000)
        let layout = try ZipArchiveLayout.read(from: output)
        #expect(layout.usesZip64)
        #expect(layout.entries.count == 70_000)
        #expect(try archiveIsValid(output))
    }

    @Test func absurdEntryCountsAreRefused() throws {
        let sandbox = try Sandbox()
        var builder = TestZipBuilder()
        builder.zip64 = true
        builder.add("a.txt", "a")
        builder.declaredEntryCount = 50_000_000
        let archive = sandbox.path("absurd.zip")
        try builder.build().write(to: archive)

        #expect(throws: ZipureError.tooManyEntries) {
            try ArchiveCleaner.scan(archive, rules: allRules)
        }
    }

    // MARK: - Other tools

    @Test func finderCanOpenTheCleanedArchive() throws {
        let sandbox = try Sandbox()
        try sandbox.write("hello", to: "Project/readme.txt")
        try sandbox.write("x", to: "Project/.DS_Store")
        try run(
            "/usr/bin/xattr",
            ["-w", "com.tedem.test", "1", sandbox.path("Project/readme.txt").path])
        let archive = sandbox.path("Project.zip")
        try run(
            "/usr/bin/ditto",
            [
                "-c", "-k", "--sequesterRsrc", "--keepParent", sandbox.path("Project").path,
                archive.path,
            ]
        )

        let output = sandbox.path("out.zip")
        try ArchiveCleaner.clean(archive, to: output, rules: CleanupRule.defaultRules)

        let extracted = sandbox.path("extracted")
        #expect(try finderCanExtract(output, into: extracted))
        #expect(
            try String(contentsOf: extracted.appending(path: "Project/readme.txt"), encoding: .utf8)
                == "hello")
        #expect(!FileManager.default.fileExists(atPath: extracted.appending(path: "__MACOSX").path))
    }
}
