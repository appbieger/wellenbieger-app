# 0006. Handle feedback and support through GitHub only

- Status: Accepted
- Date: 2026-12-01

## Context

The project is run by one person who wants to keep direct support work to a minimum. Feedback should be public, searchable, and in one place. Hardware the developer doesn't own can't be tested.

## Decision

- Bugs and feature requests go to GitHub Issues, with templates for both.
- Setup questions go to GitHub Discussions.
- The app has a **Give feedback** menu item that opens a new issue with the app and macOS versions filled in.
- There is no email support. Devices and services the developer can't test are marked as community-supported, without warranty.

## Consequences

- Users find answers to known problems themselves.
- Users without a GitHub account need one to give feedback.
