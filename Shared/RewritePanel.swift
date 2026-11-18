import SwiftUI
import TranslationUIProvider

struct RewritePanel: View {
    let source: String
    var allowsReplacement = false
    var replace: ((String) -> Void)?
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
            Text("Text is sent to \(settings.provider.displayName) to rewrite.")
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
                         autoRunOnOpen: true, settings: settings)
                .padding()
        }
    }
}
