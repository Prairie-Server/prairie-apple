#if os(iOS)
import SwiftUI

struct PrairieControlTargetPickerView: View {
    let request: PrairieControlPlaybackRequest?
    let controller: PrairieControlClient
    /// When provided for a play request, called synchronously on tap before
    /// dismissing so the caller can open the remote sheet cleanly once the
    /// picker sheet finishes dismissing while connect + handoff run in parallel.
    var onStartPlay: ((PrairieControlTarget, PrairieControlPlaybackRequest) -> Void)? = nil

    @State private var browser = PrairieControlBrowser()
    @State private var searchTimedOut = false
    /// Read once: the picker lives for one search.
    @State private var rememberedRoku = PrairieControlClient.rememberedRoku
    private let pairingKeys = PrairieControlPairingKeys()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if !displayedTargets.isEmpty {
                    foundList
                } else if searchTimedOut {
                    emptyState
                } else {
                    searchingState
                }
            }
            .prairieSheetBackground()
            .statusColumnSheetWidth()
            .navigationTitle(Text(.castPickerRemoteControl))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(.commonDone, systemImage: "checkmark") { dismiss() }
                }
            }
            .task {
                browser.start()
                try? await Task.sleep(for: .seconds(8))
                searchTimedOut = true
            }
            .onDisappear { browser.stop() }
        }
        .preferredColorScheme(.dark)
        .presentationDetents(displayedTargets.count > 3 ? [.medium, .large] : [.medium])
    }

    private var searchingState: some View {
        VStack(spacing: 16) {
            ProgressView()
            Text(.castPickerSearching)
                .font(.headline)
                .foregroundStyle(Color.prairieSecondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label(.castPickerNoneFound, systemImage: "tv")
        } description: {
            Text(missingRokuHint ?? LocalizedStringResource.remotePickerNoneFoundHint)
        }
    }

    /// The phone can't open Prairie on a Roku, so when the Roku it last
    /// controlled hasn't turned up by the end of the search, the picker says
    /// how to bring it back.
    private var missingRokuHint: LocalizedStringResource? {
        guard searchTimedOut, let roku = rememberedRoku, !browser.found.contains(where: { $0.id == roku.id }) else { return nil }
        return .remotePickerRokuMissing(roku.name)
    }

    private var foundList: some View {
        let targets = displayedTargets
        return List(targets) { target in
            Button {
                if let request {
                    if let onStartPlay {
                        onStartPlay(target, request)
                        dismiss()
                    } else {
                        controller.startPlay(on: target, request: request, presentRemote: true)
                        dismiss()
                    }
                } else {
                    Task {
                        await controller.connect(to: target)
                        dismiss()
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "tv")
                        .font(.title3)
                        .foregroundStyle(Color.prairieOnSurface)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(Color.prairieChromeRestingFill))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(target.pickerTitle).font(.headline)
                            if let suffix = target.distinguishingSuffix(in: targets) {
                                Text(verbatim: suffix)
                                    .font(.subheadline.monospaced())
                                    .foregroundStyle(Color.prairieSecondaryText)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }
                        let status = statusText(for: target)
                        HStack(spacing: 4) {
                            if let label = target.deviceLabel {
                                Text(verbatim: label)
                                if status != nil { Text(verbatim: "·") }
                            }
                            status
                        }
                        .font(.subheadline)
                        .foregroundStyle(Color.prairieSecondaryText)
                    }

                    Spacer()

                    if controller.isConnecting && controller.activeTarget?.id == target.id {
                        ProgressView().accessibilityLabel(Text(.remotePickerConnecting))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(request != nil && target.protocolVersion < 2)
            .listRowBackground(Color.prairieSurface)
        }
        .safeAreaInset(edge: .bottom) {
            if let missingRokuHint {
                Text(missingRokuHint)
                    .font(.footnote)
                    .foregroundStyle(Color.prairieSecondaryText)
                    .padding(.bottom, 12)
            }
        }
        .scrollContentBackground(.hidden)
    }

    private func statusText(for target: PrairieControlTarget) -> Text? {
        if target.transport == .sealed, pairingKeys.key(for: target) == nil {
            return Text(.remotePickerScanPairing)
        }
        if request != nil, target.protocolVersion < 2 { return Text(.castPickerUpdateTv) }
        if target.isPlaying { return Text(.castPickerPlayingNow).foregroundStyle(Color.prairiePrimary) }
        guard let serverName = target.serverName else { return nil }
        return target.targetsActiveServer ? Text(verbatim: serverName) : Text(.castPickerTemporaryServer)
    }

    private var displayedTargets: [PrairieControlTarget] {
        guard request == nil else { return browser.found }
        guard ServerRegistry.shared.activeServer != nil else { return [] }
        return browser.found.filter(\.targetsActiveServer)
    }
}

#if DEBUG
#Preview("Searching") {
    PrairieControlTargetPickerView(request: nil, controller: PrairieControlClient())
}
#endif
#endif
