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

The current shared state model only transports volume, mute, brightness and the frontmost application. It does not yet expose CPU/GPU utilization, temperatures, memory pressure, disk health, network throughput, process lists, AI coding sessions, or historical telemetry. Those metrics must not be shown as live until the desktop agents collect them and a versioned protocol extension transports them.

Brightness remains optional because some computers/displays do not report a controllable value. Recent apps are only available when the desktop companion returns them.

## Next engineering increments

1. Define a versioned telemetry snapshot and capability negotiation without breaking protocol v3 clients.
2. Add macOS collectors using supported APIs and Windows collectors using documented performance counters / hardware-provider interfaces.
3. Add bounded history buffers, sampling policy, stale-data timestamps and privacy controls.
4. Add GPU-provider adapters (including AMD where supported) rather than assuming every GPU exposes the same sensors.
5. Add native charts, alert rules, configurable refresh rates and Shortcuts/App Intents actions.
6. Add localization entries and automated UI/model tests before promoting the dashboard from preview.

## Validation status

Source-level changes are committed on the feature branch. A successful Xcode build, simulator run, physical-device run and end-to-end agent test have not been performed in this environment. Do not treat this increment as a TestFlight-ready release.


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
