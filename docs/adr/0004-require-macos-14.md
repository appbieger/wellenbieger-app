# 0004. Require macOS 14 Sonoma or later

- Status: Accepted
- Date: 2026-12-01

## Context

Older macOS versions lack parts of the modern SwiftUI APIs. Supporting them means version checks and alternative code paths.

## Decision

The deployment target is macOS 14 Sonoma. The app uses `MenuBarExtra`, the Observation framework (`@Observable`), and `SettingsLink` without fallbacks.

## Consequences

- One code path, no availability checks for these APIs.
- Macs that can't run macOS 14 can't use the app.
