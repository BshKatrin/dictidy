import SwiftUI
import TranslationUIProvider

struct RewritePanel: View {
    let source: String
    var allowsReplacement = false
    var replace: ((String) -> Void)?
    var cancel: (() -> Void)?
    var autoRunOnOpen = false
    @Bindable var settings: SettingsStore
    @State private var session = RewriteSession()
    @AppStorage("chatgpt.revision", store: UserDefaults(suiteName: SettingsStore.group)) private var chatgptRevision = ""
    @State private var setupError: String?

    private var configuration: String {
        [settings.provider.rawValue, settings.modelID, settings.basePrompt,
         settings.selectedInstruction?.systemPrompt ?? "", settings.selectedID?.uuidString ?? "", chatgptRevision].joined(separator: "\n")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("Dictidy", systemImage: "text.badge.checkmark").font(.headline)
                Spacer()
                if let cancel { Button("Cancel", action: cancel) }
            }
            Picker("Writing style", selection: $settings.selectedID) {
                ForEach(settings.instructions) { style in
                    Text(style.name).tag(Optional(style.id))
                }
            }
            .pickerStyle(.menu)
            GroupBox("Original") {
                Text(source.isEmpty ? "No selected text" : source)
                    .frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
            }
            if !session.output.isEmpty {
                GroupBox("Rewritten") {
                    Text(session.output).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
                }
                if allowsReplacement, let replace {
                    Button("Replace selection") { replace(session.output) }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("replaceSelection")
                } else {
                    Text("This view does not allow replacing the source. Select the result to copy it.")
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
                } else {
                    Button(session.output.isEmpty ? "Rewrite" : "Try again", action: rewrite)
                        .buttonStyle(.borderedProminent).disabled(source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("rewriteButton")
                }
            }
            Text("Text is sent to \(settings.provider.displayName) when you rewrite. Automatic rewriting follows your Settings choice.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .onChange(of: source) { _, _ in invalidate() }
        .onChange(of: configuration) { _, _ in invalidate() }
        .onDisappear { session.invalidate() }
        .task(id: source) {
            if autoRunOnOpen, settings.autoRewrite, !source.isEmpty { rewrite() }
        }
    }

    private func invalidate() {
        session.invalidate()
        setupError = nil
    }

    private func rewrite() {
        invalidate()
        #if DEBUG && targetEnvironment(simulator)
        if UserDefaults(suiteName: SettingsStore.group)!.bool(forKey: "simulatorFixture") {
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
                         cancel: { context.finish(translation: nil) }, autoRunOnOpen: true, settings: settings)
                .padding()
        }
        .onAppear { context.expandSheet() }
    }
}
