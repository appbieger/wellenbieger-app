# 0007. Run automated tests, coverage, and snapshot tests on every push

- Status: Accepted
- Date: 2026-12-01

## Context

Automated tests are the safety net that catches regressions an AI coding session introduces without noticing. A fixed coverage percentage tends to produce tests that only exist to hit the number.

## Decision

- Unit tests cover the core logic listed in `CLAUDE.md`.
- UI tests run the main flows in demo mode.
- Snapshot tests compare the app's own views against reference images in light and dark mode, German and English, using swift-snapshot-testing as a test-only dependency.
- The kit's reusable `tests.yml` runs all tests on every push to `main` and reports coverage in the job summary.
- No fixed overall percentage. Coverage of the core logic must not drop.

## Consequences

- Regressions show up before a release.
- Intended UI changes need reference images recorded on the CI runner's macOS version.
