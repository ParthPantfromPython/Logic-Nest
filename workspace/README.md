# Logic Nest Workspace

The Logic Nest Workspace is a standalone, browser-based virtual desktop prototype inspired by desktop operating systems and virtual application portals.

## Open it

- Hosted route: [Logic Nest Workspace](https://parthpantfrompython.github.io/Logic-Nest/workspace/)
- Source: [workspace/index.html](./index.html)
- Local preview: open `index.html` in a modern browser.

The project is intentionally self-contained: the HTML page includes its styling and application logic. The install manifest is in `manifest.webmanifest`, and the page registers the repository's root service worker (`../sw.js`) when hosted.

## Current prototype features

- Windows-style desktop, taskbar and Start menu
- Searchable application catalog, favorites and recent apps
- Movable, minimizable, maximizable and closable demo windows
- Browser and File Explorer simulations
- Local browser profiles, profile switching and a local administrator panel
- Per-profile favorites, activity history and app visibility/launch permissions
- Workspace appearance settings

## Important limitations

This is a **front-end demonstration**, not a hosted virtual desktop service.

- Profiles, preferences, favorites and activity are stored in the current browser's local storage. They do not sync between devices.
- Local roles and app permissions are UI-level demo controls. They are not enforced by a server and must not be treated as security boundaries.
- Password verifiers are stored locally in the browser. Do not reuse an important password, and do not enter school, work or other sensitive credentials.
- Built-in application windows are visual simulations. They do not execute Python, Node.js, Blender or other desktop applications.
- The browser window is a UI simulation; it does not proxy arbitrary websites through a remote browser.
- No SLPS account, school system, remote Windows machine, RDP host or third-party cloud account is connected.

A production VDI system needs a trusted backend, real identity/authentication, server-side authorization, secure session brokering, audited storage, and actual remote compute infrastructure. Do not deploy this local profile system as production authentication.

## Deployment

The repository's GitHub Pages Actions workflow deploys the repository root, including this folder. Ensure **Settings → Pages → Build and deployment → Source** is set to **GitHub Actions**. A push to `main` starts the deployment workflow.

The page is a static app and requires no package installation or build command.
