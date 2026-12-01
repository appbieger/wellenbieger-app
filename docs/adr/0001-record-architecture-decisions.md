# 0001. Record architecture decisions

- Status: Accepted
- Date: 2026-12-01

## Context

The app is built largely with AI coding assistants across many short sessions. Decisions made in one session are easily lost or silently reversed in the next.

## Decision

We record every decision that affects architecture, dependencies, security, or distribution as an ADR in `docs/adr/`, numbered in sequence and written in English with the sections Status, Context, Decision, and Consequences. An accepted ADR is never rewritten. A new ADR supersedes it.

## Consequences

- Every session can read why the code looks the way it does.
- Changing an earlier decision takes a new ADR and an explicit approval.
