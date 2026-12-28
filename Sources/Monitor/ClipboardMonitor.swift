import AppKit
import Foundation

class ClipboardMonitor {
    private let store: ClipboardStore
    private var timer: DispatchSourceTimer?
    private var lastChangeCount: Int = NSPasteboard.general.changeCount
    private let queue = DispatchQueue(label: "com.clipboardmanager.monitor", qos: .utility)

    /// Longest edge of the stored thumbnail, in pixels. Only used for the
    /// small row icon, so it never needs to be anywhere near the original.
    private static let thumbnailMaxDimension: CGFloat = 96

    private let ocrQueue = DispatchQueue(label: "com.clippy.ocr", qos: .utility)
    private var pendingOCR = Set<String>()
    var onHistoryChange: (() -> Void)?

    init(store: ClipboardStore) {
        self.store = store
    }

    func start() {
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: .milliseconds(500))
        t.setEventHandler { [weak self] in self?.poll() }
        t.resume()
        timer = t
    }

    func stop() {
        timer?.cancel()
        timer = nil
    }

    private func poll() {
        let pb = NSPasteboard.general
        let count = pb.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count

        guard let item = Self.capture(from: pb), pb.changeCount == count else { return }

        do {
            let id = try store.recordNewClip(item)
            onHistoryChange?()
            if item.type == .image { scheduleOCR(id: id, content: item.content) }
        } catch {
            print("[ClipboardMonitor] insert failed: \(error)")
        }
    }

    private func scheduleOCR(id: String, content: Data) {
        guard pendingOCR.count < 3, pendingOCR.insert(id).inserted else { return }
        ocrQueue.async { [weak self] in
            guard let self else { return }
            defer { self.queue.async { _ = self.pendingOCR.remove(id) } }
            guard let text = TextRecognitionService.recognizeText(from: content) else { return }
            do {
                try self.store.recordOCR(id: id, text: text)
                self.onHistoryChange?()
            } catch {
                print("[ClipboardMonitor] OCR update failed: \(error)")
            }
        }
    }

    static func capture(from pb: NSPasteboard) -> ClipboardItem? {
        guard !ClipboardPasteboardWriter.isSensitive(pb) else { return nil }

        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: options) as? [URL],
           let first = urls.first,
           let data = try? JSONEncoder().encode(urls.map(\.path)) {
            let preview = urls.count == 1 ? first.lastPathComponent : "\(first.lastPathComponent) +\(urls.count - 1)"
            return ClipboardItem(type: .file, content: data, preview: preview)
        }
        if let string = pb.string(forType: .string), !string.isEmpty {
            return ClipboardItem(type: .text, content: Data(string.utf8), preview: String(string.prefix(1000)))
        }
        if let image = NSImage(pasteboard: pb),
           let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]),
           png.count <= 50_000_000 {
            return ClipboardItem(
                type: .image,
                content: png,
                preview: "Image \(png.count / 1024)KB",
                thumbnail: makeThumbnail(from: rep, maxDimension: thumbnailMaxDimension)
            )
        }
        return nil
    }

    /// Downscale once at capture time so the UI never has to decode the
    /// full-resolution image just to draw a small row icon.
    ///
    /// Renders into an explicit pixel-sized `NSBitmapImageRep` rather than
    /// via `NSImage.lockFocus()`, which silently multiplies the target size
    /// by the screen's backing scale factor (2x on Retina) — that made
    /// thumbnails 4x the intended pixel area, sometimes larger than a
    /// well-compressed full-size source.
    private static func makeThumbnail(from rep: NSBitmapImageRep, maxDimension: CGFloat) -> Data? {
        let sourceSize = CGSize(width: rep.pixelsWide, height: rep.pixelsHigh)
        guard sourceSize.width > 0, sourceSize.height > 0 else { return nil }
        let scale = min(1, maxDimension / max(sourceSize.width, sourceSize.height))
        let targetWidth = max(1, Int((sourceSize.width * scale).rounded()))
        let targetHeight = max(1, Int((sourceSize.height * scale).rounded()))

        guard let targetRep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: targetWidth,
            pixelsHigh: targetHeight,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        guard let ctx = NSGraphicsContext(bitmapImageRep: targetRep) else { return nil }
        NSGraphicsContext.current = ctx
        ctx.imageInterpolation = .high
        rep.draw(in: NSRect(x: 0, y: 0, width: targetWidth, height: targetHeight))

        return targetRep.representation(using: .png, properties: [:])
    }
}
