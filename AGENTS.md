# Prairie Apple

SwiftUI code lives in `iosApp/iosApp/`, tests in `iosApp/Tests/` and Top Shelf
in `iosApp/TopShelf/`. Keep changes scoped to the task. Check the server
contract for playback, sign-in and shared models.

## Build and test

For bug fixes, proceed without asking to open an issue. Link an existing
report when relevant. Apply submission rules to the pull request author.
Check [coordination requirements](CONTRIBUTING.md#before-you-start) for
shared contracts and large refactors.

Edit `iosApp/project.yml` and run `cd iosApp && xcodegen generate` after
target, source layout or signing changes. Preserve bundle IDs and keychain
groups. Keep local signing overrides, keys, team identifiers and Match
URLs out of git.

On a Mac, follow the [Xcode instructions](CONTRIBUTING.md#validate-your-change).
From Linux, use [mac-builder](docs/mac-builder.md).
Reuse the task’s simulator and signing entitlements. Unsigned builds prove
compilation only. Resolve routine build problems and ask before risking
protected state or choosing an ambiguous target. Build and run focused
XCTest checks for affected platforms.

To reach a screen, play an exact file or track, or change a setting on a running
Debug build, use [`scripts/prairie-app`](docs/agent-automation.md) before taps.

Read [tvOS focus](docs/tvos-focus.md) before editing tvOS navigation, menus,
grids or custom controls. Use a stable native focus graph or a single
composite owner. Avoid manual directional changes on top of row focus.

Use focused XCTest cases for meaningful behavior and rendered checks for visual
changes. Repeat checks when code changes, a check fails or a risk remains.

## Cross-client parity

Prairie has four clients: Apple (this repository), Android (`prairie-android`), Roku
(`prairie-roku`), and Web (`prairie-server`, under `web/`). A feature, fix, or other
change a user can notice in one client is not done until each other client has
been handled or ruled out. The change's author owns this, whether a person or
an agent.

For each other client:

- Rule it out when the change is specific to this platform (a tvOS focus fix,
  a Mac menu command), the other client already behaves correctly, or the
  feature is outside that client's scope (for example Roku's deferred features
  in `prairie-roku/docs/spec.md`, or ebooks on a TV client). Note the reason.
- Otherwise, open an issue in that client's repository at minimum. Search its
  issues first and add to an existing one rather than filing a duplicate. Title
  it `Parity: <behavior> (from Prairie-Server/prairie-apple#NNN)`, describe what users
  should get, link this pull request, and point to the code that implements it
  here. A parity issue follows up work already in review or merged, so it goes
  in Issues, not Discussions → Ideas.
- Also open a pull request there when you can build and verify that client and
  its contribution rules let you open one. Link it from the issue.

Open parity issues when this pull request opens, so each one can link it. List
the outcome on the pull request's `Other clients:` line, one entry per client:
`Other clients: Android Prairie-Server/prairie-android#NNN; Roku N/A (tvOS-only focus fix); Web Prairie-Server/prairie-server#NNN`.

Agents open the parity issues without asking and apply the Writing rules below
to them. Ask the developer before opening a pull request in another
repository; approval to open one here does not cover the others.

## Build, Test, and Development Commands

- `cd iosApp && xcodegen generate` regenerates `Prairie.xcodeproj` from `project.yml`; do this after target or source layout changes.
- Use the `mac-builder` skill's local simulator helper for iOS/tvOS build, boot,
  install, launch, and verification. Reuse the task's established simulator and
  preserve signing and keychain entitlements for authenticated runs.
- Use scheme `PrairieTV` with a tvOS simulator destination for tvOS builds.
- Use scheme `PrairieMac` with `platform=macOS` for macOS builds.

Follow `mac-builder` host routing for local and remote builds. Simulator boot and
reasonable build recovery are part of an authorized run; ask only for an ambiguous
target or a change that would lose protected state. Unsigned compilation with
`CODE_SIGNING_ALLOWED=NO` is compile-only evidence; do not install that artifact
for an authenticated run. See `docs/mac-builder.md` for setup and background.

## Coding Style & Naming Conventions

Use Swift 5 and SwiftUI naming conventions. Types use `PascalCase`; functions and properties use `camelCase`. Keep platform-specific code under the existing `iOS`, `tvOS`, or `macOS` folders and update `project.yml` instead of hand-editing generated `.xcodeproj` files. Use the Prairie bundle IDs, App Group, keychain group, and signing variables defined under `iosApp/Signing/`.

For tvOS focus work, read `docs/tvos-focus.md` before editing navigation,
menus, grids, or custom controls. Prefer a stable native focus graph or a
single composite focus owner; do not mix row-level focusable controls with
manual directional focus mutation.

## Testing Guidelines

Apple tests use XCTest under `iosApp/Tests/`. Add focused regression tests when
they meaningfully protect changed behavior; use rendered checks for visual changes.
Avoid tests that only mirror wording or implementation. Run relevant checks while
iterating and complete repository-required gates at their stated milestone.
Broaden or repeat testing only for new changes, failures, or unresolved risks.

## Writing

Run a final readability pass on every human-facing issue, pull request,
document, or status update.

- Lead with the outcome.
- Use concrete, plain language and active voice.
- Cut filler, stock framing, repetition, and promotional claims.
- Preserve meaning, evidence, citations, uncertainty, and established
  terminology.
- Never rewrite exact quotations, commands, logs, identifiers, API names, or
  contractual language.
- Match the tone to the audience and use only formatting that improves
  readability.

## Pull requests

Never create a pull request unless the developer explicitly asks for one.

Use a Conventional Commit title in plain language. Start the body with the
problem, explain the solution next, and end with the required AI disclosure,
including the exact model identifier, agent harness, and any other AI tooling.
Include repository-required issue links, validation evidence, risks, and
follow-up work.

- Keep one concern per pull request. Split changes that solve independent
  problems or can be reviewed and shipped separately.
- A feature (`feat`) pull request from someone without triage or write access
  must link an issue in the same repository labeled `accepted`; the
  contribution-gate workflow closes it otherwise. Pull requests from people who
  have never had one merged in a Prairie repository are closed the same way, even
  when a maintainer asked for them; the maintainer then reopens them. For
  anyone without triage or write access, the gate also closes drafts, and the
  evidence-deadline workflow closes a pull request whose `Evidence` check still
  asks for evidence 24 hours after it opens, so open it ready for review and
  publish evidence right away. Feature ideas go in Discussions → Ideas, not
  issues.
- Every pull request must include evidence. One that changes what a user sees
  shows the change, as
  [Show visible changes](CONTRIBUTING.md#show-visible-changes) defines. That
  covers UI and UX changes and changes to which items appear or what they show,
  such as search results, home sections, recommendations, sorting, filtering,
  metadata, or artwork. Use before-and-after captures of the same screen with the
  same data, and a short recording when motion, timing, or focus matters.
  Capture each device the change can reach: iPhone, iPhone Duo (folded and
  open), iPad, Mac, and Apple TV, or say why a device is unaffected. A change
  nobody sees shows the steps run, the build or commit, and trimmed test results.
- Attach evidence on GitHub under the PR body's Evidence heading, or publish it
  with `npx @prairie-server/evidence publish <folder> --pr <number>` and put its
  `Evidence:` link there. Only Prairie maintainers and the pull request's author can
  open a published page. GitHub has no API for attaching images to a pull
  request, so an agent either publishes with the CLI or gives the developer the
  captures to attach. Check media for private information before it goes on
  GitHub. When publishing exits 4, ask the developer to run
  `npx @prairie-server/evidence login`; never approve that login or read the saved
  key. Never commit PR-only assets such as `.github/pr-assets/`.
- When babysitting a pull request, poll checks and review comments created
  after the last push. Verify bot findings against the source, fix real issues,
  and dismiss false positives with a written reason. Remain quiet when nothing
  new has appeared. Stop when the latest commit is green.

ViewInspector (`https://github.com/nalexn/ViewInspector`) is linked to the `PrairieTests` target only (see `iosApp/project.yml`). Use it sparingly for high-risk SwiftUI screens where empty/loading/error affordances must not regress — for example Live TV channel list states — not as a default for every view. Prefer decoder and pure-logic unit tests for Networking and ViewModel code.

CI enforces a 95% line-coverage gate over unit-testable `/Networking/` code via
`scripts/check-xccov-coverage.sh` (not overall app UI coverage). The default
include is `/Networking/`; live HTTP / session modules that need a real server
(PrairieAPI, HTTPClient, PrairieAI, DiagnosticsAPI, ConnectionMonitor,
FramedJSONSession, Overlay/Playback/Profile prefs stores, AICapabilities,
ImageSizeCapability, ServerIdentityResolver, and feature-store refreshers
including SubtitleProvidersStore) are excluded from the scoped percentage. Models,
persistence (`ServerRegistry` / `TokenStore`), frame codecs, and
`ResponseCache` are in scope — expand PrairieTests rather than narrowing the
gate back to a handful of files.

## Security & Configuration Tips

Do not commit local signing overrides. Start from `iosApp/Signing/Local.xcconfig.sample`, create `iosApp/Signing/Local.xcconfig`, and regenerate with XcodeGen after signing changes. Keep App Store Connect keys, Match repo URLs, and team identifiers in environment variables only.
