# 0022. Bind a confirmed certificate to the address

- Status: Accepted
- Date: 2026-12-29

## Context

A confirmed certificate ended with any change of the sign-in values (ADR 0020). A walk through the app showed the cost: a user who mistypes the API key of a UniFi console and corrects it has to confirm the certificate of the same console again. The question looks like a warning, although nothing about the device changed. People who confirm the same thing twice learn to confirm without looking.

## Decision

- A confirmed certificate and its key belong to the address they were confirmed for. Another API key for the same address keeps them.
- Another address always ends the confirmation, also if only its spelling differs.
- **Cancel** in the sheet keeps a certificate that was confirmed for the same address, and takes back the other values.

This changes the part of ADR 0020 that ties the confirmation to the sign-in values. The rest stays.

## Consequences

- Correcting or renewing an API key needs no new confirmation.
- This is as safe as before. The certificate identifies the device, not the user, and the app still sends a key only to a device that has the confirmed certificate or its key. A device with another key still needs a new confirmation.
