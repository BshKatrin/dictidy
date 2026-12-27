import SwiftUI
import DictidyCore

struct AppleIntelligenceSettings: View {
    @State private var status = AppleIntelligenceService.availability()

    var body: some View {
        Group {
            LabeledContent("Model", value: AppleIntelligenceCatalog.onDeviceModel.displayName)
            Label(
                status.isAvailable ? "Ready on this iPhone" : "Unavailable",
                systemImage: status.isAvailable ? "checkmark.circle.fill" : "exclamationmark.triangle"
            )
            .foregroundStyle(status.isAvailable ? .green : .secondary)
            Text(status.message)
                .font(.caption)
                .foregroundStyle(.secondary)
            if !status.isAvailable {
                Button("Recheck") { status = AppleIntelligenceService.availability() }
                    .buttonStyle(.borderless)
            }
        }
        .onAppear { status = AppleIntelligenceService.availability() }
    }
}
