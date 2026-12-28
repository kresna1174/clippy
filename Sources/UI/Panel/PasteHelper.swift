import AppKit

func showClippyError(_ message: String) {
    let alert = NSAlert()
    alert.messageText = message
    alert.addButton(withTitle: "OK")
    if let window = NSApp.keyWindow {
        alert.beginSheetModal(for: window)
    } else {
        NSApp.activate()
        alert.runModal()
    }
}

func simulatePaste(into app: NSRunningApplication?, changeCount: Int) {
    guard let app, !app.isTerminated, app.processIdentifier != NSRunningApplication.current.processIdentifier,
          AXIsProcessTrusted() else {
        showClippyError("Auto-paste is unavailable. Use ⌘V in the destination app to paste manually.")
        return
    }
    NSApp.yieldActivation(to: app)
    app.activate()
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier,
              NSPasteboard.general.changeCount == changeCount else {
            showClippyError("Paste canceled because the active app or clipboard changed.")
            return
        }
        let src = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(keyboardEventSource: src, virtualKey: 9, keyDown: true)
        let up = CGEvent(keyboardEventSource: src, virtualKey: 9, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.postToPid(app.processIdentifier)
        up?.postToPid(app.processIdentifier)
    }
}
