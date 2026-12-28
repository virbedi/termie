import Foundation

/// Wraps one filesystem path so a shell treats it as a single argument.
public func shellQuotedPath(_ path: String) -> String {
    "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
}

/// Text to send when files are dropped on a terminal: quoted paths separated by spaces, with no newline.
public func shellDropText(paths: [String]) -> String {
    paths.filter { !$0.isEmpty }.map(shellQuotedPath).joined(separator: " ")
}

/// Directory where Termie stores dropped screenshot / image payloads.
public func shellDropDirectory(
    temporaryDirectory: URL = FileManager.default.temporaryDirectory,
    fileManager: FileManager = .default
) -> URL {
    let directory = temporaryDirectory.appendingPathComponent("Termie", isDirectory: true)
    try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
}

/// Unique file URL under the Termie drop directory for an image payload.
public func shellDropImageURL(
    fileExtension: String,
    now: Date = Date(),
    temporaryDirectory: URL = FileManager.default.temporaryDirectory,
    fileManager: FileManager = .default
) -> URL {
    let stamp = ISO8601DateFormatter().string(from: now).replacingOccurrences(of: ":", with: ".")
    let name = "Screenshot \(stamp).\(fileExtension)"
    return shellDropDirectory(temporaryDirectory: temporaryDirectory, fileManager: fileManager)
        .appendingPathComponent(name)
}

/// Pasteboard type strings that mean a terminal can accept the drag as a path insert.
/// Check these during `draggingEntered` / `draggingUpdated` without reading pasteboard data —
/// reading file promises early breaks screenshot thumbnail drops.
public func shellDropPasteboardTypesAcceptable(_ types: [String]) -> Bool {
    let set = Set(types)
    if set.contains("public.file-url") || set.contains("NSFilenamesPboardType") {
        return true
    }
    if set.contains("public.png")
        || set.contains("public.tiff")
        || set.contains("public.jpeg")
        || set.contains("public.image") {
        return true
    }
    // File promises (screenshot floating thumbnail, Photos, etc.)
    if set.contains("com.apple.pasteboard.promised-file-url")
        || set.contains("com.apple.pasteboard.promised-file-content-type")
        || set.contains("com.apple.NSFilePromiseItemToPasteboard") {
        return true
    }
    return types.contains { $0.hasPrefix("com.apple.pasteboard.promised-") }
}
