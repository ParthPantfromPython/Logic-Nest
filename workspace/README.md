# Logic Nest Workspace 7.0 — Virtual Workspace

Logic Nest Workspace is a browser-based cloud workspace with a virtualization-first interface inspired by desktop VM managers. It brings the app library, Windows-style desktop preview, account management, private Cloud Drive and VM control center into one interface.

## Open the workspace

- Hosted app: https://parthpantfrompython.github.io/Logic-Nest/workspace/
- Source: `workspace/index.html`
- Local preview: open `index.html` from this folder in a modern browser. Cloud authentication requires a network connection.

## Workspace features

- **Virtual Machine Control Center:** Windows and Linux machine profiles, desktop launch modes, create-machine flow and VM configuration entry points.
- **Desktop preview:** draggable app windows, taskbar, start menu, browser-style shell and simulated Windows desktop.
- **Cloud identity:** Supabase Auth email/password sign-up, sign-in, persistent sessions, sign-out and password updates.
- **Cloud profiles:** synced display name, avatar and workspace preferences.
- **Administrator console:** cloud user list, account enable/disable, role assignment and app permissions.
- **Favorites and activity:** saved per authenticated user and synchronized across browsers.
- **Private Cloud Drive:** per-user Supabase Storage uploads, listing, temporary signed links and deletion.
- **Responsive interface:** refreshed desktop, tablet and mobile layouts, with a light Control Center visual system.
- **Guest mode:** temporary and unsynchronized; it is not an account.

## Important virtualization status

**This release is a complete interface redesign, not a live Windows VDI deployment.** The Windows and Linux entries are profiles/previews. They do not boot an operating system, allocate CPU/RAM, provide RDP, or execute desktop applications on a server.

A real cloud VM service still requires:
1. A cloud virtualization host or managed VDI provider and a supported Windows/Linux image.
2. A server-side VM/session broker that creates, starts, stops and monitors machines.
3. An authenticated remote-display gateway (for example, RDP over a secured WebSocket gateway), with short-lived per-session credentials.
4. A durable VM disk strategy, private file mounts/synchronization, backups and snapshots.
5. Network isolation, per-user authorization, audit logs, quotas, abuse controls and cost monitoring.
6. Windows licensing and cloud-provider capacity/pricing approval.

The browser must never receive hypervisor credentials, provider secret keys, RDP passwords or Supabase service-role keys. The frontend must call an authenticated backend broker; that broker must verify the user's server-side authorization before any VM action. See [VM host integration plan](./VM_HOST_INTEGRATION.md).

No VM host, paid compute resource, Windows image or remote desktop gateway has been provisioned by this repository change. This avoids creating cloud charges or exposing infrastructure credentials without an explicit infrastructure setup.

## Supabase project configuration

The frontend is configured for the existing Logic Nest Supabase project:

- Project ref: `lpynccsiitfhpqlbbxnf`
- Project URL: `https://lpynccsiitfhpqlbbxnf.supabase.co`
- Browser key: the project's **publishable** key, embedded in the static client code.

A publishable key is designed to be exposed in browser clients. **Never put a Supabase service-role key or secret key in this repository or in browser code.**

The app imports a pinned `@supabase/supabase-js` version from jsDelivr at runtime. A network connection is required for the SDK and cloud requests.

## Database migrations

The workspace schema migrations are tracked in `supabase/migrations/`:

1. `20261205113234_create_logic_nest_workspace_cloud.sql`
2. `20261205113353_harden_workspace_rpc_and_activity_policies.sql`
3. `20261205113920_ensure_new_workspace_users_are_regular_users.sql`

The schema includes `workspace_profiles`, `workspace_favorites`, `workspace_activity`, `workspace_app_permissions` and the private `workspace-files` Storage bucket. Row Level Security limits user data to its owner. New registrations receive the regular `user` role; the existing verified owner account was seeded as the initial administrator. Role and disabled-state changes are performed through protected RPCs.

To set up another Supabase project, apply the SQL migrations in order, replace the project URL and publishable key in the frontend, and configure Auth email confirmation and allowed redirect URLs for the deployed workspace route.

## Sign-in and onboarding

1. Open the hosted workspace.
2. Choose **Create profile** and register with an email address and a unique password.
3. If email confirmation is enabled, confirm the email before signing in.
4. Sign in; the Auth trigger creates the cloud profile and default app-permission rows.
5. An administrator can adjust roles and app access from **Admin dashboard**.

The project Auth email-delivery and password-protection settings remain controlled in Supabase. Leaked-password protection was previously reported as disabled by the Supabase security advisor; enable it in Supabase Auth settings before broad public onboarding.

## Security model and limitations

- Browser requests use only the publishable key and the signed-in user's Supabase session.
- Database Row Level Security limits users to their own favorites, activity, profile and files.
- Administrative RPCs verify the signed-in user's database role. Client-supplied profile metadata does not grant administrator rights.
- The Storage bucket is private. Files must live under the authenticated user's UUID prefix and are opened with short-lived signed URLs.
- Cloud files are user uploads in Supabase Storage, not a mounted Windows filesystem.
- Browser-based Python, Node.js, Blender and desktop windows remain simulations; they do not execute real desktop workloads.
- Real remote app access requires a separately deployed compute/VDI service and a server-side session gateway.

## Validation and deployment

- `.github/workflows/workspace-checks.yml` validates inline JavaScript syntax, the PWA manifest, cloud integration markers and SQL migrations.
- `.github/workflows/pages.yml` deploys the repository through GitHub Pages.
- Ensure **Settings → Pages → Build and deployment → Source** is set to **GitHub Actions**.
