# Architecture


## Core model

`WellenBieger/Core` holds the logic without UI (see [ADR 0009](adr/0009-model-connections-trees-and-streams.md)):

- A `Connection` is one sign-in with one plugin. It has a state and a tree of `StreamNode`s, whose leaves are `Stream`s.
- A plugin delivers a `Reading` per stream: either a rate from the device or byte counters.
- `RateCalculator` turns readings into `Sample`s with download and upload in bits per second. It skips counter resets, clock changes, and gaps of more than five seconds, so a gap shows no value instead of a wrong one. The stream's point of view decides which direction is download.
