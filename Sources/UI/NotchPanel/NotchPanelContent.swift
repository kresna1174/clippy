// Sources/UI/NotchPanel/NotchPanelContent.swift
import SwiftUI

// MARK: - Panel Tab

enum PanelTab: CaseIterable {
    case clipboard
    case ocr
    case shortcuts
    case passwords
    case tunnels
}

// MARK: - PanelViewModel

class PanelViewModel: ObservableObject {
    @Published var items: [ClipboardItemSummary] = []
    let store: ClipboardStore

    init(store: ClipboardStore) { self.store = store }

    func reload() {
        do { items = try store.fetchAllSummaries() }
        catch { showClippyError("Could not load clipboard history.") }
    }
}

// MARK: - NotchPanelContent

struct NotchPanelContent: View {
    @ObservedObject var viewModel: PanelViewModel
    @ObservedObject var shortcutsViewModel: ShortcutsViewModel
    @ObservedObject var passwordsViewModel: PasswordsViewModel
    @ObservedObject var tunnelsViewModel: SSHTunnelsViewModel
    let onSelect: (ClipboardItemSummary, Bool) -> Void
    var onSelectText: ((String, Bool) -> Void)? = nil
    var onSelectSensitiveText: ((String, Bool) -> Void)? = nil
    let onPin: (ClipboardItemSummary) -> Void
    let onDelete: (ClipboardItemSummary) -> Void
    let onClearUnpinned: () -> Void
    let onClearAll: () -> Void
    let onSettings: () -> Void
    let onRunShortcut: (ShortcutItem) -> Void
    var isFloating: Bool = false

    @State private var searchQuery = ""
    @State private var isVisible = false
    @State private var selectedIndex: Int? = nil
    @State private var activeTab: PanelTab = .clipboard
    @State private var searchFocused: Bool = false
    @State private var showClearConfirm = false

    // Shared across all instances (Fuse itself is stateless config) instead
    // of re-constructed every time this View struct is re-created by SwiftUI.
    private static let searcher = FuzzySearcher()

    private var displayedItems: [ClipboardItemSummary] {
        Self.searcher.search(query: searchQuery, in: viewModel.items)
    }

    private var displayedPasswords: [PasswordItem] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return passwordsViewModel.passwords }
        return passwordsViewModel.passwords.filter { item in
            item.title.localizedCaseInsensitiveContains(q) ||
            item.username.localizedCaseInsensitiveContains(q) ||
            (item.url?.localizedCaseInsensitiveContains(q) ?? false) ||
            (item.notes?.localizedCaseInsensitiveContains(q) ?? false) ||
            item.category.rawValue.localizedCaseInsensitiveContains(q)
        }
    }

    private var effectiveSelectedIndex: Int? {
        if let selectedIndex { return selectedIndex }
        if activeTab == .passwords {
            return searchQuery.isEmpty ? nil : (displayedPasswords.isEmpty ? nil : 0)
        }
        return searchQuery.isEmpty ? nil : (displayedItems.isEmpty ? nil : 0)
    }

    private var notchHeight: CGFloat { NSScreen.main?.safeAreaInsets.top ?? 26 }
    private let shadowPad: CGFloat = NotchWindow.shadowPad

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            if !isFloating {
                Color.clear.frame(height: notchHeight)
            }

            VStack(spacing: 0) {
                panelHeader

                Divider().opacity(0.4)

                // ── Content area ──
                if activeTab == .clipboard {
                    clipboardContent
                } else if activeTab == .ocr {
                    ocrContent
                } else if activeTab == .shortcuts {
                    shortcutsContent
                } else if activeTab == .passwords {
                    passwordsContent
                } else {
                    tunnelsContent
                }
            }
            .background(VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow))
            .clipShape(
                isFloating
                    ? AnyShape(RoundedRectangle(cornerRadius: 20))
                    : AnyShape(UnevenRoundedRectangle(
                        topLeadingRadius: 0,
                        bottomLeadingRadius: 20,
                        bottomTrailingRadius: 20,
                        topTrailingRadius: 0
                      ))
            )
            .overlay(
                Group {
                    if isFloating {
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
                    } else {
                        UnevenRoundedRectangle(
                            topLeadingRadius: 0,
                            bottomLeadingRadius: 20,
                            bottomTrailingRadius: 20,
                            topTrailingRadius: 0
                        )
                        .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
                    }
                }
            )
            .padding(.horizontal, shadowPad)
            .padding(.bottom, shadowPad)
            .opacity(isVisible ? 1 : 0)
            .scaleEffect(isVisible ? 1 : 0.96, anchor: .top)
        }
        .focusable()
        .onKeyPress(phases: .down) { press in
            handleKeyPress(press)
        }
        .onAppear {
            viewModel.reload()
            shortcutsViewModel.reload()
            passwordsViewModel.reload()
            tunnelsViewModel.reload()
            if viewModel.items.max(by: { $0.createdAt < $1.createdAt })?.type == .image {
                activeTab = .ocr
            }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) { isVisible = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { searchFocused = true }
        }
        .onDisappear { isVisible = false }
        .onChange(of: searchQuery) { selectedIndex = nil }
        .onChange(of: viewModel.items.map(\.id)) { selectedIndex = nil }
        .onChange(of: passwordsViewModel.passwords.map(\.id)) { selectedIndex = nil }
        .onChange(of: activeTab) {
            searchQuery = ""
            selectedIndex = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { searchFocused = true }
        }
        .confirmationDialog("Clear clipboard history?", isPresented: $showClearConfirm) {
            Button("Clear All Unpinned", role: .destructive) {
                onClearUnpinned()
            }
            Button("Clear All (Including Pinned)", role: .destructive) {
                onClearAll()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Select an option to clear clipboard history:")
        }
    }

    private var panelHeader: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                // Tab switcher pills
                HStack(spacing: 2) {
                    tabButton(title: "Clipboard", icon: "doc.on.clipboard",  tab: .clipboard)
                    tabButton(title: "OCR",       icon: "text.viewfinder",   tab: .ocr)
                    tabButton(title: "Shortcuts", icon: "bolt.fill",         tab: .shortcuts)
                    tabButton(title: "Passwords", icon: "key.fill",          tab: .passwords)
                    tabButton(title: "SSH",       icon: "network",           tab: .tunnels)
                }
                .padding(3)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 8))

                Spacer()

            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 6)

            // Search bar (shared, label adapts to active tab)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .font(.system(size: 12))
                searchField
                    .frame(height: 18)

                resultCount
                panelActions
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
    }

    private var resultCount: some View {
        Text(resultCountLabel)
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }

    private var resultCountLabel: String {
        switch activeTab {
        case .clipboard: return "\(viewModel.items.count) items"
        case .ocr: return "\(viewModel.items.filter { $0.type == .image }.count) images"
        case .shortcuts: return "\(shortcutsViewModel.shortcuts.count) shortcuts"
        case .passwords: return "\(passwordsViewModel.passwords.count) accounts"
        case .tunnels:
            let active = tunnelsViewModel.activeCount
            return active > 0 ? "\(active) active" : "\(tunnelsViewModel.tunnels.count) tunnels"
        }
    }

    private var panelActions: some View {
        HStack(spacing: 8) {
            if (activeTab == .clipboard || activeTab == .ocr) && !viewModel.items.isEmpty {
                Button { showClearConfirm = true } label: {
                    Image(systemName: "trash")
                }
                .help("Clear history")
                .accessibilityLabel("Clear history")
            }
            Button(action: onSettings) {
                Image(systemName: "gear")
            }
            .help("Settings")
            .accessibilityLabel("Settings")
        }
        .buttonStyle(.plain)
        .font(.system(size: 13))
        .foregroundStyle(.secondary)
    }

    // MARK: - Tab Button

    @ViewBuilder
    private func tabButton(title: String, icon: String, tab: PanelTab) -> some View {
        let isActive = activeTab == tab
        Button(action: {
            withAnimation(.easeInOut(duration: 0.18)) { activeTab = tab }
        }) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .medium))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(isActive ? Color.white.opacity(0.15) : Color.clear)
            .foregroundColor(isActive ? .primary : .secondary)
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    // MARK: - Clipboard Tab

    @ViewBuilder
    private var clipboardContent: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(displayedItems.enumerated()), id: \.element.id) { idx, item in
                        ClipboardItemRow(
                            item: item,
                            isSelected: effectiveSelectedIndex == idx,
                            onSelect: onSelect,
                            onPin: onPin,
                            onDelete: onDelete
                        )
                        .id(idx)
                        Divider().opacity(0.25)
                    }
                }
            }
            .onChange(of: selectedIndex) { _, idx in
                if let idx { withAnimation { proxy.scrollTo(idx, anchor: .center) } }
            }
        }
    }

    // MARK: - OCR Tab

    @ViewBuilder
    private var ocrContent: some View {
        OCRTabContent(
            viewModel: viewModel,
            searchQuery: searchQuery,
            onSelectText: { text, paste in
                onSelectText?(text, paste)
            },
            onDelete: onDelete
        )
    }

    // MARK: - Shortcuts Tab

    @ViewBuilder
    private var shortcutsContent: some View {
        ShortcutsPanel(
            viewModel: shortcutsViewModel,
            searchQuery: $searchQuery,
            onRun: onRunShortcut
        )
    }

    // MARK: - Passwords Tab

    @ViewBuilder
    private var passwordsContent: some View {
        PasswordsPanel(
            viewModel: passwordsViewModel,
            searchQuery: $searchQuery,
            selectedIndex: effectiveSelectedIndex,
            onSelect: { item, paste in
                selectPassword(item, paste: paste)
            },
            onSelectSensitiveText: { text, paste in
                onSelectSensitiveText?(text, paste)
            },
            onSelectText: { text, paste in
                onSelectText?(text, paste)
            }
        )
    }

    private func selectPassword(_ item: PasswordItem, paste: Bool) {
        guard let password = passwordsViewModel.password(for: item) else { return }
        onSelectSensitiveText?(password, paste)
    }

    // MARK: - Tunnels Tab

    @ViewBuilder
    private var tunnelsContent: some View {
        SSHTunnelsPanel(
            viewModel: tunnelsViewModel,
            searchQuery: $searchQuery
        )
    }

    // MARK: - Search Field

    private var searchPlaceholder: String {
        switch activeTab {
        case .clipboard: return "Search clipboard…"
        case .ocr: return "Search image text…"
        case .shortcuts: return "Search shortcuts…"
        case .passwords: return "Search passwords…"
        case .tunnels: return "Search SSH tunnels…"
        }
    }

    private var searchField: some View {
        NavigableTextField(
            placeholder: searchPlaceholder,
            text: $searchQuery,
            isFocused: $searchFocused,
            onNavigate: handleSearchNav,
            onCycleTab: cycleTab
        )
    }

    private func handleSearchNav(_ dir: NavDirection) {
        guard activeTab == .clipboard || activeTab == .passwords else { return }
        let count = activeTab == .clipboard ? displayedItems.count : displayedPasswords.count
        switch dir {
        case .down:
            guard count > 0 else { return }
            let current = selectedIndex ?? (searchQuery.isEmpty ? -1 : 0)
            selectedIndex = min(current + 1, count - 1)
        case .up:
            guard count > 0 else { return }
            let current = selectedIndex ?? (searchQuery.isEmpty ? 0 : 0)
            let next = current - 1
            selectedIndex = next < 0 ? nil : next
        case .confirm:
            let idx = effectiveSelectedIndex ?? 0
            guard idx < count else { return }
            if activeTab == .clipboard {
                onSelect(displayedItems[idx], true)
            } else if activeTab == .passwords {
                selectPassword(displayedPasswords[idx], paste: true)
            }
        }
    }

    // MARK: - Keyboard handling

    private func cycleTab(backward: Bool) {
        let tabs = PanelTab.allCases
        guard let index = tabs.firstIndex(of: activeTab) else { return }
        let offset = backward ? -1 : 1
        activeTab = tabs[(index + offset + tabs.count) % tabs.count]
    }

    private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .tab, press.modifiers.contains(.control) {
            cycleTab(backward: press.modifiers.contains(.shift))
            return .handled
        }
        if activeTab == .passwords {
            let count = displayedPasswords.count

            if press.modifiers.contains(.command) {
                let char = press.characters.lowercased()
                if char == "c" {
                    let idx = effectiveSelectedIndex ?? 0
                    guard idx < count else { return .ignored }
                    let item = displayedPasswords[idx]
                    if press.modifiers.contains(.shift) {
                        onSelectText?(item.username, false)
                    } else {
                        selectPassword(item, paste: false)
                    }
                    return .handled
                } else if char == "v" {
                    searchFocused = true
                    if let pbString = NSPasteboard.general.string(forType: .string) {
                        searchQuery = pbString
                    }
                    return .handled
                } else if char == "a" {
                    searchFocused = true
                    return .handled
                }
            }

            switch press.key {
            case .downArrow:
                guard count > 0 else { return .handled }
                searchFocused = false
                let current = selectedIndex ?? (searchQuery.isEmpty ? -1 : 0)
                selectedIndex = min(current + 1, count - 1)
                return .handled
            case .upArrow:
                searchFocused = false
                let current = selectedIndex ?? (searchQuery.isEmpty ? 0 : 0)
                let next = current - 1
                if next < 0 { selectedIndex = nil; searchFocused = true }
                else { selectedIndex = next }
                return .handled
            case .return:
                let idx = effectiveSelectedIndex ?? 0
                guard idx < count else { return .ignored }
                let item = displayedPasswords[idx]
                let paste = !press.modifiers.contains(.command)
                selectPassword(item, paste: paste)
                return .handled
            case .tab:
                searchFocused.toggle()
                return .handled
            case .delete, .deleteForward:
                if !searchFocused, let idx = effectiveSelectedIndex, idx < count {
                    let item = displayedPasswords[idx]
                    passwordsViewModel.confirmDelete(item)
                    return .handled
                }
                return .ignored
            default:
                if !searchFocused && !press.characters.isEmpty &&
                   !press.modifiers.contains(.command) &&
                   press.characters.allSatisfy({ $0.isLetter || $0.isNumber || $0.isPunctuation || $0 == " " }) {
                    searchFocused = true
                    searchQuery += press.characters
                    return .handled
                }
                return .ignored
            }
        }

        // Keyboard nav on clipboard tab
        guard activeTab == .clipboard else { return .ignored }
        let count = displayedItems.count

        if press.modifiers.contains(.command) {
            let char = press.characters.lowercased()
            if char == "c" {
                let idx = effectiveSelectedIndex ?? 0
                guard idx < count else { return .ignored }
                let item = displayedItems[idx]
                onSelect(item, false)
                return .handled
            } else if char == "v" {
                searchFocused = true
                if let pbString = NSPasteboard.general.string(forType: .string) {
                    searchQuery = pbString
                }
                return .handled
            } else if char == "a" {
                searchFocused = true
                return .handled
            }
        }

        switch press.key {
        case .downArrow:
            guard count > 0 else { return .handled }
            searchFocused = false
            let current = selectedIndex ?? (searchQuery.isEmpty ? -1 : 0)
            selectedIndex = min(current + 1, count - 1)
            return .handled
        case .upArrow:
            searchFocused = false
            let current = selectedIndex ?? (searchQuery.isEmpty ? 0 : 0)
            let next = current - 1
            if next < 0 { selectedIndex = nil; searchFocused = true }
            else { selectedIndex = next }
            return .handled
        case .return:
            let idx = effectiveSelectedIndex ?? 0
            guard idx < count else { return .ignored }
            let item = displayedItems[idx]
            let paste = !press.modifiers.contains(.command)
            onSelect(item, paste)
            return .handled
        case .tab:
            searchFocused.toggle()
            return .handled
        case .delete, .deleteForward:
            if !searchFocused, let idx = effectiveSelectedIndex, idx < count {
                let item = displayedItems[idx]
                onDelete(item)
                return .handled
            }
            return .ignored
        default:
            // Printable char while list is focused → redirect to search
            if !searchFocused && !press.characters.isEmpty &&
               !press.modifiers.contains(.command) &&
               press.characters.allSatisfy({ $0.isLetter || $0.isNumber || $0.isPunctuation || $0 == " " }) {
                searchFocused = true
                searchQuery += press.characters
                return .handled
            }
            return .ignored
        }
    }
}
