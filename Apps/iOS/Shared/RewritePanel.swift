import SwiftUI
import UIKit
import TranslationUIProvider
import DictidyCore

struct RewritePanel: View {
    let source: String
    var allowsReplacement = false
    var replace: ((String) -> Void)?
    var autoRunOnOpen = false
    @Bindable var settings: SettingsStore
    @State private var session = RewriteSession()
    @AppStorage("chatgpt.revision", store: UserDefaults(suiteName: SettingsStore.group)) private var chatgptRevision = ""
    @State private var setupError: String?
    @State private var activeConfiguration: String?

    private var configuration: String {
        [settings.provider.rawValue, settings.modelID, settings.basePrompt,
         settings.reasoningEffort?.rawValue ?? "",
         settings.compatibleServer?.id.uuidString ?? "",
         settings.selectedInstruction?.systemPrompt ?? "", settings.selectedInstruction?.modelOverrideID ?? "", settings.selectedID?.uuidString ?? "", chatgptRevision].joined(separator: "\n")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Writing style", selection: $settings.selectedID) {
                ForEach(settings.instructions) { style in
                    Text(style.name).tag(Optional(style.id))
                }
            }
            .pickerStyle(.menu)
            if autoRunOnOpen, !source.isEmpty {
                DisclosureGroup("Original") {
                    Text(source)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
            }
            if !session.output.isEmpty {
                GroupBox("Rewritten") {
                    Text(session.output).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
                }
                DisclosureGroup("Compare changes") {
                    RewriteComparison(source: source, output: session.output)
                }
                Button("Copy result", systemImage: "doc.on.doc") { UIPasteboard.general.string = session.output }
                if allowsReplacement, let replace {
                    Button("Replace selection") { replace(session.output) }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("replaceSelection")
                } else if autoRunOnOpen {
                    Text("Touch and hold to copy the result.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if let error = setupError ?? session.error {
                Text(error).foregroundStyle(.red).accessibilityIdentifier("rewriteError")
            }
            HStack {
                if session.isRunning {
                    ProgressView("Rewriting…")
                    Spacer()
                    Button("Stop") { session.invalidate() }
                } else if !session.output.isEmpty {
                    Button("Try again", action: rewrite)
                        .accessibilityIdentifier("rewriteButton")
                } else {
                    Button("Rewrite", action: rewrite)
                        .buttonStyle(.borderedProminent).disabled(source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("rewriteButton")
                }
            }
        }
        .onChange(of: source) { _, _ in invalidate() }
        .onChange(of: configuration) { _, newValue in
            if activeConfiguration != newValue { invalidate() }
        }
        .onDisappear { session.invalidate() }
        .task(id: source) {
            if autoRunOnOpen { settings.reload() }
            if autoRunOnOpen, settings.autoRewrite,
               !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                rewrite()
            }
        }
    }

    private func invalidate() {
        session.invalidate()
        setupError = nil
        activeConfiguration = nil
    }

    private func rewrite() {
        invalidate()
        activeConfiguration = configuration
        #if DEBUG && targetEnvironment(simulator)
        if SettingsStore.sharedDefaults.bool(forKey: "simulatorFixture") {
            session.start {
                try await Task.sleep(for: .milliseconds(250))
                return "This is a simulator test rewrite."
            }
            return
        }
        #endif
        do {
            let request = try RewriteRequest(text: source, settings: settings)
            session.start { try await request.perform() }
        } catch { setupError = error.localizedDescription }
    }
}

/// The host context is observable: replacing is valid only for the current source.
struct TranslationPanel: View {
    let context: any TranslationUIProviderContext
    @State private var settings = SettingsStore()
    var body: some View {
        ScrollView {
            RewritePanel(source: context.inputText.map { String($0.characters) } ?? "",
                         allowsReplacement: context.allowsReplacement,
                         replace: { context.finish(translation: AttributedString($0)) },
                         autoRunOnOpen: true, settings: settings)
                .padding()
        }
    }
}

private struct RewriteComparison: View {
    let source: String
    let output: String

    private func attributed(_ tokens: [DiffToken], original: Bool) -> AttributedString {
        var result = AttributedString()
        for token in tokens where original ? token.kind != .inserted : token.kind != .deleted {
            var run = AttributedString(token.text)
            if token.kind == .deleted {
                run.foregroundColor = .red
                run.strikethroughStyle = .single
            } else if token.kind == .inserted {
                run.foregroundColor = .green
                run.underlineStyle = .single
            }
            result.append(run)
        }
        return result
    }

    var body: some View {
        let tokens = WordDiff.diff(before: source, after: output)
        VStack(alignment: .leading, spacing: 12) {
            Text("Original").font(.caption)
            Text(attributed(tokens, original: true)).textSelection(.enabled)
            Text("Rewritten").font(.caption)
            Text(attributed(tokens, original: false)).textSelection(.enabled)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
