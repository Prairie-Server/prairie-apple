import SwiftUI
import AVKit

private enum LiveTVTab: String, CaseIterable, Identifiable {
    case guide
    case channels
    case recordings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .guide: return "Guide"
        case .channels: return "Channels"
        case .recordings: return "My recordings"
        }
    }

    var systemImage: String {
        switch self {
        case .guide: return "calendar"
        case .channels: return "tv"
        case .recordings: return "record.circle"
        }
    }
}

/// Live TV tab: guide grid, channel lineup, and recordings.
struct LiveTVChannelListView: View {
    @State private var viewModel: LiveTVChannelListViewModel
    @State private var selectedTab: LiveTVTab = .guide
    @State private var channelFilter = ""
    @State private var startingChannelId: String?
    @State private var recordingPendingCancel: LiveTVRecording?
    @Environment(AppRouter.self) private var router

    /// Active focus hand-down token from `TVMainTabView`. When this changes
    /// (the Live TV root was selected), focus is pushed onto the first
    /// channel so the screen never opens with a dead remote.
    var focusRequest: Int = 0
    var onTopMenuFocusRequest: (() -> Void)? = nil

    #if os(tvOS)
    @FocusState private var focusedChannelId: String?
    #endif

    init(
        viewModel: LiveTVChannelListViewModel,
        focusRequest: Int = 0,
        onTopMenuFocusRequest: (() -> Void)? = nil
    ) {
        _viewModel = State(initialValue: viewModel)
        self.focusRequest = focusRequest
        self.onTopMenuFocusRequest = onTopMenuFocusRequest
    }

    var body: some View {
        content
            .prairieBackground()
            .navigationTitle("Live TV")
            .prairieNavigationTitleDisplayMode(.inline)
            .prairieToolbarColorSchemeDark()
            .prairieNavigationBarSurfaceBackground()
            .task {
                if viewModel.loadState == .idle {
                    await viewModel.load()
                }
            }
            #if !os(tvOS)
            .refreshable {
                await viewModel.load()
            }
            #endif
            .overlay(alignment: .bottom) {
                if let message = viewModel.recordingMessage {
                    Text(message)
                        .font(.prairieCaption)
                        .foregroundStyle(Color.prairieOnSurface)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.prairieSurfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .padding(.bottom, 24)
                        .accessibilityIdentifier("livetv-recording-message")
                }
            }
            .confirmationDialog(
                "Cancel this recording?",
                isPresented: Binding(
                    get: { recordingPendingCancel != nil },
                    set: { if !$0 { recordingPendingCancel = nil } }
                ),
                titleVisibility: .visible,
                presenting: recordingPendingCancel
            ) { recording in
                Button("Cancel recording", systemImage: "xmark.circle", role: .destructive) {
                    Task { await viewModel.cancelRecording(recording) }
                    recordingPendingCancel = nil
                }
                Button("Keep", systemImage: "checkmark", role: .cancel) {
                    recordingPendingCancel = nil
                }
            } message: { recording in
                Text(recording.title)
            }
            #if os(tvOS)
            .onAppear { applyFocusRequest(focusRequest) }
            .onChange(of: focusRequest) { _, request in applyFocusRequest(request) }
            .onChange(of: selectedTab) { _, _ in applyFocusRequest(focusRequest) }
            .onChange(of: viewModel.channels.map(\.id)) { _, _ in
                applyFocusRequest(focusRequest)
            }
            .onChange(of: viewModel.loadState) { _, _ in
                applyFocusRequest(focusRequest)
            }
            #endif
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading || viewModel.loadState == .idle {
            LoadingView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("livetv-loading")
                #if os(tvOS)
                .focusable()
                .focused($focusedChannelId, equals: Self.placeholderFocusId)
                .onMoveCommand { direction in
                    if direction == .up { onTopMenuFocusRequest?() }
                }
                #endif
        } else if let error = viewModel.error {
            ErrorView(
                state: error,
                onRetry: { Task { await viewModel.load() } }
            )
            .accessibilityIdentifier("livetv-error")
            #if os(tvOS)
            .focusable()
            .focused($focusedChannelId, equals: Self.placeholderFocusId)
            .onMoveCommand { direction in
                if direction == .up { onTopMenuFocusRequest?() }
            }
            #endif
        } else if viewModel.isEmpty {
            EmptyStateView(
                icon: "tv",
                title: "No channels yet",
                subtitle: "Ask your server admin to add an HDHomeRun tuner and scan channels"
            )
            .accessibilityIdentifier("livetv-empty")
            #if os(tvOS)
            .focusable()
            .focused($focusedChannelId, equals: Self.placeholderFocusId)
            .onMoveCommand { direction in
                if direction == .up { onTopMenuFocusRequest?() }
            }
            #endif
        } else {
            VStack(spacing: 0) {
                tabSelector
                tabContent
            }
        }
    }

    private var tabSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LiveTVTab.allCases) { tab in
                    Button {
                        withAnimation(.easeInOut(duration: PrairieTheme.normalDuration)) {
                            selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tab.systemImage)
                            Text(tab.title)
                            if tab == .recordings, !viewModel.scheduledRecordings.isEmpty {
                                Text("\(viewModel.scheduledRecordings.count)")
                                    .font(.prairieCaption)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.prairieSurfaceElevated)
                                    .clipShape(Capsule())
                            }
                        }
                        .font(.prairieCaption)
                        .fontWeight(selectedTab == tab ? .semibold : .regular)
                        .foregroundColor(selectedTab == tab ? Color.prairieBackground : .prairieSecondaryText)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(selectedTab == tab ? Color.prairieOnSurface : Color.prairieSurfaceElevated)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("livetv-tab-\(tab.rawValue)")
                }
            }
            .padding(.horizontal, PrairieTheme.padding)
            .padding(.vertical, PrairieTheme.smallPadding)
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .guide:
            guideTab
        case .channels:
            channelsTab
        case .recordings:
            recordingsTab
        }
    }

    private var guideTab: some View {
        List {
            ForEach(viewModel.channels) { channel in
                guideChannelSection(channel)
                    #if os(tvOS)
                    .listRowBackground(Color.clear)
                    #else
                    .listRowBackground(Color.prairieSurface)
                    #endif
            }
        }
        .prairieGroupedListStyle()
        #if !os(tvOS)
        .scrollContentBackground(.hidden)
        #endif
        .accessibilityIdentifier("livetv-guide")
    }

    @ViewBuilder
    private func guideChannelSection(_ channel: PrairieLiveTVChannel) -> some View {
        Section {
            let programs = viewModel.programs(for: channel.id)
            if programs.isEmpty {
                Text("No guide data")
                    .font(.prairieCaption)
                    .foregroundStyle(Color.prairieSecondaryText)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(programs) { program in
                            guideProgramCard(program)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        } header: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(channel.displayNumber)
                    .font(.prairieHeadline)
                Text(channel.displayName)
                    .font(.prairieBody)
                Spacer(minLength: 8)
                Button {
                    Task { await play(channel) }
                } label: {
                    if startingChannelId == channel.id {
                        ProgressView()
                    } else {
                        Label("Watch", systemImage: "play.fill")
                    }
                }
                .disabled(startingChannelId != nil)
                #if os(tvOS)
                .focused($focusedChannelId, equals: channel.id)
                .onMoveCommand { direction in
                    if direction == .up,
                       channel.id == viewModel.channels.first?.id {
                        onTopMenuFocusRequest?()
                    }
                }
                #else
                .buttonStyle(.borderedProminent)
                .tint(Color.prairieAccent)
                #endif
            }
        }
    }

    private func guideProgramCard(_ program: PrairieLiveTVProgram) -> some View {
        let canRecord = program.stop > Date()
            && !program.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: 6) {
            Text(program.displayTitle)
                .font(.prairieCaption)
                .foregroundStyle(Color.prairieOnSurface)
                .lineLimit(2)
            Text(timeRange(program))
                .font(.prairieCaption)
                .foregroundStyle(Color.prairieSecondaryText)
            if canRecord {
                Button {
                    Task { await viewModel.scheduleRecording(program: program) }
                } label: {
                    Label("Record", systemImage: "record.circle")
                        .font(.prairieCaption)
                }
                .disabled(viewModel.isRecordingBusy)
                #if !os(tvOS)
                .buttonStyle(.bordered)
                #endif
            }
        }
        .frame(width: 160, alignment: .leading)
        .padding(10)
        .background(Color.prairieSurfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var channelsTab: some View {
        List {
            #if !os(tvOS)
            Section {
                TextField("Filter channels…", text: $channelFilter)
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                    .autocorrectionDisabled()
            }
            #endif
            Section("Channels") {
                ForEach(filteredChannels) { channel in
                    channelRow(channel)
                        #if os(tvOS)
                        .listRowBackground(Color.clear)
                        #else
                        .listRowBackground(Color.prairieSurface)
                        #endif
                }
            }
        }
        .prairieGroupedListStyle()
        #if !os(tvOS)
        .scrollContentBackground(.hidden)
        #endif
        .accessibilityIdentifier("livetv-channel-list")
    }

    private var filteredChannels: [PrairieLiveTVChannel] {
        let query = channelFilter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return viewModel.channels }
        return viewModel.channels.filter { channel in
            let haystack = "\(channel.displayNumber) \(channel.callsign) \(channel.name)".lowercased()
            return haystack.contains(query)
        }
    }

    private var recordingsTab: some View {
        List {
            recordingsSection(
                title: "Scheduled & in progress",
                emptyMessage: "Nothing scheduled yet. Pick a programme from the guide or channel list.",
                recordings: viewModel.scheduledRecordings
            )
            recordingsSection(
                title: "History",
                emptyMessage: "Completed and failed recordings will show up here.",
                recordings: viewModel.historyRecordings
            )
        }
        .prairieGroupedListStyle()
        #if !os(tvOS)
        .scrollContentBackground(.hidden)
        #endif
        .accessibilityIdentifier("livetv-recordings")
    }

    @ViewBuilder
    private func recordingsSection(
        title: String,
        emptyMessage: String,
        recordings: [LiveTVRecording]
    ) -> some View {
        Section(title) {
            if recordings.isEmpty {
                Text(emptyMessage)
                    .font(.prairieCaption)
                    .foregroundStyle(Color.prairieSecondaryText)
            } else {
                ForEach(recordings) { recording in
                    recordingRow(recording)
                        #if os(tvOS)
                        .listRowBackground(Color.clear)
                        #else
                        .listRowBackground(Color.prairieSurface)
                        #endif
                }
            }
        }
    }

    /// The words for a recording's status. The server sends a code; an unknown
    /// one shows with spaces and a capital instead of raw.
    private func recordingStatusLabel(_ status: String) -> String {
        switch status.lowercased() {
        case "pending": "Pending"
        case "scheduled": "Scheduled"
        case "recording", "in_progress": "Recording"
        case "completed": "Completed"
        case "failed": "Failed"
        case "cancelled", "canceled": "Cancelled"
        default: status.prefix(1).uppercased() + status.dropFirst().lowercased().replacingOccurrences(of: "_", with: " ")
        }
    }

    @ViewBuilder
    private func recordingRow(_ recording: LiveTVRecording) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(recording.title)
                    .font(.prairieBody)
                    .foregroundStyle(Color.prairieOnSurface)
                let channelLabel = viewModel.channel(for: recording.channelId)?.displayName
                    ?? recording.channelId
                Text("\(recordingStatusLabel(recording.status)) · \(channelLabel) · \(recordingTimeRange(recording))")
                    .font(.prairieCaption)
                    .foregroundStyle(Color.prairieSecondaryText)
            }
            Spacer(minLength: 8)
            if let contentId = playableLibraryItemId(from: recording) {
                Button {
                    router.presentPlayer(contentId: contentId)
                } label: {
                    Label("Play", systemImage: "play.fill")
                }
                #if !os(tvOS)
                .buttonStyle(.borderedProminent)
                .tint(Color.prairieAccent)
                #endif
            } else if recording.status.lowercased() == "scheduled"
                || recording.status.lowercased() == "pending" {
                let normalizedId = recording.id.trimmingCharacters(in: .whitespacesAndNewlines)
                Button(role: .destructive) {
                    recordingPendingCancel = recording
                } label: {
                    if viewModel.cancellingRecordingIds.contains(normalizedId) {
                        ProgressView()
                    } else {
                        Label("Cancel", systemImage: "xmark.circle")
                    }
                }
                .disabled(viewModel.cancellingRecordingIds.contains(normalizedId))
                #if !os(tvOS)
                .buttonStyle(.bordered)
                #endif
            }
        }
        .padding(.vertical, 4)
        .accessibilityIdentifier("livetv-recording-\(recording.id)")
    }

    private func playableLibraryItemId(from recording: LiveTVRecording) -> String? {
        guard recording.status.lowercased() == "completed" else { return nil }
        let id = recording.libraryItemId?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return id.isEmpty ? nil : id
    }

    private func recordingTimeRange(_ recording: LiveTVRecording) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .short
        let start = recording.start.map(formatter.string(from:)) ?? "?"
        let stop = recording.stop.map(formatter.string(from:)) ?? "?"
        return "\(start) – \(stop)"
    }

    @ViewBuilder
    private func channelRow(_ channel: PrairieLiveTVChannel) -> some View {
        let slot = viewModel.nowNextByChannel[channel.id] ?? LiveTVNowNext()
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(channel.displayNumber)
                    .font(.prairieHeadline)
                    .foregroundStyle(Color.prairieOnSurface)
                    .frame(minWidth: 44, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(channel.displayName)
                        .font(.prairieBody)
                        .foregroundStyle(Color.prairieOnSurface)
                    if channel.hd {
                        Text("HD")
                            .font(.prairieCaption)
                            .foregroundStyle(Color.prairieSecondaryText)
                    }
                }
                Spacer(minLength: 8)
                Button {
                    Task { await play(channel) }
                } label: {
                    if startingChannelId == channel.id {
                        ProgressView()
                    } else {
                        Label("Watch", systemImage: "play.fill")
                    }
                }
                .disabled(startingChannelId != nil)
                #if os(tvOS)
                .focused($focusedChannelId, equals: channel.id)
                .onMoveCommand { direction in
                    if direction == .up,
                       channel.id == filteredChannels.first?.id {
                        onTopMenuFocusRequest?()
                    }
                }
                #else
                .buttonStyle(.borderedProminent)
                .tint(Color.prairieAccent)
                #endif
            }

            if let now = slot.now {
                epgLine(label: "Now", program: now, allowRecord: true)
            } else {
                Text("Now — No guide data")
                    .font(.prairieCaption)
                    .foregroundStyle(Color.prairieSecondaryText)
            }
            if let next = slot.next {
                epgLine(label: "Next", program: next, allowRecord: true)
            }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private func epgLine(label: String, program: PrairieLiveTVProgram, allowRecord: Bool) -> some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(label) — \(program.displayTitle)")
                    .font(.prairieCaption)
                    .foregroundStyle(Color.prairieOnSurface)
                Text(timeRange(program))
                    .font(.prairieCaption)
                    .foregroundStyle(Color.prairieSecondaryText)
            }
            Spacer(minLength: 8)
            if allowRecord, !program.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button {
                    Task { await viewModel.scheduleRecording(program: program) }
                } label: {
                    Label("Record", systemImage: "record.circle")
                }
                .disabled(viewModel.isRecordingBusy)
                #if !os(tvOS)
                .buttonStyle(.bordered)
                #endif
            }
        }
    }

    private func timeRange(_ program: PrairieLiveTVProgram) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return "\(formatter.string(from: program.start)) – \(formatter.string(from: program.stop))"
    }

    private func play(_ channel: PrairieLiveTVChannel) async {
        startingChannelId = channel.id
        defer { startingChannelId = nil }
        do {
            let session = try await viewModel.startSession(for: channel)
            let raw = session.playableURLString
            guard !raw.isEmpty else {
                await viewModel.releaseSession(session.sessionId)
                viewModel.setStatusMessage("Live stream URL missing")
                return
            }

            let serverUrl = await PrairieAPI.shared.currentServerUrl()
            let accessToken = await TokenStore.shared.getAccessToken()
            let profileId = await TokenStore.shared.getProfileId()
            let resolved = LiveTVURLResolver.resolve(
                raw,
                serverBaseURL: serverUrl,
                accessToken: accessToken,
                profileId: profileId
            )
            guard resolved != nil else {
                await viewModel.releaseSession(session.sessionId)
                viewModel.setStatusMessage("Live stream URL missing")
                return
            }

            router.presentLivePlayer(
                sessionId: session.sessionId,
                streamURL: resolved,
                title: channel.displayName,
                isHLS: session.isHLS
            )

            if let note = session.note?.trimmingCharacters(in: .whitespacesAndNewlines),
               !note.isEmpty {
                viewModel.setStatusMessage(note)
            }
        } catch {
            viewModel.setStatusMessage(error.localizedDescription)
        }
    }

    #if os(tvOS)
    private static let placeholderFocusId = "__livetv-placeholder__"

    private func applyFocusRequest(_ request: Int) {
        guard request > 0 else { return }
        let focusChannels = selectedTab == .channels ? filteredChannels : viewModel.channels
        if let first = focusChannels.first?.id {
            focusedChannelId = first
        } else if viewModel.isLoading
            || viewModel.loadState == .idle
            || viewModel.error != nil
            || viewModel.isEmpty {
            focusedChannelId = Self.placeholderFocusId
        }
    }
    #endif
}
