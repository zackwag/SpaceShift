# Agent instructions

## What this is

SpaceShift is a macOS menu bar app that assigns apps to specific macOS Spaces (virtual desktops) using the `SLSProcessAssignToSpace` private API from the SkyLight framework. Built because macOS 27 (Tahoe) broke every other window-to-space movement API.

## Building

```sh
xcodebuild -project SpaceShift.xcodeproj -scheme SpaceShift -configuration Debug build
```

The Xcode project is generated from `project.yml` using [xcodegen](https://github.com/yonaskolb/XcodeGen). If you change the project structure, regenerate it:

```sh
xcodegen generate
```

## Directory layout

- `SpaceShift/` — all app source files
  - `SpaceShiftApp.swift` — `@main` entry point, menu bar extra and settings scene
  - `AppDelegate.swift` — auto-placement on launch and app-launch observer
  - `SkyLight.swift` — private framework bindings (`dlopen`/`dlsym`)
  - `RuleStore.swift` — persistent app-to-desktop rules (UserDefaults)
  - `SettingsView.swift` — SwiftUI settings panel with display/desktop/app grid
  - `Assets.xcassets/` — app icon and menu bar template icon
  - `SpaceShift.entitlements` — sandbox disabled (required for private APIs)
- `project.yml` — xcodegen spec
- `scripts/` — repo configuration

## Key technical details

- **SkyLight private framework**: loaded at runtime via `dlopen`. The three functions used are `CGSMainConnectionID`, `CGSCopyManagedDisplaySpaces`, and `SLSProcessAssignToSpace`.
- **No sandbox**: the app needs unsandboxed access to call private framework functions and observe running applications.
- **`LSUIElement: true`**: menu bar only, no Dock icon.
- **Login item**: uses `SMAppService.mainApp` (ServiceManagement framework).
- **Targets macOS 27+**: this app exists specifically because macOS 27 broke the APIs other tools relied on.

## Code conventions

- SwiftUI for all UI
- Braced if-statements, even single-line bodies
- Guard clauses for early returns
