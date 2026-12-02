# 0019. Draw the graph without Swift Charts

- Status: Accepted
- Date: 2026-12-02

## Context

The first graph used Swift Charts. The popover redraws it up to 15 times per second while it moves, and the menu bar renders a mini graph per connection with `ImageRenderer` for every new sample. Swift Charts builds all marks and its layout again for every frame, which took too much CPU time for a menu bar app that runs all day. Commit `b03b520` replaced it with a `Canvas`, but the reason lived only in a code comment.

The graph needs two mirrored areas, a baseline, and a smooth curve that adds no peaks. It shows no axes, no legend, and no grid, which are the parts Swift Charts is made for.

## Decision

- `TrafficGraph` draws the graph by hand in a `Canvas`: download above and upload below the baseline, each scaled to its own maximum.
- The curve uses Steffen's monotone interpolation (`Path.monotone`), so it neither cuts off nor adds peaks.
- The graph is clipped to its frame, because the oldest sample lies before the window.
- No audio graph for VoiceOver. The views around the graph describe the current rates.

## Consequences

- The graph costs little CPU time, also in the menu bar.
- Axes, hover values, and a longer history would have to be drawn by hand. If one of them comes (see `IDEAS.md`), this decision is reviewed again.
- The interpolation has its own unit tests (`MonotonePathTests`).
