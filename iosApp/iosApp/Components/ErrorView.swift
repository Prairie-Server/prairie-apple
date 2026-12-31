import SwiftUI

/// Error screen with status-aware copy and recovery buttons.
///
/// `onGoBack` and `onSignOut` fall back to the ambient `AppRouter`, so call
/// sites normally only supply `onRetry`. `onGoBack` auto-hides at the root
/// of the navigation stack; inside an open detail card it steps back in the
/// card, or closes the card from its first page. Pass an explicit closure to
/// override either.
struct ErrorView: View {
    @Environment(\.locale) private var locale
    let state: ErrorState
    var onRetry: (() -> Void)? = nil
    var onGoBack: (() -> Void)? = nil
    var onSignOut: (() -> Void)? = nil
    var onManageServers: (() -> Void)? = nil
    #if os(tvOS)
    /// Incremented by a parent shell when handing focus down into this error
    /// state so the primary recovery button claims focus cleanly.
    var primaryFocusRequest: Int = 0
    /// Called only when the user presses Up from the primary (top) button,
    /// leaving native vertical navigation intact between secondary buttons.
    var onMoveUpFromPrimary: (() -> Void)? = nil
    @FocusState private var isPrimaryFocused: Bool
    /// Hit testing alone leaves these buttons focusable behind an open
    /// top-bar menu, so they would keep focus from it.
    @Environment(\.isTVPageBehindMenu) private var isBehindMenu
    #endif

    @Environment(AppRouter.self) private var router

    var body: some View {
        #if os(tvOS)
        VStack(spacing: PrairieTheme.padding) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 72))
                .foregroundStyle(Color.prairieError)

            Text(Self.headlineResource(for: state))
                .font(.prairieHeadline)
                .foregroundStyle(Color.prairieOnSurface)
                .multilineTextAlignment(.center)

            Text(state.message)
                .font(.prairieBody)
                .foregroundStyle(Color.prairieSecondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, PrairieTheme.largePadding)

            actionCluster
                .disabled(isBehindMenu)
                .padding(.top, PrairieTheme.smallPadding)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #else
        ContentUnavailableView {
            Label {
                Text(Self.headlineResource(for: state))
                    .foregroundStyle(Color.prairieOnSurface)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.prairieError)
            }
        } description: {
            Text(state.message)
                .foregroundStyle(Color.prairieSecondaryText)
        } actions: {
            actionCluster
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #endif
    }

    private var actionCluster: some View {
        VStack(spacing: PrairieTheme.smallPadding) {
            if let primary = primaryAction {
                Button(primary.title, systemImage: primary.systemImage, action: primary.run)
                    .prairiePrimaryButton()
                    #if os(tvOS)
                    .fixedSize()
                    .focused($isPrimaryFocused)
                    .onMoveCommand { direction in
                        if direction == .up { onMoveUpFromPrimary?() }
                    }
                    .onChange(of: primaryFocusRequest, initial: true) { _, request in
                        guard request > 0 else { return }
                        isPrimaryFocused = true
                    }
                    #else
                    .frame(minWidth: 200)
                    #endif
            }
            ForEach(Array(secondaryActions.enumerated()), id: \.offset) { _, action in
                Button(action.title, systemImage: action.systemImage, action: action.run)
                    #if os(tvOS)
                    .buttonStyle(.prairieFlat)
                    #else
                    .buttonStyle(.plain)
                    #endif
                    .foregroundStyle(Color.prairieSecondaryText)
                    .font(.prairieBody)
                    .padding(.top, 4)
            }
        }
    }

    nonisolated static func headlineResource(for state: ErrorState) -> LocalizedStringResource {
        if state.updateRequirement != nil { return .shellErrorViewUpdateRequired }
        if state.isAuthFailure { return .shellErrorViewSessionExpired }
        if state.isForbidden { return .shellErrorViewNotAllowed }
        if state.isNotFound { return .shellErrorViewNotFound }
        return .statusErrorGeneric
    }

    // MARK: - Action selection

    enum Recovery: Equatable { case signInAgain, goBack, tryAgain }

    struct RecoveryPlan: Equatable {
        let primary: Recovery?
        let secondary: [Recovery]
    }

    /// Which recovery actions a state offers. Only a 401 offers sign-in; a
    /// 403 or 404 prefers leaving the screen, since retrying rarely helps.
    nonisolated static func recoveryPlan(for state: ErrorState, canRetry: Bool, canGoBack: Bool) -> RecoveryPlan {
        if state.isAuthFailure {
            return RecoveryPlan(primary: .signInAgain, secondary: canRetry ? [.tryAgain] : [])
        }
        if state.isNotFound || state.isForbidden, canGoBack {
            return RecoveryPlan(primary: .goBack, secondary: canRetry ? [.tryAgain] : [])
        }
        if canRetry { return RecoveryPlan(primary: .tryAgain, secondary: []) }
        if canGoBack { return RecoveryPlan(primary: .goBack, secondary: []) }
        return RecoveryPlan(primary: nil, secondary: [])
    }

    private struct Action {
        let title: LocalizedStringResource
        let systemImage: String
        let run: () -> Void
    }

    /// Inside an open detail card, Back steps out of a page pushed in the
    /// card, and on the card's own page it closes the card. It never touches
    /// the stack behind the card.
    private var resolvedOnGoBack: (() -> Void)? {
        if let onGoBack { return onGoBack }
        #if os(iOS)
        if router.presentedItemDetail != nil {
            return router.itemDetailPath.isEmpty
                ? { router.dismissItemDetail() }
                : { router.goBackInItemDetail() }
        }
        #endif
        return router.path.isEmpty ? nil : { router.goBack() }
    }

    private var resolvedOnSignOut: () -> Void {
        onSignOut ?? { router.signOutAfterSessionExpired() }
    }

    private var plan: RecoveryPlan {
        // Only read the ambient router when going back can change the plan, so
        // a retryable error renders without one (Prairie's ViewInspector tests).
        let goBackMatters = state.isNotFound || state.isForbidden || onRetry == nil
        return Self.recoveryPlan(for: state, canRetry: onRetry != nil,
                                 canGoBack: goBackMatters && resolvedOnGoBack != nil)
    }

    private var primaryAction: Action? {
        plan.primary.flatMap(action(for:))
    }

    private var secondaryActions: [Action] {
        var actions: [Action] = []
        if let onManageServers {
            actions.append(Action(title: .shellErrorViewManageServers, systemImage: "server.rack", run: onManageServers))
        }
        actions.append(contentsOf: plan.secondary.compactMap(action(for:)))
        return actions
    }

    private func action(for recovery: Recovery) -> Action? {
        switch recovery {
        case .signInAgain:
            return Action(title: .settingsAccountsSignInAgain, systemImage: "person.crop.circle", run: resolvedOnSignOut)
        case .goBack:
            return resolvedOnGoBack.map { Action(title: .playerGoBack, systemImage: "chevron.backward", run: $0) }
        case .tryAgain:
            return onRetry.map { Action(title: .shellErrorViewTryAgain, systemImage: "arrow.clockwise", run: $0) }
        }
    }
}
