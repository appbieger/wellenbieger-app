# 0017. Run several connections in parallel

- Status: Accepted
- Date: 2026-12-01

## Context

The model has connections, trees, and streams (ADR 0009), but the app stores and shows one connection. ADR 0016 lets the user choose between UniFi and FRITZ!Box, and only the chosen one runs. Users want to see both at once, or two routers of the same kind, such as home and office.

## Decision

- The app keeps an ordered list of connections in `UserDefaults`. Each has an ID, a plugin, a name, its own manual bandwidth, and whether it appears in the menu bar. Nothing in it is secret.
- The sign-in values and the confirmed certificate stay in the Keychain, in one item per connection. The ID of the connection is the account of the item.
- A connection from before this decision keeps its Keychain item: its ID is the former account, `unifi` or `fritzbox`. New connections have a UUID. So nothing in the Keychain is moved, and an interrupted start can't lose credentials. If both exist, the former manual bandwidth goes to UniFi, because a FRITZ!Box reports its own. The list is stored only after all former items were read.
- Every connection polls, fails, and asks for its certificate on its own.
- The app never adds up connections. A UniFi console behind a FRITZ!Box would count the same traffic twice.
- The popover shows one graph per connection below each other, each with its own scale. The menu bar stays one item and shows the connections side by side, with a short name in front if there are several. `MenuBarExtra` can't create items from a list.
- The settings have a tab for the app and a tab for the connections, with a list and a form.
- Demo mode shows a UniFi console and a FRITZ!Box. The FRITZ!Box recording therefore ships with the app and is replayed every three seconds, as the box counts.

This changes the part of ADR 0016 in which the settings choose one plugin and the app shows one connection at a time. The rest of ADR 0016 and all of ADR 0009 stay.

## Consequences

- With a single connection, the popover and the menu bar look as before.
- A version before this one still finds the credentials of a former connection, but doesn't know new ones.
- Many connections need space in the menu bar. The user hides those that don't have to be there. The popover scrolls if there are more than three.
- An entry of a plugin that a later version removes makes the list unreadable, so it must be migrated then.
- Several WAN lines of one router, switch ports, a large window, and separate menu bar items are still open (`IDEAS.md`).
