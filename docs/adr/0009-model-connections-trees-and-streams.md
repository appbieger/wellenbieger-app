# 0009. Model connections, trees, and streams

- Status: Accepted
- Date: 2026-12-01

## Context

Setups range from a single FRITZ!Box to a UniFi account with several sites, gateways with more than one WAN line, and switches whose ports are worth watching. Routers also differ in how you sign in: user name and password, an API key, or a key plus a site. The MVP supports only UniFi, but the model must not block what comes later.

## Decision

- A **plugin** supports one kind of device or service. It declares the fields its sign-in needs (address, user, password, API key, site, and so on). The app builds the settings form from that list and stores every value in the Keychain. The plugin does the sign-in itself and reports only a connection state: connected, unreachable, or unauthorized.
- A **connection** is one sign-in with one plugin.
- After sign-in, the plugin returns a **tree** of what it found, for example sites, devices, WAN lines, and switch ports.
- Every leaf of the tree is a **stream**: something with upload and download. A stream states from whose point of view it measures, so the arrows stay right for switch ports.
- The app only ever draws streams. A connection with exactly one stream selects it automatically and shows no tree.
- In the MVP, the UniFi plugin is the only plugin, and the app shows only the automatically selected main WAN stream.

## Consequences

- A new router needs a new plugin, not a change to the app.
- Simple setups never see the tree. Large setups get full control later without a new model.
- The plugin interface needs care from the start, even though only one plugin ships.
