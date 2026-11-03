import SwiftUI

@main
struct DictidyApp: App {
    var body: some Scene { WindowGroup { HomeView() } }
}

struct HomeView: View {
    @State private var settings = SettingsStore()
    @State private var source = ""
    @FocusState private var editing: Bool
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: "text.badge.checkmark").font(.largeTitle).foregroundStyle(.tint)
                        Text("Your words, clearer.").font(.largeTitle.bold())
                        Text("Clean up dictated thoughts or polish a message, right where you’re writing.")
                            .foregroundStyle(.secondary)
                    }
                    GroupBox("Rewrite in any supported app") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("1. Add your provider key and model in Settings.")
                            Text("2. In iPhone Settings → Apps → Default Apps → Translation, choose Dictidy.")
                            Text("3. Select text → Translate → Rewrite → Replace selection.")
                            Text("You keep your usual keyboard. The menu command is still called Translate.")
                                .font(.caption).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    VStack(alignment: .leading) {
                        Text("Try a rewrite").font(.title2.bold())
                        TextEditor(text: $source).frame(minHeight: 120).padding(8)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))
                            .focused($editing)
                            .accessibilityLabel("Text to rewrite").accessibilityIdentifier("sourceEditor")
                        Text("You can also select text here and use the system Translate menu.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    RewritePanel(source: source, settings: settings)
                }.padding()
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Dictidy")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink("Settings") { SettingsView(settings: settings) }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { editing = false }
                }
            }
        }
    }
}
