import SwiftUI
import ServiceManagement
import AppKit

struct SettingsView: View {
    let store: ClipboardStore
    @ObservedObject var prefs: AppPreferences
    @Binding var sizeLimitMB: Double
    let onDismiss: () -> Void

    @State private var pendingSizeMB: Double?
    @State private var pendingHistoryLimit: Int?
    @State private var showLimitConfirm = false
    @State private var showClearConfirm = false
    @State private var launchAtLogin = false
    @State private var currentUsageMB: Double = 0
    @State private var showAXAlert = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Settings")
                    .font(.headline)
                    .foregroundColor(.white)
                Spacer()
                Button("Done", action: onDismiss)
                    .buttonStyle(.plain)
                    .foregroundColor(.blue)
            }

            Divider().background(Color.gray.opacity(0.3))

            // Panel position
            VStack(alignment: .leading, spacing: 6) {
                Text("Panel Position")
                    .foregroundColor(.white)
                    .font(.system(size: 12, weight: .medium))
                Picker("", selection: $prefs.panelMode) {
                    Text("Notch").tag(PanelMode.notch)
                    Text("Follow cursor").tag(PanelMode.cursorFollow)
                }
                .pickerStyle(.segmented)
                .onChange(of: prefs.panelMode) { newMode in
                    if newMode == .cursorFollow && !AXIsProcessTrusted() {
                        showAXAlert = true
                        prefs.panelMode = .notch
                    }
                }
            }
            .alert("Accessibility Access Required", isPresented: $showAXAlert) {
                Button("Open System Settings") {
                    NSWorkspace.shared.open(
                        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
                    )
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Enable Accessibility access in System Settings > Privacy & Security > Accessibility to use cursor-follow mode.")
            }

            Divider().background(Color.gray.opacity(0.3))

            // History Limit
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("History record limit:")
                        .foregroundColor(.white)
                        .font(.system(size: 12))
                    Spacer()
                    Text("\(prefs.historyLimit) items (pinned kept)")
                        .foregroundColor(.gray)
                        .font(.system(size: 11))
                }
                Picker("History record limit", selection: Binding(
                    get: { prefs.historyLimit },
                    set: { limit in
                        if limit < prefs.historyLimit {
                            pendingHistoryLimit = limit
                            showLimitConfirm = true
                        } else {
                            applyLimits(historyLimit: limit)
                        }
                    }
                )) {
                    Text("25 items").tag(25)
                    Text("50 items").tag(50)
                    Text("100 items").tag(100)
                    Text("200 items").tag(200)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            Divider().background(Color.gray.opacity(0.3))

            // Storage
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Storage limit: \(Int(pendingSizeMB ?? sizeLimitMB)) MB")
                        .foregroundColor(.white)
                        .font(.system(size: 12))
                    Spacer()
                    Text("Used: \(String(format: "%.1f", currentUsageMB)) MB")
                        .foregroundColor(currentUsageMB >= sizeLimitMB ? .red : .gray)
                        .font(.system(size: 11))
                }
                Slider(value: Binding(
                    get: { pendingSizeMB ?? sizeLimitMB },
                    set: { pendingSizeMB = $0 }
                ), in: 100...2000, step: 100) { editing in
                    guard !editing, let requested = pendingSizeMB else { return }
                    refreshUsage()
                    if requested < currentUsageMB {
                        showLimitConfirm = true
                    } else {
                        applyLimits(sizeMB: requested)
                    }
                }
                .accessibilityLabel("Clipboard storage limit in megabytes")
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.gray.opacity(0.3))
                            .frame(height: 4)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(currentUsageMB >= sizeLimitMB ? Color.red : Color.blue)
                            .frame(width: geo.size.width * min(currentUsageMB / max(sizeLimitMB, 1), 1.0), height: 4)
                    }
                }
                .frame(height: 4)
            }
            .onAppear(perform: refreshUsage)
            .confirmationDialog("Apply the lower history limit?", isPresented: $showLimitConfirm) {
                Button("Apply and prune", role: .destructive) {
                    applyLimits(historyLimit: pendingHistoryLimit, sizeMB: pendingSizeMB)
                }
                Button("Cancel", role: .cancel) {
                    pendingHistoryLimit = nil
                    pendingSizeMB = nil
                }
            } message: {
                Text("Clippy may remove older unpinned items. Pinned items can exceed the limit.")
            }

            Toggle("Launch at login", isOn: Binding(
                get: { launchAtLogin },
                set: { enabled in
                    do {
                        if enabled { try SMAppService.mainApp.register() }
                        else { try SMAppService.mainApp.unregister() }
                    } catch {
                        showClippyError("Could not update Launch at login.")
                    }
                    refreshLoginStatus()
                }
            ))
            .foregroundColor(.white)
            .font(.system(size: 12))
            .onAppear(perform: refreshLoginStatus)

            Toggle("Keep Mac awake while running", isOn: $prefs.preventSleep)
                .foregroundColor(.white)
                .font(.system(size: 12))

            HStack {
                Text("Hotkey: ⌘⇧V (non-configurable in v1)")
                    .foregroundColor(.gray)
                    .font(.system(size: 11))
                Spacer()
            }

            Button("Clear All History") { showClearConfirm = true }
                .foregroundColor(.red)
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .confirmationDialog("Clear all clipboard history?", isPresented: $showClearConfirm) {
                    Button("Clear All", role: .destructive) {
                        do {
                            try store.clearAll()
                            refreshUsage()
                        } catch {
                            showClippyError("Could not clear clipboard history.")
                        }
                    }
                }

            Spacer()
        }
        .padding(16)
        .background(Color(white: 0.1))
    }
    private func refreshUsage() {
        if let bytes = try? store.totalSizeBytes() {
            currentUsageMB = Double(bytes) / 1_000_000
        }
    }

    private func refreshLoginStatus() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func applyLimits(historyLimit: Int? = nil, sizeMB: Double? = nil) {
        defer {
            pendingHistoryLimit = nil
            pendingSizeMB = nil
        }
        do {
            try store.updateLimits(maxItems: historyLimit, sizeLimitBytes: sizeMB.map { Int64($0 * 1_000_000) })
            if let historyLimit { prefs.historyLimit = historyLimit }
            if let sizeMB { sizeLimitMB = sizeMB }
            refreshUsage()
        } catch {
            showClippyError("Could not apply the history limit.")
        }
    }
}
