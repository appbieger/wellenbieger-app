# WellenBieger

WellenBieger shows your internet traffic live in the macOS menu bar: upload and download of the last 20 seconds as a graph, read directly from your router instead of your Mac.

This app follows the appbieger Mac app standards: https://github.com/appbieger/mac-app-kit/blob/v1/STANDARDS.md (kit version 1). Read them at the start of every session. They cover language, technology, tests, screenshots, release, ADRs, and working rules. Rules in this file only add to them or, with an ADR, deviate from them.

Roadmap and scope: `docs/roadmap.md`. Architecture: `docs/architecture.md`. Decisions: `docs/adr/`.

Two principles apply to every change: keep it simple (KISS), and for logic, data, and bug fixes write the failing test first (TDD). Details: **Principles** in the standards.

## App-specific rules

- Core logic that needs unit tests: rate calculation from byte counters and rate fields (including counter resets and gaps), the 20-second sample window, the scale order (manual, then router, never auto-range in the MVP), each plugin's response parsing against recorded simulator fixtures, the connection state (connected, unreachable, unauthorized), and settings
- Test against the developer's own devices, with test addresses kept out of the repository.
- The MVP in `docs/roadmap.md` is binding. Everything else goes to `IDEAS.md`.
- Every plugin comes with recorded fixtures for the simulator. Fixtures never contain addresses, keys, MAC addresses, or other private data.
