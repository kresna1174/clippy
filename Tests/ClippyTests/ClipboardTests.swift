import AppKit
import Testing
@testable import Clippy

@MainActor
struct ClipboardTests {
    @Test func testSensitiveTextIsNeverCaptured() throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let count = try #require(ClipboardPasteboardWriter.writeText("dummy secret", sensitive: true, to: pasteboard))
        #expect(count == pasteboard.changeCount)
        #expect(pasteboard.string(forType: .string) == "dummy secret")
        #expect(ClipboardMonitor.capture(from: pasteboard) == nil)
        #expect(ClipboardPasteboardWriter.writeText("regular text", sensitive: false, to: pasteboard) != nil)
        #expect(ClipboardMonitor.capture(from: pasteboard)?.preview == "regular text")
    }

    @Test func testFileRoundTripAndLegacyPath() throws {
        try withStore { store in
            let pasteboard = NSPasteboard.withUniqueName()
            defer { pasteboard.releaseGlobally() }
            let paths = ["/tmp/Invoice #1.pdf", "/tmp/日本語.txt"]
            pasteboard.clearContents()
            #expect(pasteboard.writeObjects(paths.map { URL(fileURLWithPath: $0) as NSURL }))
            let item = try #require(ClipboardMonitor.capture(from: pasteboard))
            #expect(item.type == .file)
            try store.recordNewClip(item)
            let summary = try #require(store.fetchAllSummaries().first)
            #expect(ClipboardPasteboardWriter.write(summary, store: store, to: pasteboard) != nil)
            #expect((pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL])?.map(\.path) == paths)

            try store.clearAll()
            try store.recordNewClip(ClipboardItem(type: .file, content: Data(paths[0].utf8), preview: "Legacy"))
            let legacy = try #require(store.fetchAllSummaries().first)
            #expect(ClipboardPasteboardWriter.write(legacy, store: store, to: pasteboard) != nil)
            #expect((pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL])?.first?.path == paths[0])
            try store.delete(id: legacy.id)
            #expect(ClipboardPasteboardWriter.write(legacy, store: store, to: pasteboard) == nil)
            #expect((pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL])?.first?.path == paths[0])
        }
    }

    @Test func testNewLimitsPruneAndKeepPinnedItems() throws {
        try withStore { store in
            var pinned = ClipboardItem(type: .text, content: Data("keep".utf8), preview: "keep")
            pinned.isPinned = true
            try store.recordNewClip(pinned)
            try store.recordNewClip(ClipboardItem(type: .text, content: Data("discard".utf8), preview: "discard"))
            try store.updateLimits(sizeLimitBytes: 4)
            #expect(try store.fetchAllSummaries().map(\.id) == [pinned.id])
            #expect(try store.totalSizeBytes() == 4)
        }
    }

    @Test func testOCRUpdatesTheDeduplicatedRowAndSurvivesRecopy() throws {
        try withStore { store in
            let content = Data([1, 2, 3])
            let first = ClipboardItem(type: .image, content: content, preview: "Image")
            try store.recordNewClip(first)
            try store.togglePin(id: first.id)
            let duplicate = ClipboardItem(type: .image, content: content, preview: "Image")
            let id = try store.recordNewClip(duplicate)
            #expect(id == first.id)
            try store.recordOCR(id: id, text: "Recognized text")
            try store.recordNewClip(duplicate)
            let rows = try store.fetchAllSummaries()
            #expect(rows.count == 1)
            #expect(rows.first?.extractedText == "Recognized text")
            #expect(rows.first?.isPinned == true)
        }
    }

    @Test func testPasswordListLoadsMetadataWithoutDecrypting() throws {
        try withStore { store in
            let passwords = try PasswordStore(db: store.db)
            let record = PasswordRecord(
                id: "test-account",
                title: "Synthetic account",
                username: "tester",
                encryptedPassword: Data([0]),
                createdAt: 1,
                updatedAt: 1
            )
            try store.db.write { db in try record.insert(db) }
            let account = try #require(passwords.fetchAll().first)
            #expect(account.title == "Synthetic account")
            #expect(account.password.isEmpty)
        }
    }

    private func withStore(_ body: (ClipboardStore) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(ClipboardStore(databaseURL: directory.appendingPathComponent("tests.sqlite")))
    }
}
