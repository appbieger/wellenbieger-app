# 0008. Release with the shared fastlane pipeline

- Status: Accepted
- Date: 2026-12-01

## Context

Every release needs a signed build, screenshots in two languages, and App Store texts. Doing this by hand in App Store Connect is slow and error-prone.

## Decision

- App Store texts live in `fastlane/metadata/` for German and English, with demo-mode notes for App Review.
- `ScreenshotUITests` captures the user guide screenshots in demo mode. CI commits them to `docs/screenshots/`.
- App Store screenshots are composed on a Retina Mac into `fastlane/store/` and committed after a visual check.
- A tag such as `v1.0.0` starts the kit's reusable `release.yml`. It builds, signs, and uploads through the shared Fastfile.
- Submitting for review stays a manual step. Signing material and the API key are GitHub secrets in the `app-store` environment.

## Consequences

- A release takes one tag and one click.
- App Store texts are reviewed and versioned like code.
- The release depends on fastlane and on GitHub-hosted macOS runners.
