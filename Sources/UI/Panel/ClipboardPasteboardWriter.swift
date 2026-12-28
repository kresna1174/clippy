import AppKit

enum ClipboardPasteboardWriter {
    static let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    static let transient = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    static func isSensitive(_ pasteboard: NSPasteboard) -> Bool {
        pasteboard.types?.contains(where: { $0 == concealed || $0 == transient }) == true
    }

    static func writeText(_ text: String, sensitive: Bool, to pasteboard: NSPasteboard = .general) -> Int? {
        let item = NSPasteboardItem()
        guard item.setString(text, forType: .string) else { return nil }
        if sensitive {
            guard item.setData(Data(), forType: concealed),
                  item.setData(Data(), forType: transient) else { return nil }
        }
        guard let count = writeObjects([item], to: pasteboard) else { return nil }
        if sensitive {
            DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
                guard pasteboard.changeCount == count else { return }
                pasteboard.clearContents()
            }
        }
        return count
    }

    static func write(_ item: ClipboardItemSummary, store: ClipboardStore, to pasteboard: NSPasteboard = .general) -> Int? {
        guard let content = try? store.fetchContent(id: item.id) else { return nil }
        switch item.type {
        case .text:
            guard let text = String(data: content, encoding: .utf8) else { return nil }
            return writeText(text, sensitive: false, to: pasteboard)
        case .image:
            let image = NSPasteboardItem()
            guard image.setData(content, forType: .png) else { return nil }
            return writeObjects([image], to: pasteboard)
        case .file:
            let paths = (try? JSONDecoder().decode([String].self, from: content))
                ?? String(data: content, encoding: .utf8).map { [$0] } ?? []
            guard !paths.isEmpty, paths.allSatisfy({ $0.hasPrefix("/") }) else { return nil }
            return writeObjects(paths.map { URL(fileURLWithPath: $0) as NSURL }, to: pasteboard)
        }
    }

    private static func writeObjects(_ objects: [NSPasteboardWriting], to pasteboard: NSPasteboard) -> Int? {
        let count = pasteboard.clearContents()
        guard pasteboard.writeObjects(objects), pasteboard.changeCount == count else { return nil }
        return count
    }
}
