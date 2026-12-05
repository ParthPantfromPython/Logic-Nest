# Logic Nest Workspace 6.0 — Cloud Edition

The Logic Nest Workspace is a browser-based Windows-inspired application portal. The interface remains a static GitHub Pages app, while identity and personal data are backed by the Logic Nest Supabase project.

## Open the workspace

- Hosted app: https://parthpantfrompython.github.io/Logic-Nest/workspace/
- Source: `workspace/index.html`
- Local preview: open `index.html` from this folder in a modern browser. Cloud authentication requires a network connection.

## Cloud-connected features

- **Authentication:** Supabase Auth email/password sign-up, sign-in, session persistence, sign-out and password updates.
- **Profiles:** cloud-saved display name, avatar preference and workspace preferences.
- **Administrator console:** cloud user list, account enable/disable, role assignment and app permissions.
- **App access:** app-permission rows are stored in Postgres and checked on app launch.
- **Favorites and activity:** saved per authenticated user and synchronized across their browsers.
- **Cloud Drive:** private Storage bucket for user-owned uploads, listing, temporary signed links and deletion.
- **Guest mode:** temporary and unsynchronized; it is not an account.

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

The schema includes:

- `workspace_profiles` — one profile per Supabase Auth user
- `workspace_favorites` — per-user favorite app IDs
- `workspace_activity` — per-user application/file activity
- `workspace_app_permissions` — server-controlled application access
- Private Storage bucket `workspace-files`

Row Level Security is enabled on all workspace tables. User profiles are created by an Auth trigger; new registrations receive the regular `user` role. The existing verified Logic Nest owner account is seeded as the initial administrator. Role and disabled-state changes are performed through protected RPCs; the last active administrator cannot be demoted or disabled.

To set up another Supabase project, apply the two SQL migrations in order, replace the project URL and publishable key in the frontend, and configure Auth email confirmation and allowed redirect URLs for the deployed workspace route.

## Sign-in and onboarding

1. Open the hosted workspace.
2. Choose **Create profile** and register with an email address and a unique password.
3. If email confirmation is enabled, confirm the email before signing in.
4. Sign in; the Auth trigger creates the cloud profile and default app-permission rows.
5. The first existing Logic Nest owner account is the workspace administrator. New sign-ups are regular users.
6. An administrator can adjust roles and app access from **Admin dashboard**.

The project Auth email-delivery and password-protection settings remain controlled in Supabase. Leaked-password protection is currently reported as disabled by the Supabase security advisor; enable it in the Supabase Auth settings before broad public onboarding.

## Security model and limitations

- Browser requests use only the publishable key and the signed-in user's Supabase session.
- Database Row Level Security limits users to their own favorites, activity, profile and files.
- Administrative RPCs verify the signed-in user's database role. Client-supplied profile metadata does not grant administrator rights.
- The Storage bucket is private. Files must live under the authenticated user's UUID prefix and are opened with short-lived signed URLs.
- This is **not a real remote desktop service**. Browser, Python, Node.js, Blender and Windows desktop windows are front-end simulations. There is no RDP/VM host, no remote code execution and no actual Windows session broker.
- Cloud files are user uploads in Supabase Storage, not a synchronized Windows filesystem.
- The browser's static UI cannot provide server-side execution or guarantee that a simulated app permission is enforced by a real application runtime. Database records and RLS protect the cloud data; actual remote app access needs a separate compute/VDI service and server-side gateway.

## Validation and deployment

- `.github/workflows/workspace-checks.yml` validates HTML script syntax and the PWA manifest on pushes and pull requests.
- `.github/workflows/pages.yml` deploys the repository through GitHub Pages.
- Ensure **Settings → Pages → Build and deployment → Source** is set to **GitHub Actions**.

The workspace needs no npm build step. It loads the Supabase SDK from its pinned CDN URL at runtime.
