# Sales for iPhone (SwiftUI)

The native version of the sales app: Overview, Orders board, Sales (takings, channels, best sellers), Products and Settings. Data is saved on the phone in `sales.json`, and backups from the web app can be restored in Settings.

Requires iOS 17. The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen).

## Build without a Mac

Every push that changes `ios/` runs **Build iOS app** in GitHub Actions on a Mac. It produces an unsigned `Sales-unsigned.ipa` in the run's artifacts. To put it on your iPhone from Windows or Linux, sign and install it with a sideloading tool such as Sideloadly or AltStore using your Apple ID. With a free Apple ID the app must be re-signed every 7 days.

## Build on a Mac

```sh
brew install xcodegen
cd ios && xcodegen generate && open Sales.xcodeproj
```

Pick your team under Signing & Capabilities, plug in your iPhone and press Run.
