import AppKit
import SwiftUI

enum NavDirection { case up, down, confirm }

final class ActionTextField: NSTextField {
    var onCycleTab: ((Bool) -> Void)?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.keyCode == 48, event.modifierFlags.contains(.control), let onCycleTab {
            onCycleTab(event.modifierFlags.contains(.shift))
            return true
        }
        if event.modifierFlags.contains(.command) {
            switch event.charactersIgnoringModifiers {
            case "a":
                if NSApp.sendAction(#selector(NSText.selectAll(_:)), to: currentEditor() ?? self, from: self) { return true }
            case "c":
                if NSApp.sendAction(#selector(NSText.copy(_:)), to: currentEditor() ?? self, from: self) { return true }
            case "v":
                if NSApp.sendAction(#selector(NSText.paste(_:)), to: currentEditor() ?? self, from: self) { return true }
            case "x":
                if NSApp.sendAction(#selector(NSText.cut(_:)), to: currentEditor() ?? self, from: self) { return true }
            case "z":
                let action = event.modifierFlags.contains(.shift) ? Selector(("redo:")) : Selector(("undo:"))
                if NSApp.sendAction(action, to: currentEditor() ?? self, from: self) { return true }
            default:
                break
            }
        }
        return super.performKeyEquivalent(with: event)
    }
}

struct NavigableTextField: NSViewRepresentable {
    var placeholder: String
    @Binding var text: String
    @Binding var isFocused: Bool
    var onNavigate: (NavDirection) -> Void
    var onCycleTab: ((Bool) -> Void)? = nil

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> ActionTextField {
        let field = ActionTextField()
        field.isBordered = false
        field.isBezeled = false
        field.isEditable = true
        field.backgroundColor = .clear
        field.font = .systemFont(ofSize: 13)
        field.focusRingType = .none
        field.placeholderString = placeholder
        field.delegate = context.coordinator
        context.coordinator.field = field
        return field
    }

    func updateNSView(_ field: ActionTextField, context: Context) {
        context.coordinator.parent = self
        field.onCycleTab = onCycleTab
        if field.stringValue != text { field.stringValue = text }
        field.placeholderString = placeholder
        if isFocused {
            DispatchQueue.main.async {
                guard field.currentEditor() == nil else { return }
                field.window?.makeFirstResponder(field)
            }
        }
    }

    class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: NavigableTextField
        weak var field: NSTextField?

        init(_ parent: NavigableTextField) { self.parent = parent }

        func controlTextDidChange(_ obj: Notification) {
            guard let f = obj.object as? NSTextField else { return }
            parent.text = f.stringValue
        }

        func controlTextDidBeginEditing(_ obj: Notification) { parent.isFocused = true }
        func controlTextDidEndEditing(_ obj: Notification)   { parent.isFocused = false }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
            switch sel {
            case #selector(NSResponder.moveDown(_:)):    parent.onNavigate(.down);    return true
            case #selector(NSResponder.moveUp(_:)):      parent.onNavigate(.up);      return true
            case #selector(NSResponder.insertNewline(_:)): parent.onNavigate(.confirm); return true
            default: return false
            }
        }
    }
}
