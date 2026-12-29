import AppKit
import CubeamCore
import ScreenCaptureKit
import SwiftUI
import UniformTypeIdentifiers

extension FeedbackModel {
    /// Why a picture was not taken.
    enum PictureTrouble { case unreadable, tooMany }
    /// Something that may be a picture, from wherever it comes.
    enum PictureSource: Sendable { case file(URL), data(Data), image(CGImage) }

    var hasRoom: Bool { pictures.count < FeedbackPicture.most && stage == .writing }

    /// A second one would be the same.
    var canShoot: Bool { hasRoom && before != nil && !pictures.contains { $0.id == ownWindow } }

    func add(_ sources: [PictureSource]) {
        guard stage == .writing, !sources.isEmpty else { return }
        pictureTrouble = nil
        Task {
            for source in sources {
                guard hasRoom else { pictureTrouble = .tooMany; return }
                // A photo from a camera takes a moment to draw anew.
                let made = await Task.detached(priority: .userInitiated) {
                    switch source {
                    case .file(let url): FeedbackPicture(file: url)
                    case .data(let data): FeedbackPicture(data: data)
                    case .image(let image): FeedbackPicture(image: image)
                    }
                }.value
                guard stage == .writing else { return }
                if made == nil { pictureTrouble = .unreadable } else if !hasRoom { pictureTrouble = .tooMany } else if let made { pictures.append(made) }
            }
        }
    }
    func remove(_ picture: FeedbackPicture) {
        guard stage == .writing else { return }
        pictures.removeAll { $0.id == picture.id }
        pictureTrouble = nil
    }

    func pick() {
        let panel = NSOpenPanel()
        (panel.canChooseDirectories, panel.canChooseFiles, panel.allowsMultipleSelection) = (false, true, true)
        panel.allowedContentTypes = [.image]
        panel.prompt = tr("Qöşiş")
        let done: (NSApplication.ModalResponse) -> Void = { [weak self] r in if r == .OK { self?.add(panel.urls.map { .file($0) }) } }
        if let window = NSApp.keyWindow { panel.beginSheetModal(for: window, completionHandler: done) } else { panel.begin(completionHandler: done) }
    }

    func shoot() {
        guard canShoot, let before else { return }
        pictureTrouble = nil
        Task {
            guard let made = await Task.detached(priority: .userInitiated, operation: { FeedbackPicture(image: before) }).value, canShoot else { return }
            ownWindow = made.id
            pictures.append(made)
        }
    }
    /// The one window, without whatever else is on the screen. macOS lets an app picture its own windows without the permission to record the screen.
    static func pictureOfWindow() async -> CGImage? {
        guard let window = NSApp.windows.first(where: { $0.canBecomeMain && $0.isVisible && $0.identifier?.rawValue.hasPrefix("main") == true }) else { return nil }
        let number = CGWindowID(window.windowNumber)
        guard let own = try? await SCShareableContent.currentProcess, let seen = own.windows.first(where: { $0.windowID == number }) else { return nil }
        let filter = SCContentFilter(desktopIndependentWindow: seen), how = SCStreamConfiguration()
        let scale = CGFloat(filter.pointPixelScale)
        (how.width, how.height) = (Int(filter.contentRect.width * scale), Int(filter.contentRect.height * scale))
        (how.showsCursor, how.includeChildWindows, how.ignoreShadowsSingleWindow) = (false, false, true)
        return try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: how)
    }
}

/// The pictures in the card, and the two ways to add one that need no dragging.
struct PictureRow: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let f = app.feedback
        if !f.pictures.isEmpty {
            HStack(spacing: 10) {
                ForEach(f.pictures) { p in PictureCell(picture: p) { withAnimation(.easeOut(duration: 0.2)) { f.remove(p) } } }
                // Three places, so that one picture is as big as three.
                ForEach(f.pictures.count..<max(f.pictures.count, FeedbackPicture.most), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 0) }
            }
            .padding(.horizontal, 16).padding(.bottom, 14)
        }
    }
}

struct PictureButtons: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let f = app.feedback
        HStack(spacing: 10) {
            Button { f.pick() } label: { Text(tr("Rasm qöşiş…")).frame(maxWidth: .infinity) }
                .help(tr("Rasmni bu oynaga taşlaş yoki nusxasini ⌘V bilan qöyiş ham mumkin"))
            Button { f.shoot() } label: { Text(tr("Cubeam oynasini rasmga oliş")).frame(maxWidth: .infinity) }
                .help(tr("Faqat Cubeam oynasi olinadi, ekrandagi boşqa narsalar tuşmaydi"))
                .disabled(!f.canShoot)
        }
        .buttonStyle(QuietButtonStyle())
        .disabled(!f.hasRoom)
    }
}

private struct PictureCell: View {
    let picture: FeedbackPicture
    let remove: () -> Void
    @State private var isBig = false
    @State private var hovering = false

    var body: some View {
        let image = NSImage(data: picture.jpeg) ?? NSImage()
        Button { isBig = true } label: {
            // Whole, never cut: a name at the edge would go unnoticed.
            Image(nsImage: image).resizable().scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .frame(maxWidth: .infinity).frame(height: 88)
                .padding(4)
                .background(.primary.opacity(hovering ? 0.09 : 0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(tr("Kattalaştiriş"))
        .accessibilityLabel(tr("Rasmni kattalaştiriş"))
        .popover(isPresented: $isBig, arrowEdge: .bottom) {
            let side = min(1, 720 / max(image.size.width, 1), 520 / max(image.size.height, 1))
            Image(nsImage: image).resizable().frame(width: image.size.width * side, height: image.size.height * side).padding(10)
        }
        .overlay(alignment: .topTrailing) {
            Button(action: remove) {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 20, height: 20)
                    .background(.black.opacity(0.62), in: Circle())
                    .overlay { Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1) }
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(6)
            .help(tr("Rasmni olib taşlaş"))
            .accessibilityLabel(tr("Rasmni olib taşlaş"))
        }
    }
}

/// Lies over the whole window and takes the pictures dropped on it or pasted into it. The mouse and every other drag pass through.
/// Without it the text field would take a dropped file and write its full path into the message, with the name of the person in it.
struct PictureCatcher: NSViewRepresentable {
    let isOpen: Bool
    @Binding var isOver: Bool
    let take: ([FeedbackModel.PictureSource]) -> Void

    func makeNSView(context: Context) -> Catcher { Catcher() }
    func updateNSView(_ view: Catcher, context: Context) { (view.isOpen, view.take, view.over) = (isOpen, take, { isOver = $0 }) }

    final class Catcher: NSView {
        var isOpen = false
        var take: ([FeedbackModel.PictureSource]) -> Void = { _ in }
        var over: (Bool) -> Void = { _ in }
        private var keys: Any?
        private static let raw: [NSPasteboard.PasteboardType] = [.png, .tiff, .init(UTType.jpeg.identifier), .init(UTType.heic.identifier)]

        override init(frame: NSRect) {
            super.init(frame: frame)
            registerForDraggedTypes([.fileURL] + Self.raw + NSFilePromiseReceiver.readableDraggedTypes.map { .init($0) })
        }
        required init?(coder: NSCoder) { nil }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let keys { NSEvent.removeMonitor(keys) }
            // The text field would only beep at a picture, and it is the one macOS asks.
            keys = window == nil ? nil : NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, event.window === window, event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command, event.keyCode == 9 || event.charactersIgnoringModifiers == "v" else { return event }
                return paste(from: .general) ? nil : event
            }
        }

        /// Words win when both are there: a table copied from a page carries its own picture as well.
        func paste(from board: NSPasteboard) -> Bool {
            let found = Self.sources(board)
            guard isOpen, !found.isEmpty else { return false }
            if case .data = found[0], !(board.string(forType: .string) ?? "").isEmpty { return false }
            take(found)
            return true
        }
        static func sources(_ board: NSPasteboard) -> [FeedbackModel.PictureSource] {
            let files = (board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
            if !files.isEmpty { return files.map { .file($0) } }
            return raw.lazy.compactMap { board.data(forType: $0) }.first.map { [.data($0)] } ?? []
        }

        override func draggingEntered(_ info: NSDraggingInfo) -> NSDragOperation { over(isOpen); return isOpen ? .copy : [] }
        override func draggingUpdated(_ info: NSDraggingInfo) -> NSDragOperation { isOpen ? .copy : [] }
        override func draggingExited(_ info: NSDraggingInfo?) { over(false) }
        override func draggingEnded(_ info: NSDraggingInfo) { over(false) }
        override func performDragOperation(_ info: NSDraggingInfo) -> Bool {
            guard isOpen else { return false }
            let found = Self.sources(info.draggingPasteboard)
            if !found.isEmpty { take(found); return true }
            // Photos, and the small picture macOS shows after a screenshot, promise a file and write it only now.
            let promises = (info.draggingPasteboard.readObjects(forClasses: [NSFilePromiseReceiver.self]) as? [NSFilePromiseReceiver]) ?? []
            guard !promises.isEmpty else { return false }
            for p in promises {
                let folder = FileManager.default.temporaryDirectory.appending(path: "cubeam-rasm-\(UUID().uuidString)")
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                p.receivePromisedFiles(atDestination: folder, options: [:], operationQueue: OperationQueue()) { @Sendable [weak self] url, error in
                    let data = error == nil ? try? Data(contentsOf: url) : nil
                    // This copy was written for the message alone.
                    try? FileManager.default.removeItem(at: folder)
                    Task { @MainActor in self?.take([.data(data ?? Data())]) }
                }
            }
            return true
        }
    }
}
