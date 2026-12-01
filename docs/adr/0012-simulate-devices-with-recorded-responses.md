# 0012. Simulate devices with recorded responses

- Status: Accepted
- Date: 2026-12-01

## Context

Plugins talk to hardware the CI runner doesn't have, and third-party plugins will target hardware the developer doesn't own. App Review, UI tests, and screenshots also need a live-looking graph without a real router.

## Decision

- Every plugin ships recorded responses of its device as fixtures. A simulator replays them in place of the network.
- Unit tests run each plugin against its fixtures and check the values it derives.
- Demo mode uses the simulator, so App Review sees a live graph without a UniFi console.
- Screenshot UI tests run in demo mode.
- An optional test target runs the plugins against the developer's real devices at home. It reads the addresses and keys from the environment and never runs in GitHub Actions.
- Fixtures contain no addresses, keys, MAC addresses, or other private data.

## Consequences

- Plugins for devices nobody on the project owns are still tested on every push.
- The simulator can't detect a changed vendor API. Only the optional real-device test can.
- Recording fixtures takes a small tool or script per plugin.
