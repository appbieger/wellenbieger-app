# 0013. Report plugin errors with a reason

- Status: Accepted
- Date: 2026-12-01

## Context

ADR 0009 says that a plugin reports only a connection state: connected, unreachable, or unauthorized. That is enough for the menu bar, but not to tell the user what to do: a wrong address, an offline Mac, an unconfirmed certificate, and a busy console are all "unreachable".

The possible errors come from the official Network and Site Manager API documentation, from connection attempts against a local test server, and from a recording through the Site Manager connector, where a `stat/device` response of more than 200 KB stopped halfway. The local legacy API documents no errors.

## Decision

- A plugin throws a `PluginError`. There is one case for each thing the user can do, not one for each technical cause.
- Every `PluginError` maps to one of the three connection states of ADR 0009, which stay as they are. A cancelled request maps to none, because it says nothing about the connection.
- The mapping of network errors and HTTP status codes is shared by all plugins. A plugin only adds errors of its own API.
- Errors contain no addresses, keys, or response bodies.

| Cause | Error | State |
| --- | --- | --- |
| Host name not found | `hostNotFound` | unreachable |
| Mac offline, or local network access denied | `offline` | unreachable |
| Connection refused or lost, timeout | `unreachable` | unreachable |
| Certificate not confirmed, or changed | `untrustedCertificate` | unreachable |
| TLS fails, for example plain HTTP | `insecureConnection` | unreachable |
| 401, `api.err.LoginRequired` | `unauthorized` | unauthorized |
| 403, `api.err.NoPermission` | `forbidden` | unauthorized |
| 408, 5xx | `deviceBusy` | unreachable |
| 429 | `rateLimited` with the waiting time | unreachable |
| Other status codes, redirects, invalid or truncated JSON | `unexpectedResponse` | unreachable |
| Valid response without throughput | `noThroughput` | unreachable |
| Request cancelled | `cancelled` | none |

## Consequences

- The UI can explain each error and say what to do next. It doesn't do so yet.
- A new kind of error needs a case, a state, and a unit test.
