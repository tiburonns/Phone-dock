# Native dashboard

Phone Dock's native iOS/iPadOS dashboard is an additional surface alongside the existing Dock and Controls tabs. It does not replace the current connection flow or embed PhoneBox's Android web panel.

## Available cards in this increment

- Connection status and connection detail.
- Active application reported by the paired computer.
- Current volume and a mute/unmute action.
- Display brightness when the paired computer reports a value.
- Up to three recent applications, with launch actions.
- Copy, paste, minimize and full-screen shortcuts.

The dashboard is built with SwiftUI and uses the existing authenticated Phone Dock protocol v3. It does not introduce a second pairing system, a WebView dependency, cloud services, or new permissions. Widget visibility and order are stored locally on the iPhone/iPad.

## Current data boundary

The shared state now carries an optional `telemetry` object inside the existing authenticated v3 state response. Older clients can ignore the additional JSON fields, and the new iOS model still decodes older host states that omit telemetry. The current collectors report CPU utilization, physical memory use and the home/system volume on macOS; Windows reports CPU, physical memory, the system drive and aggregate network throughput. CPU utilization needs a second sample before a percentage is available. GPU utilization and temperatures are explicitly unavailable on both platforms; macOS network rates are collected from active non-loopback interface byte counters after a baseline sample; the first sample is intentionally unavailable. Missing samples remain `null` rather than being fabricated. The dashboard marks samples older than 15 seconds as stale.

Brightness remains optional because some computers/displays do not report a controllable value. Recent apps are only available when the desktop companion returns them.

## Next engineering increments

1. **Implemented:** add an optional telemetry object to authenticated protocol v3 state responses; older payloads still decode and older clients can ignore the added fields.
2. **Initial collectors implemented:** macOS CPU, physical memory and home-volume storage; Windows CPU, physical memory, system-drive storage and aggregate network rates.
3. **Implemented:** the iOS dashboard keeps a rolling in-memory window of up to 60 host samples and draws compact CPU, memory, storage and network sparklines. The history is not persisted. **Next:** configurable sampling, source metadata, freshness policy and privacy controls.
4. **Next:** GPU-provider adapters (including AMD where supported) and temperature sensors; report unavailable until a reliable provider exists.
5. **Implemented:** macOS network throughput from active non-loopback interfaces. **Next:** native charts, alert rules, configurable refresh rates and Shortcuts/App Intents actions.
6. **Implemented in this increment:** English/Spanish labels and compatibility tests for legacy state payloads and optional telemetry fields.

## Validation status

CI passed on an earlier revision for XcodeGen, macOS tests, iOS/macOS Release builds, Windows and protocol interoperability. The current telemetry revision's CI is queued/in progress; these changes are not claimed as compiled until that run completes. No physical iPhone/iPad or end-to-end macOS/Windows host validation has been performed. Do not treat this increment as TestFlight-ready.


## iOS-native integration beyond the Android client

The iOS app now exposes an App Shortcut / Siri phrase to open the native dashboard. The intent only changes the requested launch destination; it does not send a remote command or bypass pairing. The app consumes the request when it becomes active and selects the Dashboard tab.

Additional iOS-first opportunities to evaluate after telemetry is available:

- App Intents for safe remote actions (mute, launch a saved action, switch a profile) with explicit pairing checks.
- Home Screen and Lock Screen widgets for last-known state, freshness indicators and deep links; widgets must not imply live updates while iOS suspends the app.
- Shortcuts automations for connection events, named profiles and user-confirmed macros.
- Focus filters to switch dashboard layouts for work, gaming, streaming or meetings.
- Native charts, haptics, accessibility actions and VoiceOver summaries.
- Local clipboard history with opt-in, retention limits and per-app exclusions.
- Multi-computer workspaces, per-host dashboards and connection-quality diagnostics.

These are roadmap candidates, not shipped capabilities. Background telemetry and remote notifications need a separate design because iOS does not permit an ordinary app to keep a permanent LAN socket alive while suspended.

## PhoneBox capability-parity roadmap

The source project’s Android panel covers more than a monitoring dashboard. The following inventory is the target scope; none of these rows should be interpreted as implemented by this initial native dashboard increment.

| PhoneBox area | Target native iOS/iPadOS capability | Status |
|---|---|---|
| PC monitoring | CPU, GPU, memory, disk, network throughput, latency/ping, charts, GPU details and process controls | Planned; requires desktop collectors and a versioned telemetry contract |
| AI quotas | Provider usage, quota reset times and burn-rate estimates | Planned; provider availability and local credential handling must be audited |
| AI sessions | Claude Code, Codex, OpenCode, Cursor and other supported local sessions; model, token and timing details | Planned; host-side adapters required |
| AI interaction | Permission prompts, approval/deny flows, questions and end-of-turn replies | Planned; security review and explicit user confirmation required |
| Developer workflow | GitHub review and CI status, local LLM router status | Planned; optional integrations, not mandatory accounts |
| Control Deck | App/URL launch, key combinations, macros, app audio, microphone, media, OBS and system controls | Partial overlap with existing Phone Dock actions; expand through typed capabilities |
| Everyday tools | Now Playing, radio, clock, weather, calendar, notes, checklists, Pomodoro and timers | Planned; iOS-native equivalents preferred |
| Automation | Webhook values/notifications, MQTT, Home Assistant and host activity rules | Planned; local-network security and allowlists required |
| Pages and templates | Multiple dashboards, visual grid editor, resizing, saved templates and stacked widgets | Planned; initial increment only supports card visibility and ordering |

## Compatibility and optimization rules

- Extend the wire protocol through explicit capability negotiation and versioned optional payloads; do not silently change the meaning of protocol v3 messages.
- Keep the iOS dashboard native. Share data contracts and capability identifiers, not Android views or Android bridge APIs.
- Use adaptive sampling: fast updates for foreground controls, slower sampling for expensive sensors, and no unbounded history buffers.
- Every metric needs a source, unit, sample timestamp and availability state. Show stale/unavailable rather than inventing or carrying forward misleading values.
- Hardware-specific sensors must be provider adapters. AMD, NVIDIA, Intel and Apple Silicon do not expose identical telemetry.
- Process termination, AI approval, macros and other consequential actions require clear confirmation and a narrow allowlist.
- Make optional integrations opt-in; keep tokens in the platform credential store and never forward secrets to the phone's Web content.
- Test LAN reconnect, multiple hosts, suspended/resumed iOS behavior, battery impact, memory limits and protocol interoperability on both desktop platforms.

The dashboard remains available in both orientations on iPad. The existing landscape Quick Dock takeover is retained for iPhone only, so it does not hide the iPad dashboard when the tablet is rotated.

## Reference project

Feature research is based on the public [PhoneBox repository](https://github.com/ersinkoc/phonebox). This Phone Dock implementation is native SwiftUI and reuses Phone Dock's own protocol, agents, visual identity and security model; it does not embed or copy PhoneBox's Android panel assets.

On iPhone, the established landscape Quick Dock remains the default. If Dashboard is already selected (or opened through the Siri shortcut), the native dashboard stays visible after rotation.
