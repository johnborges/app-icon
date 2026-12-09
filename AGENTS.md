# Agents

Notes for coding agents in the `johnborges/app-icon` fork. Environment setup is linked from [CONTRIBUTING.md](CONTRIBUTING.md).

## Where to run

iOS, Xcode, and Simulator work runs only on the private worker `greybox-app-icon`, which is John's everyday Mac.

Before launching, check that `greybox-app-icon` is listed and idle in the cloud-agent workers list. If it is not listed or not idle, stop and ask the human. Never fall back to a cloud VM for iOS.

Keep runs short, and always shut down any simulator you boot.

Android, lint, and everything else run on normal cloud VMs.

## iOS example smoke test

From the repo root, in this order. A step that names another directory runs in that directory.

```bash
npm ci
npm run build
```

In `example/`:

```bash
npm ci
```

From the repo root:

```bash
npm run verify:ios
```

In `example/`:

```bash
npx cap sync ios
```

`pod install` in `example/ios/App` is required even on Capacitor 9. `cap sync ios` writes `CapApp-SPM/Package.swift` and doesn't install pods, but `App.xcodeproj` still runs the `[CP] Check Pods Manifest.lock` phase, which fails with `The sandbox is not in sync with the Podfile.lock`.

```bash
pod install
```

Find the UDID with `xcrun simctl list devices available`. iPhone 17 on iOS 27.2 worked. The first boot can take around 2 minutes.

```bash
xcrun simctl boot <UDID>
xcrun simctl bootstatus <UDID> -b
```

From the repo root:

```bash
xcodebuild -workspace example/ios/App/App.xcworkspace -scheme App -configuration Debug -destination 'platform=iOS Simulator,id=<UDID>' -derivedDataPath /tmp/<run>/ios-dd build
```

```bash
xcrun simctl install booted /tmp/<run>/ios-dd/Build/Products/Debug-iphonesimulator/App.app
xcrun simctl launch booted com.example.app
```

Wait for the web view to paint before the screenshot. 4 seconds was too short and gave a blank white page, so wait longer or poll.

```bash
xcrun simctl io booted screenshot <file>.png
```

Always shut the simulator down at the end, even on failure:

```bash
xcrun simctl shutdown <UDID>
```

## Restore the tree

`cap sync` and `pod install` rewrite the plugin's root `Package.swift` (it points Capacitor at `example/node_modules`), so run:

```bash
git checkout -- Package.swift
```

They also create an untracked `example/ios/App/CapApp-SPM/` directory, so remove it.

Confirm `git status` is clean before committing.

## SwiftLint

npm's `allowScripts` doesn't cover the `swiftlint` postinstall, so after `npm ci` the binary is missing (no `node_modules/swiftlint/bin`) on any machine. Run lint on a cloud VM, not on `greybox-app-icon`.

```bash
npm install-scripts approve swiftlint
npm ci
```

Or, in `node_modules/swiftlint`:

```bash
node postinstall.js
```

Then:

```bash
npm run lint
```

## Remotes

Never push to `upstream` (`capacitor-community/app-icon`). Work only on branches of the fork `johnborges/app-icon`, and open pull requests against the fork's `main`.
