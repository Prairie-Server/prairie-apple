#if !os(tvOS)
import SwiftUI

/// The actions for settings changes that ran out of automatic retries: the
/// change stays on this device until the user sends it again or discards it.
struct HeldSettingChangesSection: View {
    let retry: () async -> Void
    let discard: () async -> Void
    var message: String = HeldSettingChange.message

    var body: some View {
        Section {
            Button(.settingsHeldChangeTryAgain, systemImage: "arrow.clockwise") {
                Task { await retry() }
            }
            Button(.settingsHeldChangeDiscard, systemImage: "arrow.uturn.backward", role: .destructive) {
                Task { await discard() }
            }
        } header: {
            Text(.settingsHeldChangeHeader)
                .foregroundStyle(Color.prairieSecondaryText)
        } footer: {
            Text(verbatim: message)
                .foregroundStyle(Color.prairieSecondaryText)
        }
        .listRowBackground(Color.prairieGroupedCell)
    }
}
#endif
