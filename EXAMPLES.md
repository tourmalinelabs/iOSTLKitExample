# Run the TLKit examples

Open `TLKitExample.xcworkspace` after installing the dependencies. All three
schemes target iOS 15 or later and use the same release of TLKit.

| Shared scheme | Interface | Start here |
| --- | --- | --- |
| TLKitExampleObjc | Objective-C and UIKit | [App delegate](TLKitExample/AppDelegate.m) · [Session](TLKitExample/MonitoringSession.m) · [Dashboard](TLKitExample/LandingTableViewController.m) |
| TLKitExampleSwift | Swift 6 and UIKit | [Scene setup](SwiftUIKit/AppDelegate.swift) · [Dashboard](SwiftUIKit/DashboardViewController.swift) |
| TLKitExampleSwiftUI | Swift 6 and SwiftUI | [App and dashboard](SwiftUI/ExampleApp.swift) |

## 1. Configure your copy

1. Run `bundle install` and `bundle exec pod install` from the repository root.
2. Choose a scheme and run it on a simulator. No local configuration is required.
3. For a physical device, create `Configuration/Local.xcconfig` with your Apple
   Team ID and a unique bundle ID prefix. Replace both sample values below.
   Your provisioning profile must support **Access WiFi Information**.

   ```xcconfig
   DEVELOPMENT_TEAM = ABCDE12345
   EXAMPLE_BUNDLE_ID_PREFIX = com.example
   ```

Git ignores `Local.xcconfig`. Each bundle ID combines the prefix (default
`com.tourmalinelabs`) with the target name, for example
`com.tourmalinelabs.TLKitExampleObjc`.

All three examples use the public demo key in [Examples.xcconfig](Configuration/Examples.xcconfig).
The key is embedded in each app. Use it only for testing.

To test with your own account, override `TLKIT_API_KEY` in `Configuration/Local.xcconfig`
and update the external ID, group, organization and cloud region in the corresponding
session file linked above. Use distinct test identities if you run multiple recorders concurrently.

## 2. Try automatic trip monitoring

1. Launch the app. Grant location and motion permissions on a physical iPhone.
   For background trips, check Always and Precise Location in Settings.
2. Tap **Start TLKit** and check the authentication status. Open **Trips**, **Driving events** or **Locations** under **History**.
   Each example loads up to 10 trips and 20 locations from the past seven days.
   Driving events start with the latest trip. Live updates continue while TLKit runs.
3. Relaunch the app to verify that monitoring resumes. Tap **Stop TLKit**
   to end the session and disable automatic restart for that app.

The Swift examples share a [bridging header](SwiftShared/BridgingHeader.h),
[app delegate](SwiftShared/ExampleDelegate.swift), [session](SwiftShared/MonitoringSession.swift),
[permission requests](SwiftShared/Permissions.swift) and [history formatting](SwiftShared/History.swift).
UIKit observes changes with Combine. SwiftUI observes the same model through
`@ObservedObject`. Each app has its own sandbox and restart preference.

See the [SDK guide](README.md) for manual trips, synchronization and other API examples.
