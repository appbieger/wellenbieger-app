# 0011. Scale the graph by manual setting, then router bandwidth

- Status: Accepted
- Date: 2026-12-01

## Context

The main question users ask the app is whether the line is full. An auto-range scale always fills the graph, so a nearly idle line looks as busy as a saturated one.

## Decision

The graph's maximum comes from, in this order:

1. A bandwidth the user set manually for the stream.
2. The bandwidth the router reports for the line.
3. Auto-range, only as a clearly marked fallback. Not part of the MVP.

The graph is a smooth area with light smoothing only, so short peaks stay visible. Download and upload use fixed WellenBieger colors, not the router vendor's colors.

## Consequences

- A full graph always means a full line.
- If the router reports no bandwidth, the user has to enter one in the MVP.
