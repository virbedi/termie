import AppKit
import SwiftTerm
import TermieCore
import UniformTypeIdentifiers

final class TermieTerminalView: LocalProcessTerminalView {
    /// Starting size so the login shell can boot before SwiftUI finishes layout.
    static let startupSize = CGSize(width: 640, height: 400)
    /// SwiftUI briefly applies a zero or tiny frame while a tile is added, removed, or parked.
    static let minimumUsableSide: CGFloat = 24

    var onFocus: (() -> Void)?
    /// Fired when the view has a usable size so a shell that is already running can take focus.
    var onUsableSize: (() -> Void)?
    /// While parked off the grid, ignore the zero frame SwiftUI applies as the tile is removed.
    var suppressTinyFrames = false
    /// Last theme pushed from SwiftUI so updates can skip a full palette reinstall.
    var appliedTheme: ShellTheme?
    /// True while a file / image drag is hovering this terminal (for tile chrome).
    var onFileDropTargeted: ((Bool) -> Void)?

    var hasUsableSize: Bool {
        bounds.width >= Self.minimumUsableSide && bounds.height >= Self.minimumUsableSide
    }

    /// Last size reported through `onUsableSize`, so layout passes do not steal focus.
    private var lastUsableSize = CGSize.zero

    init(font: NSFont) {
        let options = TerminalOptions(scrollback: 10_000)
        super.init(
            frame: CGRect(origin: .zero, size: Self.startupSize),
            font: font,
            options: options
        )
        bellStyle = .visual
        allowMouseReporting = true
        registerForDraggedTypes(Self.dropTypes)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        bellStyle = .visual
        allowMouseReporting = true
        registerForDraggedTypes(Self.dropTypes)
    }

    override func setFrameSize(_ newSize: NSSize) {
        // A transient tiny frame would shrink the PTY to a handful of columns and
        // stall the prompt while the shell reflows. Keep the last usable size.
        if newSize.width < Self.minimumUsableSide || newSize.height < Self.minimumUsableSide {
            return
        }
        super.setFrameSize(newSize)
        noteUsableSize()
    }

    override func layout() {
        super.layout()
        noteUsableSize()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // SwiftUI hosting can rebuild the chain; keep drop registration alive.
        registerForDraggedTypes(Self.dropTypes)
        guard window != nil, hasUsableSize else { return }
        lastUsableSize = bounds.size
        onUsableSize?()
    }

    private func noteUsableSize() {
        guard hasUsableSize else { return }
        let size = bounds.size
        guard size != lastUsableSize else { return }
        lastUsableSize = size
        onUsableSize?()
    }

    override func mouseDown(with event: NSEvent) {
        onFocus?()
        super.mouseDown(with: event)
    }

    // MARK: - Drag destination (native Terminal-style path insert)

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        // Only inspect type identifiers here — reading file promises early breaks screenshot drops.
        let allowed = acceptsDropTypes(sender.draggingPasteboard)
        onFileDropTargeted?(allowed)
        return allowed ? .copy : []
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        acceptsDropTypes(sender.draggingPasteboard) ? .copy : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        onFileDropTargeted?(false)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        acceptsDropTypes(sender.draggingPasteboard)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        onFileDropTargeted?(false)
        let pasteboard = sender.draggingPasteboard
        if let paths = filePaths(from: pasteboard) {
            insertDroppedPaths(paths)
            return true
        }
        if let receivers = pasteboard.readObjects(forClasses: [NSFilePromiseReceiver.self], options: nil) as? [NSFilePromiseReceiver],
           !receivers.isEmpty {
            let destination = shellDropDirectory()
            let inserted = DropInsertion()
            for receiver in receivers {
                receiver.receivePromisedFiles(atDestination: destination, options: [:], operationQueue: .main) { [weak self] url, error in
                    guard let self, error == nil else { return }
                    // Promised files may land with a temporary name; keep the path as delivered.
                    let durable = Self.persistPromisedFileIfNeeded(url)
                    let quoted = shellDropText(paths: [durable.path])
                    guard !quoted.isEmpty else { return }
                    let text = inserted.needsSeparator ? " \(quoted)" : quoted
                    inserted.needsSeparator = true
                    self.insertDroppedText(text)
                }
            }
            return true
        }
        if let path = writeDroppedImage(from: pasteboard) {
            insertDroppedPaths([path])
            return true
        }
        return false
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) {
        onFileDropTargeted?(false)
    }

    // MARK: - Paste: clipboard screenshots become a path (agent-friendly)

    override func paste(_ sender: Any) {
        if let path = writeDroppedImage(from: NSPasteboard.general) {
            insertDroppedPaths([path])
            return
        }
        super.paste(sender)
    }

    // MARK: - Insertion

    func insertDroppedPaths(_ paths: [String]) {
        insertDroppedText(shellDropText(paths: paths))
    }

    func insertDroppedText(_ text: String) {
        guard !text.isEmpty else { return }
        onFocus?()
        window?.makeFirstResponder(self)
        insertText(text, replacementRange: NSRange(location: 0, length: 0))
    }

    // MARK: - Pasteboard helpers

    private func acceptsDropTypes(_ pasteboard: NSPasteboard) -> Bool {
        let types = (pasteboard.types ?? []).map(\.rawValue)
        return shellDropPasteboardTypesAcceptable(types)
    }

    private func filePaths(from pasteboard: NSPasteboard) -> [String]? {
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [
            .urlReadingFileURLsOnly: true
        ]) as? [URL] {
            let paths = urls.map(\.path).filter { !$0.isEmpty }
            if !paths.isEmpty { return paths }
        }
        // Legacy Finder drags.
        if let names = pasteboard.propertyList(forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")) as? [String] {
            let paths = names.filter { !$0.isEmpty }
            if !paths.isEmpty { return paths }
        }
        return nil
    }

    private func writeDroppedImage(from pasteboard: NSPasteboard) -> String? {
        guard let image = droppedImage(from: pasteboard) else { return nil }
        let url = shellDropImageURL(fileExtension: image.fileExtension)
        do {
            try image.data.write(to: url, options: .atomic)
            return url.path
        } catch {
            return nil
        }
    }

    private func droppedImage(from pasteboard: NSPasteboard) -> (data: Data, fileExtension: String)? {
        if let png = pasteboard.data(forType: .png) { return (png, "png") }
        if let jpeg = pasteboard.data(forType: NSPasteboard.PasteboardType(UTType.jpeg.identifier)) {
            return (jpeg, "jpg")
        }
        if let tiff = pasteboard.data(forType: .tiff),
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            return (png, "png")
        }
        // Some apps put an NSImage object on the pasteboard without raw PNG/TIFF types listed alone.
        if let images = pasteboard.readObjects(forClasses: [NSImage.self], options: nil) as? [NSImage],
           let image = images.first,
           let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            return (png, "png")
        }
        return nil
    }

    /// Copy a promised file into Termie's drop directory when it arrived elsewhere.
    private static func persistPromisedFileIfNeeded(_ url: URL) -> URL {
        let dropDir = shellDropDirectory()
        if url.deletingLastPathComponent() == dropDir { return url }
        let destination = dropDir.appendingPathComponent(url.lastPathComponent)
        let unique = uniqueURL(destination)
        do {
            try FileManager.default.copyItem(at: url, to: unique)
            return unique
        } catch {
            return url
        }
    }

    private static func uniqueURL(_ url: URL) -> URL {
        guard FileManager.default.fileExists(atPath: url.path) else { return url }
        let stem = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        var index = 2
        while true {
            let name = ext.isEmpty ? "\(stem)-\(index)" : "\(stem)-\(index).\(ext)"
            let candidate = url.deletingLastPathComponent().appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
            index += 1
        }
    }

    private static var dropTypes: [NSPasteboard.PasteboardType] {
        var types: [NSPasteboard.PasteboardType] = [
            .fileURL,
            .png,
            .tiff,
            NSPasteboard.PasteboardType(UTType.jpeg.identifier),
            NSPasteboard.PasteboardType(UTType.image.identifier),
            NSPasteboard.PasteboardType("NSFilenamesPboardType")
        ]
        types += NSFilePromiseReceiver.readableDraggedTypes.map { NSPasteboard.PasteboardType($0) }
        return types
    }
}

private final class DropInsertion {
    var needsSeparator = false
}
