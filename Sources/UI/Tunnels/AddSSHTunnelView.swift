// Sources/UI/Tunnels/AddSSHTunnelView.swift
import SwiftUI
import AppKit

struct AddSSHTunnelView: View {
    @State var item: SSHTunnelItem
    @State private var sshPortText: String
    @State private var localPortText: String
    @State private var remotePortText: String

    let onSave: (SSHTunnelItem) -> Void
    let onCancel: () -> Void
    let isEditing: Bool

    init(
        item: SSHTunnelItem? = nil,
        onSave: @escaping (SSHTunnelItem) -> Void,
        onCancel: @escaping () -> Void
    ) {
        let base = item ?? SSHTunnelItem(
            name: "",
            host: "",
            port: 22,
            username: "",
            identityFile: "",
            forwardType: .local,
            localBindAddress: "127.0.0.1",
            localPort: 5432,
            remoteHost: "127.0.0.1",
            remotePort: 5432,
            extraOptions: "",
            sortOrder: 0
        )
        _item = State(initialValue: base)
        _sshPortText = State(initialValue: "\(base.port)")
        _localPortText = State(initialValue: "\(base.localPort)")
        _remotePortText = State(initialValue: "\(base.remotePort)")
        self.onSave = onSave
        self.onCancel = onCancel
        self.isEditing = item != nil
    }

    private var parsedSSHPort: Int? { Int(sshPortText.trimmingCharacters(in: .whitespaces)) }
    private var parsedLocalPort: Int? { Int(localPortText.trimmingCharacters(in: .whitespaces)) }
    private var parsedRemotePort: Int? { Int(remotePortText.trimmingCharacters(in: .whitespaces)) }

    private var canSave: Bool {
        let nameValid = !item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hostValid = !item.host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let sshPortValid = (1...65535).contains(parsedSSHPort ?? 0)
        let localPortValid = (1...65535).contains(parsedLocalPort ?? 0)
        if item.forwardType == .dynamic {
            return nameValid && hostValid && sshPortValid && localPortValid
        }
        let remoteHostValid = !item.remoteHost.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let remotePortValid = (1...65535).contains(parsedRemotePort ?? 0)
        return nameValid && hostValid && sshPortValid && localPortValid && remoteHostValid && remotePortValid
    }

    private var liveItem: SSHTunnelItem {
        var copy = item
        copy.port = parsedSSHPort ?? 22
        copy.localPort = parsedLocalPort ?? 5432
        copy.remotePort = parsedRemotePort ?? 5432
        return copy
    }

    var body: some View {
        ZStack {
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                // ── Title ──
                Text(isEditing ? "Edit SSH Tunnel" : "New SSH Tunnel")
                    .font(.system(size: 15, weight: .semibold))

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // ── Name & Forward Type ──
                        HStack(spacing: 10) {
                            formSection(label: "Name") {
                                TextField("e.g. Prod PostgreSQL", text: $item.name)
                                    .textFieldStyle(.roundedBorder)
                            }

                            formSection(label: "Forward Type") {
                                Picker("", selection: $item.forwardType) {
                                    ForEach(TunnelForwardType.allCases, id: \.self) { type in
                                        Text(type.displayName).tag(type)
                                    }
                                }
                                .pickerStyle(.menu)
                                .labelsHidden()
                                .frame(width: 125)
                            }
                        }

                        // ── SSH Server ──
                        HStack(spacing: 10) {
                            formSection(label: "SSH Host") {
                                TextField("bastion.example.com", text: $item.host)
                                    .textFieldStyle(.roundedBorder)
                            }

                            formSection(label: "Port") {
                                TextField("22", text: $sshPortText)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 65)
                            }

                            formSection(label: "Username") {
                                TextField("ubuntu", text: $item.username)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 105)
                            }
                        }

                        // ── Identity Key ──
                        formSection(label: "Private Key (optional — uses SSH agent if empty)") {
                            HStack(spacing: 6) {
                                TextField("~/.ssh/id_ed25519", text: $item.identityFile)
                                    .textFieldStyle(.roundedBorder)
                                Button("Browse…") { pickIdentityFile() }
                            }
                        }

                        // ── Port Forwarding ──
                        HStack(spacing: 10) {
                            formSection(label: item.forwardType == .dynamic ? "SOCKS5 Bind Address" : "Local Bind Address") {
                                TextField("127.0.0.1", text: $item.localBindAddress)
                                    .textFieldStyle(.roundedBorder)
                            }

                            formSection(label: item.forwardType == .dynamic ? "SOCKS5 Port" : "Local Port") {
                                TextField("5432", text: $localPortText)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 80)
                            }
                        }

                        if item.forwardType != .dynamic {
                            HStack(spacing: 10) {
                                formSection(label: "Remote Host") {
                                    TextField("127.0.0.1 or db.internal", text: $item.remoteHost)
                                        .textFieldStyle(.roundedBorder)
                                }

                                formSection(label: "Remote Port") {
                                    TextField("5432", text: $remotePortText)
                                        .textFieldStyle(.roundedBorder)
                                        .frame(width: 80)
                                }
                            }
                        }

                        // ── Extra Options ──
                        formSection(label: "Extra SSH Options (optional)") {
                            TextField("e.g. -J jump@bastion -o StrictHostKeyChecking=no", text: $item.extraOptions)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 11, design: .monospaced))
                        }

                        // ── Command Preview ──
                        formSection(label: "Command Preview") {
                            Text(liveItem.commandPreview)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.secondary)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(8)
                                .background(Color.white.opacity(0.06))
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }

                // ── Footer Buttons ──
                HStack {
                    Button("Cancel") { onCancel() }
                        .keyboardShortcut(.cancelAction)

                    Spacer()

                    Button(isEditing ? "Save" : "Add Tunnel") {
                        var toSave = liveItem
                        toSave.name = toSave.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        toSave.host = toSave.host.trimmingCharacters(in: .whitespacesAndNewlines)
                        toSave.username = toSave.username.trimmingCharacters(in: .whitespacesAndNewlines)
                        toSave.identityFile = toSave.identityFile.trimmingCharacters(in: .whitespacesAndNewlines)
                        toSave.localBindAddress = toSave.localBindAddress.trimmingCharacters(in: .whitespacesAndNewlines)
                        if toSave.localBindAddress.isEmpty { toSave.localBindAddress = "127.0.0.1" }
                        toSave.remoteHost = toSave.remoteHost.trimmingCharacters(in: .whitespacesAndNewlines)
                        if toSave.remoteHost.isEmpty { toSave.remoteHost = "127.0.0.1" }
                        toSave.extraOptions = toSave.extraOptions.trimmingCharacters(in: .whitespacesAndNewlines)
                        onSave(toSave)
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
                }
            }
            .padding(18)
        }
        .frame(width: 440, height: 470)
    }

    @ViewBuilder
    private func formSection<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
            content()
        }
    }

    private func pickIdentityFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true
        let sshDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".ssh")
        if FileManager.default.fileExists(atPath: sshDir.path) {
            panel.directoryURL = sshDir
        }
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            item.identityFile = url.path
        }
    }
}
