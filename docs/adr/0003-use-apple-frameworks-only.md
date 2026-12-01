# 0003. Use Apple frameworks only

- Status: Accepted
- Date: 2026-12-01

## Context

The app is small and maintained by one person. Every third-party dependency adds updates, license checks, and supply-chain risk.

## Decision

The app uses Swift, SwiftUI, and Apple frameworks only. A third-party dependency in the app needs a new ADR. Test-only and build-only tools, such as swift-snapshot-testing and fastlane, don't ship with the app and are allowed.

## Consequences

- No package management overhead and no third-party licenses in the app.
- Some features take more code than with a library.
