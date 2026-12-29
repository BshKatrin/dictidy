import SwiftUI

@main
struct DictidyApp: App {
    var body: some Scene { WindowGroup { HomeView() } }
}

struct HomeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var settings = SettingsStore()
    @State private var source = ""
    @State private var showsHelp = false
    @FocusState private var editing: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Text to rewrite")
                            .font(.subheadline.weight(.medium))
                            .accessibilityHidden(true)
                        TextEditor(text: $source)
                            .frame(minHeight: 140)
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
                            .focused($editing)
                            .accessibilityLabel("Text to rewrite")
                            .accessibilityIdentifier("sourceEditor")
                    }
                    RewritePanel(source: source, settings: settings)
                }
                .padding()
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Dictidy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Help", systemImage: "questionmark.circle") {
                        editing = false
                        showsHelp = true
                    }
                    .labelStyle(.iconOnly)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink("Settings") { SettingsView(settings: settings) }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { editing = false }
                }
            }
            .sheet(isPresented: $showsHelp) { RewriteHelpView() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { settings.reload() }
            }
        }
    }
}

private struct RewriteHelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Text("1. In Dictidy Settings, set up a rewrite provider and choose a model.")
                Text("2. In iPhone Settings → Apps → Default Apps → Translation, choose Dictidy.")
                Text("3. Select text in an app, then tap Translate → Rewrite → Replace selection.")
            }
            .navigationTitle("Rewrite in other apps")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
