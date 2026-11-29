# Logic Nest Labs

A single installable shell for the three existing Logic Nest workspaces: Lab, Lab Next and Lab Ultra.

The suite keeps the original lab pages intact and loads them locally inside the desktop and Android shells. It is an offline-capable shell for the local HTML files; editor features that depend on remote libraries or package downloads still require internet access.

Builds are published by the repository's GitHub Actions workflow:
- Android: debug APK for sideload installation.
- Windows: unsigned NSIS installer EXE.

No signing keys or secrets are required for these development builds.
