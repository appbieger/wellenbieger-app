# 0014. Read UniFi throughput from the official local API

- Status: Accepted
- Date: 2026-12-01

## Context

ADR 0010 reads the throughput from the undocumented legacy API and decides to switch as soon as the official Network Integration API provides it. The official API now has `GET /v1/sites/{siteId}/devices/{deviceId}/statistics/latest` with the fields `uplink.rxRateBps` and `uplink.txRateBps`. It's documented for every version of UniFi Network from 9.0.120 to 11.0.104.

A measurement on a UDM Pro on 2026-12-01 compared both APIs for ten minutes. They gave the same values, changed at the same times, and had the same pauses, in which the console doesn't update its values.

## Decision

- The UniFi plugin reads the throughput of the gateway from `/proxy/network/integration/v1/sites/{siteId}/devices/{deviceId}/statistics/latest`.
- Signing in lists the sites and the devices. The plugin takes the site with the internal reference `default`, or else the first one, and its first device with the feature `gateway`. A UDM Pro doesn't report this documented feature, so the plugin falls back to known model names.
- The sign-in stays the same: a local API key in the `X-API-Key` header, and a self-signed certificate only for the configured host after the user confirmed it.
- There is no fallback to the legacy API or its counters.
- The recordings keep only the fields the plugin reads and replace the IDs of the site and the device.

This supersedes [ADR 0010](0010-read-unifi-throughput-from-the-local-legacy-api.md).

## Consequences

- The endpoint is documented, so a firmware update is less likely to break it.
- UniFi Network 9.0.120 or later is required.
- The official API documents no bandwidth of the line. The user still has to enter it (ADR 0011).
- A new gateway model that neither reports the feature nor has a known name isn't found.
- The pauses of the console remain. The app shows them as missing values.
