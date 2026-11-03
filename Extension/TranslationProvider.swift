import ExtensionKit
import SwiftUI
import TranslationUIProvider

@main
final class DictidyTranslationExtension: TranslationUIProviderExtension {
    required init() {}
    var body: some TranslationUIProviderExtensionScene {
        TranslationUIProviderSelectedTextScene { context in TranslationPanel(context: context) }
    }
}
