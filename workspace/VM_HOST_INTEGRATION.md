# Logic Nest — Real VM Host Integration Plan

**Status:** design specification only. No VM provider, host, machine image, gateway, or paid compute is provisioned.

## Goal

Move the browser workspace from a simulated desktop to a genuine multi-user cloud desktop service. The browser UI is not a hypervisor and must never be given infrastructure credentials.

## Proposed architecture

Browser / PWA
→ Supabase Auth session
→ HTTPS API calls
→ Logic Nest Session Broker (server-side)
→ Virtualization / managed VDI provider
→ Remote Display Gateway (RDP or equivalent over TLS and WebSocket)

The broker validates the Supabase JWT, checks current account status, ownership, roles, quotas and entitlements, performs VM lifecycle operations, issues short-lived connection tickets, and records audit events.

## Browser-to-broker API contract

All endpoints require a valid Supabase access token in the Authorization header. The broker must verify the token server-side and query current authorization from trusted database state. Do not trust a role or VM owner ID sent in the request body.

| Method | Endpoint | Purpose |
|---|---|---|
| GET | /v1/vms | List machines owned by the authenticated user |
| POST | /v1/vms | Request a machine from an allowlisted image and size |
| GET | /v1/vms/{id} | Read state and connection readiness |
| POST | /v1/vms/{id}/start | Start a stopped machine |
| POST | /v1/vms/{id}/stop | Gracefully stop a running machine |
| DELETE | /v1/vms/{id} | Delete after explicit confirmation |
| POST | /v1/vms/{id}/snapshots | Create a provider-backed snapshot |
| GET | /v1/vms/{id}/connection | Issue a short-lived, one-time remote-display ticket |

The broker must enforce ownership, admin permissions, quotas, provider allowlists, rate limits, lifecycle idempotency and audit logging. A client must never choose arbitrary provider resource IDs, images, shell commands or network destinations.

## Data model to add after choosing a provider

- vm_instances: owner, provider reference, approved image, size tier, lifecycle state, timestamps and deletion state.
- vm_sessions: instance, owner, gateway session reference, expiry and revocation state.
- vm_snapshots: owner, instance, provider snapshot reference, status and retention deadline.
- vm_usage_events: metered CPU/RAM/storage/network usage and billing attribution.

Every exposed table needs RLS. Provider identifiers and privileged lifecycle mutations should be written only by the broker using a server-side credential. Never let a browser user update its own provider resource ID or billing fields.

## Security and operations checklist

- Validate JWT signature, issuer, audience, expiry and user status at the broker.
- Re-check ownership and admin entitlement on every VM action.
- Use a secret manager for provider and gateway credentials.
- Issue single-use connection tickets with a short expiry; never persist RDP passwords in browser storage.
- Isolate tenant networks and machine disks; encrypt disks and backups.
- Use approved OS images, patching, malware controls and Windows licensing.
- Add start/stop quotas, idle shutdown, per-user spend caps and a kill switch.
- Log administrative actions and provide a safe recovery/deletion path.
- Test account disablement, token expiry, cross-user IDOR, gateway ticket replay and failed provisioning.
- Define data retention and backup deletion policies before public launch.

## Decisions required before infrastructure provisioning

1. Cloud/VDI provider and deployment region.
2. Windows edition and licensing route.
3. Supported machine sizes and maximum concurrent sessions.
4. Persistent disk size, retention and snapshot policy.
5. Monthly spending limit and automatic shutdown policy.
6. Remote display gateway and support model.

These choices can create ongoing compute, storage, network and licensing charges. Keep the current UI in preview mode until the provider, region, licensing and spending limits are selected and approved.