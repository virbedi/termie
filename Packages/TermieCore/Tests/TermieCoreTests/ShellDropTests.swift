import Foundation
import Testing
@testable import TermieCore

@Test func aPlainPathIsSingleQuoted() {
    #expect(shellDropText(paths: ["/tmp/shot.png"]) == "'/tmp/shot.png'")
}

@Test func spacesAndQuotesStayOneArgument() {
    #expect(shellQuotedPath("/Users/me/My File.txt") == "'/Users/me/My File.txt'")
    #expect(shellQuotedPath("/tmp/it's.png") == "'/tmp/it'\\''s.png'")
}

@Test func severalDroppedPathsAreSeparatedBySpaces() {
    let text = shellDropText(paths: ["/a/b", "/c d"])
    #expect(text == "'/a/b' '/c d'")
}

@Test func emptyPathsAreLeftOut() {
    #expect(shellDropText(paths: ["", "/tmp/a"]) == "'/tmp/a'")
    #expect(shellDropText(paths: []) == "")
}

@Test func dropDirectoryLivesUnderTemporaryTermie() throws {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("TermieDropTests-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: root) }

    let directory = shellDropDirectory(temporaryDirectory: root)
    #expect(directory.lastPathComponent == "Termie")
    #expect(FileManager.default.fileExists(atPath: directory.path))
}

@Test func dropImageURLUsesScreenshotStamp() {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("TermieDropTests-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: root) }

    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 19, minute: 43, second: 0))!

    let url = shellDropImageURL(fileExtension: "png", now: now, temporaryDirectory: root)
    #expect(url.pathExtension == "png")
    #expect(url.lastPathComponent.hasPrefix("Screenshot "))
    #expect(url.lastPathComponent.contains("2026-12-06"))
    #expect(url.deletingLastPathComponent().lastPathComponent == "Termie")
}

@Test func pasteboardTypesAcceptFilesImagesAndPromises() {
    #expect(shellDropPasteboardTypesAcceptable(["public.file-url"]))
    #expect(shellDropPasteboardTypesAcceptable(["NSFilenamesPboardType"]))
    #expect(shellDropPasteboardTypesAcceptable(["public.png"]))
    #expect(shellDropPasteboardTypesAcceptable(["public.tiff"]))
    #expect(shellDropPasteboardTypesAcceptable(["public.jpeg"]))
    #expect(shellDropPasteboardTypesAcceptable(["com.apple.pasteboard.promised-file-url"]))
    #expect(shellDropPasteboardTypesAcceptable(["com.apple.pasteboard.promised-file-content-type"]))
    #expect(!shellDropPasteboardTypesAcceptable(["public.utf8-plain-text"]))
    #expect(!shellDropPasteboardTypesAcceptable([]))
}
