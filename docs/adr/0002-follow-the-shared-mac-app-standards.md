# 0002. Follow the shared Mac app standards

- Status: Accepted
- Date: 2026-12-01

## Context

appbieger builds several Mac apps. Copying guidelines, workflows, and release scripts into each app leads to diverging versions and repeated work.

## Decision

- The app follows [mac-app-kit STANDARDS.md](https://github.com/appbieger/mac-app-kit/blob/v1/STANDARDS.md), major version 1.
- CI and release use the kit's reusable workflows (`@v1`) and its shared Fastfile (`~> 1.0`).
- ADRs 0003 to 0008 record the standard decisions for this app. App-specific ADRs start at 0009.
- Deviations from the standards need an ADR in this repository.

## Consequences

- Fixes to the pipeline reach this app without changes here.
- A breaking change in the kit only arrives after switching to a new major version on purpose.
- The build depends on the public `appbieger/mac-app-kit` repository.
