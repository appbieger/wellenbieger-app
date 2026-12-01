# 0018. Make the demo a device

- Status: Accepted
- Date: 2026-12-01

## Context

Demo mode is a switch for the whole app: it hides the user's connections and shows recorded ones instead (ADR 0012, ADR 0017). Since the app has a list of connections, this is a second way to choose what it shows, with its own rules in the session, the settings, and the popover.

## Decision

- The demo is a plugin like the others. The user adds it as a connection. It needs no sign-in, no Keychain, and no network, and replays the recorded UniFi console, with a bandwidth that fits the recording.
- There's no demo mode any more. **Start demo** in the empty popover adds a demo connection. It's removed like any other connection.
- A demo connection runs next to real ones. Its graph carries a **Demo** badge, whatever its name.
- If the demo mode of an earlier version was on, its first start adds a demo connection.
- The UI tests run with a demo connection that only they create, not with the user's connections.
- The FRITZ!Box recording moves back to the unit tests.

This replaces demo mode in ADR 0012 and the point about demo mode in ADR 0017. The standards ask for a built-in offline demo mode for App Review, UI tests, and screenshots. The demo connection serves the same purpose.

## Consequences

- The session, the settings, and the popover lose their special cases.
- App Review adds a demo connection instead of turning on a switch. The review notes say so from the next version on.
- The connections of the user keep running while the demo runs.
