# 0005. Open source under MIT, paid build in the Mac App Store

- Status: Accepted
- Date: 2026-12-01

## Context

A signed build with automatic updates is a convenience some users pay for. Others want to build, adapt, or extend the app themselves.

## Decision

- The source code is public on GitHub under the MIT License.
- A signed build is sold in the Mac App Store for a small one-time price.
- The name "WellenBieger" and the app icon aren't covered by the MIT License, as stated in the README.

## Consequences

- Anyone can build the app for free from source and contribute.
- Others may reuse the code, but not publish it under this name and icon.
- The repository must never contain credentials or private data.
