# 0016. Read FRITZ!Box throughput through IGD

- Status: Accepted
- Date: 2026-12-01

## Context

The MVP in `docs/roadmap.md` ships only the UniFi plugin. The next version after 1.0.0 adds a FRITZ!Box plugin.

A FRITZ!Box has two documented interfaces with WAN traffic: TR-064, which needs a sign-in, and the UPnP Internet Gateway Device (IGD), which doesn't. Both answer encrypted on port 49443 with a self-signed certificate. Measured for one minute each on a FRITZ!Box 5530 Fiber with FRITZ!OS 8.25 on 2026-12-01:

| Source | Sign-in | Changes every | Notes |
| --- | --- | --- | --- |
| IGD `GetAddonInfos` counters | no | 3.0 s (2.7 to 3.3) | 64 bits, both directions in one answer |
| IGD `GetAddonInfos` rates | no | 5.0 s (4.8 to 5.2) | |
| TR-064 `X_AVM-DE_GetOnlineMonitor` | yes | 4.9 s (4.6 to 5.3) | Rates and bandwidth in one answer |
| TR-064 `GetTotalBytesReceived` | yes | 3.0 s | 32 bits, one request per direction |

For the rates and counters, TR-064 needs a user with the right to change the settings of the box. `Layer1DownstreamMaxBitRate` is in kbit/s in TR-064 and in bit/s in IGD on the same box.

## Decision

- The plugin reads `NewX_AVM_DE_TotalBytesReceived64` and `NewX_AVM_DE_TotalBytesSent64` from `GetAddonInfos` of the IGD service `WANCommonInterfaceConfig:1`, and the bandwidth from its `GetCommonLinkProperties` while signing in.
- The sign-in is only an address, without a password. All requests use HTTPS, on port 49443 unless the address names another port. The user confirms the certificate, which is then pinned like the UniFi console's.
- A plugin says how often it's polled. The FRITZ!Box plugin is polled every 0.25 seconds, because the time at which a new counter value is first seen counts as the time of the value: polling once per second would change a rate over three seconds by up to a third.
- A stream with counters isn't stale before seven seconds without a new value, the same as a stream with rates.
- The app knows the plugins by an enumeration. The settings choose one, and each keeps its credentials in its own Keychain item. The app still shows one connection at a time.
- A recording may hold strings, not only JSON, and maps `path#action` to SOAP responses, because every action of a service has the same path.

## Consequences

- There's no password to store, send, or leak. Anyone in the same network can read these values from the box anyway.
- The box has to transmit status information over UPnP, which the user can turn off. Without it, the app reports no connection.
- The values arrive every three seconds, so the graph has about seven points in 20 seconds.
- A counter that starts again with a new internet connection gives a short gap, as for every plugin.
- A FRITZ!OS without the 64-bit counters (documented since 2017) isn't supported.
- Only the FRITZ!Box 5530 Fiber was measured. Other models are community-supported, without warranty.
