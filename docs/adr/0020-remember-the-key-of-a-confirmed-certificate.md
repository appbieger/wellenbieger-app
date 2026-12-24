# 0020. Remember the key of a confirmed certificate

- Status: Accepted
- Date: 2026-12-24

## Context

The app pinned the SHA-256 fingerprint of the whole certificate the user confirmed (ADR 0010, 0014, 0016). A FRITZ!Box signs its certificate itself and puts its public IP address into it. On a FRITZ!Box 5530 Fiber with FRITZ!OS 8.25, the certificate was seven seconds younger than the internet connection on 2026-12-24. So the box very likely makes a new one with every new connection, and the app asked the user to confirm the same box again and again.

## Decision

- When the user confirms a certificate, the app also stores the SHA-256 of its public key, in the same Keychain item.
- The app trusts a certificate the system rejects if its fingerprint or its public key is the confirmed one. As before, this holds only for the configured host.
- A certificate with another key always needs a new confirmation. The app never accepts it silently.
- The settings still show the fingerprint of the certificate, because that is what browsers show.
- **Cancel** in the sheet keeps a certificate that was confirmed for the same sign-in values.

This changes the part of ADR 0010, 0014, and 0016 that pins the certificate. The rest stays.

## Consequences

- A renewed certificate with the same key needs no confirmation. This is as safe as before: nobody can use the certificate without the private key of the device.
- A confirmation from before this decision has no key. It holds until the certificate changes, then the user confirms once more.
- Not measured yet: whether the FRITZ!Box keeps its key when it renews the certificate. If it doesn't, the app still asks after each renewal, and another decision is needed.
