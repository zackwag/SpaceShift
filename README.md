# SpaceShift

Menu bar app for macOS 27+ that assigns apps to specific Spaces (virtual desktops).

macOS 27 (Tahoe) broke every private API that tools like yabai used to move windows between Spaces. SpaceShift uses `SLSProcessAssignToSpace` — the one SkyLight API that still works with SIP enabled — to place apps where they belong.

## What it does

- Assigns apps to numbered desktops on launch
- Watches for new app launches and auto-places them
- Persists rules across restarts
- Supports multiple displays
- Lives in the menu bar (no Dock icon)
- Optional start-at-login via System Settings

## Install

### Homebrew

```sh
brew install zackwag/tap/spaceshift
```

### Manual

Download the latest release from the [Releases page](https://github.com/zackwag/SpaceShift/releases/latest). Unzip and drag `SpaceShift.app` to your Applications folder.

The app is signed and notarized, so there are no Gatekeeper warnings.

## Building

Requires Xcode 27+ and macOS 27+.

```sh
xcodebuild -project SpaceShift.xcodeproj -scheme SpaceShift -configuration Release build
```

The built `.app` is in `~/Library/Developer/Xcode/DerivedData/SpaceShift-*/Build/Products/Release/SpaceShift.app`. Copy it to `/Applications` to use `SMAppService` login items.

## How it works

SpaceShift loads Apple's private SkyLight framework at runtime and calls three functions:

- `CGSMainConnectionID` — gets the connection to the window server
- `CGSCopyManagedDisplaySpaces` — enumerates displays and their Spaces
- `SLSProcessAssignToSpace` — moves all of an app's windows to a Space by PID

This is the same approach documented in [yabai issue #2853](https://github.com/koekeishiya/yabai/issues/2853).

## Limitations

- **Space creation**: macOS 27 locked down `SLSSpaceCreate`. Desktops must be added manually via Mission Control.
- **Private APIs**: these are undocumented and could break in a future macOS update.
- **No sandbox**: required for private framework access.
