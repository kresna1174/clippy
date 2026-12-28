// Sources/UI/Passwords/PasswordGeneratorModal.swift
import SwiftUI
import AppKit

struct PasswordGeneratorModal: View {
    @State private var length: Double = 16
    @State private var includeUpper: Bool = true
    @State private var includeLower: Bool = true
    @State private var includeNumbers: Bool = true
    @State private var includeSymbols: Bool = true
    @State private var generatedPassword: String = ""
    @State private var isCopied: Bool = false

    let onCopy: (String) -> Void
    let onSaveAsItem: ((String) -> Void)?
    let onClose: () -> Void

    init(
        onCopy: @escaping (String) -> Void,
        onSaveAsItem: ((String) -> Void)? = nil,
        onClose: @escaping () -> Void
    ) {
        self.onCopy = onCopy
        self.onSaveAsItem = onSaveAsItem
        self.onClose = onClose
    }

    private var strength: PasswordStrength {
        PasswordStrength.evaluate(generatedPassword)
    }

    var body: some View {
        ZStack {
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.accentColor)
                    Text("Password Generator")
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Button(action: onClose) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                // Password Display Field
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(generatedPassword)
                            .font(.system(size: 14, weight: .medium, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Button(action: regenerate) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Regenerate")

                        Button(action: copyToClipboard) {
                            HStack(spacing: 4) {
                                Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                                Text(isCopied ? "Copied" : "Copy")
                            }
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(isCopied ? Color.green.opacity(0.2) : Color.accentColor)
                            .foregroundColor(isCopied ? .green : .white)
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    // Strength indicator bar
                    HStack(spacing: 6) {
                        GeometryReader { geo in
                            HStack(spacing: 3) {
                                ForEach(1...4, id: \.self) { step in
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(step <= strength.score ? strength.color : Color.white.opacity(0.1))
                                        .frame(height: 3)
                                }
                            }
                        }
                        .frame(height: 3)

                        Text(strength.label)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(strength.color)
                    }
                }

                // Options
                VStack(alignment: .leading, spacing: 12) {
                    // Length slider
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Length")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("\(Int(length))")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                        }

                        Slider(value: $length, in: 8...40, step: 1)
                            .onChange(of: length) { regenerate() }
                    }

                    // Toggles
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        Toggle("Uppercase (A-Z)", isOn: $includeUpper)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11))
                            .onChange(of: includeUpper) { regenerate() }

                        Toggle("Lowercase (a-z)", isOn: $includeLower)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11))
                            .onChange(of: includeLower) { regenerate() }

                        Toggle("Numbers (0-9)", isOn: $includeNumbers)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11))
                            .onChange(of: includeNumbers) { regenerate() }

                        Toggle("Symbols (!@#$)", isOn: $includeSymbols)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11))
                            .onChange(of: includeSymbols) { regenerate() }
                    }
                }
                .padding(10)
                .background(Color.white.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 8))

                Spacer()

                // Bottom actions
                HStack {
                    if let onSaveAsItem = onSaveAsItem {
                        Button("Save as Entry...") {
                            onSaveAsItem(generatedPassword)
                        }
                        .controlSize(.small)
                    }

                    Spacer()

                    Button("Done") {
                        onClose()
                    }
                    .keyboardShortcut(.defaultAction)
                    .controlSize(.small)
                }
            }
            .padding(16)
        }
        .frame(width: 340, height: 320)
        .onAppear {
            regenerate()
        }
    }

    private func regenerate() {
        generatedPassword = PasswordGenerator.generate(
            length: Int(length),
            includeUpper: includeUpper,
            includeLower: includeLower,
            includeNumbers: includeNumbers,
            includeSymbols: includeSymbols
        )
        isCopied = false
    }

    private func copyToClipboard() {
        onCopy(generatedPassword)
        withAnimation { isCopied = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation { isCopied = false }
        }
    }
}
