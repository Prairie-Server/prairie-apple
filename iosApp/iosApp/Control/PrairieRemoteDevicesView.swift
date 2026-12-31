#if os(iOS) || os(tvOS)
import SwiftUI
#endif

#if os(tvOS)
/// The rooms as rows with a check. Select turns one on or off, and holding it
/// offers playing only there. Nothing is ever disabled, so focus stays put.
struct PrairieRemoteTVPicker: View {
    let preferredSession: String?
    var devices = PrairieRemoteDevices.shared
    /// Also called when playback comes here or Remote goes away.
    let onClose: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var panel = UUID()
    @State private var order: [String] = []
    @State private var editing: PrairieRemoteTVGroupDraft?

    private struct PrairieRemoteTVGroupDraft: Identifiable {
        let id = UUID()
        var group: PrairieRemoteSnapshot.Group?
        var rooms: Set<String>
    }

    var body: some View {
        PrairieRemoteTVPanel {
            Text(.remoteDevicesTitle)
                .font(.title3.weight(.semibold))
                .padding(.bottom, 14)
            if devices.source != nil { playing } else { idle }
        }
        .overlay(alignment: .bottom) { failure }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: devices.rooms)
        .onExitCommand(perform: onClose)
        .hiddenBehindPlayerDialog(editing != nil)
        .tvFocusCover(item: editing) {
            PrairieRemoteTVGroupEditor(group: $0.group, rooms: $0.rooms, devices: devices) { editing = nil }
        }
        .onAppear { devices.panel(panel, isVisible: true, session: preferredSession) }
        .onDisappear { devices.panel(panel, isVisible: false) }
        .onChange(of: devices.snapshot?.devices.map(\.id), initial: true) { arrange() }
        .onChange(of: devices.joining?.id) { _, id in if id != nil { onClose() } }
        .onChange(of: devices.isAvailable) { _, available in if !available { onClose() } }
    }

    private var failure: some View {
        ZStack {
            if let failure = devices.failure {
                PrairieRemoteStatusPill(status: .failed(failure), dismiss: devices.dismissFailure).padding(24)
            }
        }
    }

    private var idle: some View {
        Label(.castRemoteIdleHint, systemImage: "play.tv")
            .foregroundStyle(.secondary)
            // There are no rows then, and Back only reaches what has focus.
            .focusable()
    }

    private func arrange() {
        guard let snapshot = devices.snapshot else { return }
        let on = devices.roomsOn
        let ids = snapshot.devices.map(\.id)
        order += (order.isEmpty ? ids.filter(on.contains) + ids.filter { !on.contains($0) } : ids).filter { !order.contains($0) }
    }

    @ViewBuilder private var playing: some View {
        let listed = order.compactMap { id in devices.roster?.devices.first { $0.id == id } }.filter { !devices.playsSomethingElse($0) }
        let tvs = devices.availableTVs
        if tvs.count > 1 {
            PrairieRemoteTVRow(symbol: "tv.and.hifispeaker.fill", name: Text(.remoteDevicesAll),
                            isOn: devices.roomsOn.isSuperset(of: tvs.map(\.id)), action: devices.toggleAllTVs)
        }
        ForEach(devices.snapshot?.groups ?? []) { group in
            let rooms = Set(listed.map(\.id)).intersection(group.deviceIds)
            PrairieRemoteTVRow(symbol: "rectangle.3.group", name: Text(verbatim: group.name),
                            isOn: !rooms.isEmpty && devices.roomsOn == rooms) { devices.play(in: rooms) }
                .tvCardMenu {
                    [
                        TVCardMenuAction(title: AppLanguage.string(.remoteDevicesSave, locale: locale), systemImage: "pencil") {
                            editing = .init(group: group, rooms: Set(group.deviceIds))
                        },
                        TVCardMenuAction(title: AppLanguage.string(.remoteDevicesRemove, locale: locale),
                                         systemImage: "trash", isDestructive: true) {
                            devices.perform("delete_group", groupId: group.id)
                        },
                    ]
                }
        }
        ForEach(listed) { row($0) }
        if listed.count > 1 {
            PrairieRemoteTVRow(symbol: "plus", name: Text(.remoteDevicesSave), isOn: nil) {
                editing = .init(group: nil, rooms: devices.roomsOn)
            }
            .padding(.top, 24)
        }
        if let source = devices.source {
            let title: LocalizedStringResource = devices.roomsOn.count > 1 ? .remoteDevicesStopAll : .castRemoteStopPlayback
            PrairieRemoteTVRow(symbol: "stop.fill", name: Text(title), isOn: nil) { devices.perform("stop_all", from: source) }
        }
    }

    private func row(_ device: PrairieRemoteDevice) -> some View {
        let isOn = devices.roomsOn.contains(device.id)
        let isJoining = isOn && devices.rooms.joining.contains(device.id)
        let status: Text? = if let problem = devices.rooms.problems[device.id] {
            Text(verbatim: PrairieRemoteDevices.message(for: problem, [device.name]))
        } else if isJoining {
            Text(devices.rooms.isMoving ? .remoteDevicesMoving : .remoteDevicesJoining)
        } else if isOn {
            Text(devices.source.map(devices.isPaused) == true ? LocalizedStringResource.playerStatsPhasePaused : .playerStatsPhasePlaying)
        } else {
            nil
        }
        return PrairieRemoteTVRow(
            symbol: device.symbol, name: devices.title(device), status: status, isOn: isOn, isJoining: isJoining
        ) { devices.toggle(device.id) }
            .tvCardMenu {
                let isOnly = isOn || devices.roomsOn.count > 1
                return [TVCardMenuAction(
                    title: AppLanguage.string(isOnly ? .remoteDevicesOnly : .remoteDevicesMove, locale: locale),
                    systemImage: isOnly ? "1.circle" : "arrow.right"
                ) { devices.play(in: [device.id]) }]
            }
    }
}

/// The centered panel of the picker and its group editor. It hugs a short list
/// and scrolls a long one. The rows are narrow enough for a row's menu to open
/// beside it.
private struct PrairieRemoteTVPanel<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var contentHeight: CGFloat?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10, content: content)
                .frame(width: 672)
                .padding(60)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .frame(width: 792, height: min(contentHeight ?? 960, 960))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .tvPlayerGlassPanel()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
    }
}

private struct PrairieRemoteTVRow: View {
    let symbol: String
    let name: Text
    var status: Text?
    /// Nil for a plain button.
    let isOn: Bool?
    var isJoining = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 24) {
                Image(systemName: symbol).frame(width: 48)
                VStack(alignment: .leading, spacing: 2) {
                    name.font(.headline)
                    if let status { status.font(.caption).opacity(0.7) }
                }
                Spacer()
                if let isOn {
                    ZStack {
                        Image(systemName: isOn ? "checkmark.circle.fill" : "circle").font(.title3)
                        if isJoining { PrairieRemoteTVJoiningRing() }
                    }
                    .frame(width: 60)
                }
            }
            .padding(.horizontal, 28)
            .frame(maxWidth: .infinity, minHeight: 88)
        }
        .buttonStyle(PrairieRemoteTVRowStyle())
        .accessibilityAddTraits(isOn == true ? .isSelected : [])
    }
}

private struct PrairieRemoteTVJoiningRing: View {
    @Environment(\.isFocused) private var isFocused
    @Environment(\.isTVMenuOpen) private var isMenuOpen

    var body: some View {
        // The focused row is light.
        let color = isFocused || isMenuOpen ? Color.prairieBackground : .prairieOnSurface
        PrairieControlLoadingRing(diameter: 58, lineWidth: 3, color: color, trackColor: color.opacity(0.18))
    }
}

private struct PrairieRemoteTVRowStyle: ButtonStyle {
    @Environment(\.isFocused) private var isFocused
    @Environment(\.isTVMenuOpen) private var isMenuOpen

    func makeBody(configuration: Configuration) -> some View {
        let isFocused = isFocused || isMenuOpen
        configuration.label
            .foregroundStyle(isFocused ? Color.prairieBackground : Color.prairieOnSurface)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isFocused ? Color.prairieOnSurface : .white.opacity(0.07)))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: isFocused)
    }
}

private struct PrairieRemoteTVGroupEditor: View {
    let group: PrairieRemoteSnapshot.Group?
    let devices: PrairieRemoteDevices
    let onClose: () -> Void
    @State private var name: String
    @State private var rooms: Set<String>

    init(group: PrairieRemoteSnapshot.Group?, rooms: Set<String>, devices: PrairieRemoteDevices, onClose: @escaping () -> Void) {
        self.group = group
        self.devices = devices
        self.onClose = onClose
        _name = State(initialValue: group?.name ?? "")
        _rooms = State(initialValue: rooms)
    }

    var body: some View {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let known = devices.snapshot?.devices ?? []
        let chosen = known.map(\.id).filter(rooms.contains)
        PrairieRemoteTVPanel {
            TextField(text: $name) { Text(.remoteDevicesName) }.padding(.bottom, 14)
            ForEach(known) { device in
                PrairieRemoteTVRow(
                    symbol: device.symbol, name: devices.title(device), isOn: rooms.contains(device.id)
                ) { rooms.formSymmetricDifference([device.id]) }
            }
            Button(.remoteDevicesSave, systemImage: "checkmark") {
                devices.perform("save_group", targets: chosen, name: trimmed, groupId: group?.id)
                onClose()
            }
            .disabled(trimmed.isEmpty || trimmed.count > 80 || !(2...16).contains(chosen.count))
            .padding(.top, 14)
        }
        .onExitCommand(perform: onClose)
    }
}
#endif

#if os(iOS) || os(tvOS)
struct PrairieRemoteLaunchOverlay: View {
    let start: PrairieRemoteStart?
    let title: String
    let incoming: PrairieRemoteCommand?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let visible = start != nil && incoming?.playbackAttemptId == start?.attemptId
        ZStack {
            if visible {
                Color.black.ignoresSafeArea()
                VStack(spacing: 20) {
                    #if os(tvOS)
                    PrairieControlLoadingMark(size: 130)
                    #else
                    PrairieControlLoadingMark(size: 88)
                    #endif
                    Text(incoming?.operationAction == "move" ? LocalizedStringResource.remoteDevicesMoving : .remoteDevicesJoining)
                        .font(.headline)
                    if !title.isEmpty {
                        Text(verbatim: title).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                    }
                    PrairieControlShimmerProgressBar().frame(maxWidth: 250)
                }
                .padding(.horizontal, 24)
                .multilineTextAlignment(.center)
                .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: visible)
    }
}
#endif
