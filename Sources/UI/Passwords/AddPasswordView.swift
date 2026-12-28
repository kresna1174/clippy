// Sources/UI/Passwords/AddPasswordView.swift
import SwiftUI
import AppKit

struct AddPasswordView: View {
    @State var item: PasswordItem
    let onSave: (PasswordItem) -> Void
    let onCancel: () -> Void
    let isEditing: Bool

    @State private var isPasswordRevealed = false
    @State private var showInlineGenerator = false
    @State private var genLength: Double = 16

    init(
        item: PasswordItem? = nil,
        initialPassword: String? = nil,
        onSave: @escaping (PasswordItem) -> Void,
        onCancel: @escaping () -> Void
    ) {
        let base = item ?? PasswordItem(
            title: "",
            username: "",
            password: initialPassword ?? "",
            url: nil,
            notes: nil,
            category: .login
        )
        _item = State(initialValue: base)
        self.onSave = onSave
        self.onCancel = onCancel
        self.isEditing = item != nil
    }

    private var strength: PasswordStrength {
        PasswordStrength.evaluate(item.password)
    }

    private var canSave: Bool {
        !item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !item.password.isEmpty
    }

    var body: some View {
        ZStack {
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                // ── Title Header ──
                HStack {
                    Text(isEditing ? "Edit Password" : "New Password")
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                    // Category Picker
                    Picker("", selection: $item.category) {
                        ForEach(PasswordCategory.allCases, id: \.self) { cat in
                            Label(cat.rawValue, systemImage: cat.sfSymbol)
                                .tag(cat)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(width: 130)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // ── Title field ──
                        formSection(label: "Title") {
                            TextField("e.g. GitHub, Google, AWS", text: $item.title)
                                .textFieldStyle(.roundedBorder)
                        }

                        // ── Username / Email ──
                        formSection(label: "Username or Email") {
                            TextField("e.g. user@example.com", text: $item.username)
                                .textFieldStyle(.roundedBorder)
                        }

                        // ── Password field with generator ──
                        formSection(label: "Password") {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    if isPasswordRevealed {
                                        Text(item.password.isEmpty ? "Password" : item.password)
                                            .lineLimit(1)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .font(.system(.body, design: .monospaced))
                                    } else {
                                        SecureField("Password", text: $item.password)
                                            .textFieldStyle(.roundedBorder)
                                            .font(.system(.body, design: .monospaced))
                                    }

                                    // Reveal / Mask toggle
                                    Button(action: { isPasswordRevealed.toggle() }) {
                                        Image(systemName: isPasswordRevealed ? "eye.slash" : "eye")
                                            .font(.system(size: 11))
                                            .foregroundColor(.secondary)
                                            .frame(width: 24, height: 24)
                                    }
                                    .buttonStyle(.plain)
                                    .help(isPasswordRevealed ? "Hide password" : "Show password")

                                    // Quick Generate button
                                    Button(action: generatePassword) {
                                        Image(systemName: "wand.and.stars")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(.accentColor)
                                            .frame(width: 24, height: 24)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Generate random password")
                                }

                                // Password strength bar
                                if !item.password.isEmpty {
                                    HStack(spacing: 6) {
                                        HStack(spacing: 2) {
                                            ForEach(1...4, id: \.self) { step in
                                                RoundedRectangle(cornerRadius: 1)
                                                    .fill(step <= strength.score ? strength.color : Color.white.opacity(0.12))
                                                    .frame(height: 2.5)
                                            }
                                        }
                                        .frame(maxWidth: 120)

                                        Text(strength.label)
                                            .font(.system(size: 9, weight: .medium))
                                            .foregroundColor(strength.color)

                                        Spacer()
                                    }
                                    .padding(.top, 2)
                                }
                            }
                        }

                        // ── Website / URL ──
                        formSection(label: "Website URL (Optional)") {
                            TextField("https://...", text: Binding(
                                get: { item.url ?? "" },
                                set: { item.url = $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
                            ))
                            .textFieldStyle(.roundedBorder)
                        }

                        // ── Notes ──
                        formSection(label: "Notes (Optional)") {
                            TextEditor(text: Binding(
                                get: { item.notes ?? "" },
                                set: { item.notes = $0.isEmpty ? nil : $0 }
                            ))
                            .font(.system(size: 11))
                            .frame(height: 60)
                            .padding(4)
                            .background(Color.white.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
                            )
                        }
                    }
                    .padding(.vertical, 2)
                }

                // ── Footer Buttons ──
                HStack {
                    Button("Cancel", action: onCancel)
                        .keyboardShortcut(.cancelAction)

                    Spacer()

                    Button(isEditing ? "Save Changes" : "Add Password") {
                        onSave(item)
                    }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSave)
                }
            }
            .padding(16)
        }
        .frame(width: 360, height: 430)
    }

    // MARK: - Helper Section
    @ViewBuilder
    private func formSection<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
            content()
        }
    }

    private func generatePassword() {
        item.password = PasswordGenerator.generate(length: 16)
        isPasswordRevealed = true
    }
}
