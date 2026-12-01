# 0010. Read UniFi throughput from the local legacy API

- Status: Superseded by [0014](0014-read-unifi-throughput-from-the-official-local-api.md)
- Date: 2026-12-01

## Context

UniFi has a cloud Site Manager API, an official local Network Integration API, and an undocumented local legacy API used by its own web interface. Only the legacy API is known to provide live throughput. A prototype in `prototype/unifi` reads it from a UDM Pro.

## Decision

- The UniFi plugin reads `/proxy/network/api/s/<site>/stat/health` (fields `rx_bytes-r` and `tx_bytes-r` of the `www` or `wan` subsystem) and, as a fallback, the gateway's byte counters from `stat/device`.
- It authenticates with a local API key from **Settings > Control Plane > Integrations**, sent as the `X-API-Key` header. No user name or password.
- It trusts the console's self-signed certificate only for the configured host, after the user confirms it.
- Before each major release, check whether the official Integration API now provides throughput, and switch if it does.

## Consequences

- No password is stored, and the key can be revoked in the UniFi interface.
- A firmware update can break the endpoint without notice. The optional test against the developer's own UDM Pro catches it (ADR 0012).
