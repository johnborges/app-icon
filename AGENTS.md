# Agents

Notes for coding agents in the `johnborges/app-icon` fork. Environment setup is in [CONTRIBUTING.md](CONTRIBUTING.md).

## Where to run

iOS, Xcode, and Simulator work runs only on the private worker `greybox-app-icon`, which is John's everyday Mac.

Before launching an iOS run, check CloudAgent action `workers` and confirm `greybox-app-icon` is listed and idle. If it is not listed or not idle, stop and report so John can start it. Never fall back to a cloud VM for iOS. Launch it with environment `{"type":"machine","name":"greybox-app-icon"}`.

Keep runs short, and always shut down any simulator you boot.

Android and everything else run on normal cloud VMs.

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

Still in `example/`, build the example web app. `example/www` is gitignored, so a fresh checkout has no web assets and the app shows a blank page:

```bash
npm run build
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
xcrun simctl install <UDID> /tmp/<run>/ios-dd/Build/Products/Debug-iphonesimulator/App.app
xcrun simctl launch <UDID> com.example.app
```

Wait for the web view to paint before the screenshot. 4 seconds was too short and gave a blank white page, so wait longer or poll.

```bash
xcrun simctl io <UDID> screenshot <file>.png
```

Shut down only the simulator this run started, at the end, even on failure. Never use `simctl shutdown all` or `simctl erase`.

```bash
xcrun simctl shutdown <UDID>
```

## Restore the tree

`cap sync` and `pod install` rewrite the plugin's root `Package.swift` (it points Capacitor at `example/node_modules`). They also create an untracked `example/ios/App/CapApp-SPM/` directory.

If you did not mean to change `Package.swift`, check the diff first, then restore it and remove the generated directory:

```bash
git diff Package.swift
git checkout -- Package.swift
rm -rf example/ios/App/CapApp-SPM
```

Check `git status` before committing, and don't commit `Package.swift` or `CapApp-SPM/` unless they are part of your change.

## SwiftLint

Skip SwiftLint. Don't run it anywhere, and don't run `npm run lint` or `npm run swiftlint`, because `lint` calls SwiftLint. Don't edit `package.json` or install anything to make it work.

For JS checks, run `npm run eslint` and `npm run prettier -- --check` on a cloud VM.

## Remotes

Never push to `upstream` (`capacitor-community/app-icon`). Work only on branches of the fork `johnborges/app-icon`, and open pull requests against the fork's `main`.
