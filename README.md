# TLKit for iOS

Use TLKit to detect trips automatically or record them on demand, receive
telematics events, and query trip and location history. This guide covers
TLKit **24.0.26120701**. The Swift examples use an Objective-C bridging
header. Expand **Objective-C** under each Swift example for the equivalent
implementation.

[Sample app](https://github.com/tourmalinelabs/iOSTLKitExample) ·
[Release notes](CHANGELOG.md) · [Migrating from 17.x to 22.x](MIGRATION.md)

You’ll need an API key for your app, the cloud region assigned to your
account, and a way to identify each user. Have a physical iPhone available
to test background recording.

## 1. Install TLKit

Choose one installation method per target.

### 1.1 CocoaPods (recommended)

If your project has no Podfile, run `pod init` in the project directory.
Add the TLKit source before the public CocoaPods source. Replace `MyApp`
with your target name and keep your app’s deployment target. This example
uses iOS 15.

```ruby
source 'https://github.com/tourmalinelabs/iOSTLKitSDK.git'
source 'https://cdn.cocoapods.org/'

platform :ios, '15.0'
use_frameworks!

target 'MyApp' do
  pod 'TLKit', '24.0.26120701'
end
```

Run `pod install` and open the generated `.xcworkspace`. To upgrade an
existing installation, change the pinned version and run `pod update TLKit`.
Check the resolved version in `Podfile.lock`.

### 1.2 Manual installation

1. Download [TLKit-24.0.26120701.zip](https://s3.amazonaws.com/tlsdk-ios-stage-frameworks/TLKit-24.0.26120701.zip) and unzip it.
2. Add the entire `TLKit.xcframework` to your app target under **General →
   Frameworks, Libraries, and Embedded Content**. Select **Do Not Embed**
   for this static framework.
3. Link the system frameworks listed in the [podspec](TLKit/24.0.26120701/TLKit.podspec) —
   CFNetwork, Security, CoreMotion, CoreLocation, MobileCoreServices,
   SystemConfiguration, UIKit, and UserNotifications.
4. Link `libz.tbd` and `libc++.tbd`. In **Other Linker Flags**, preserve
   `$(inherited)` and add `-lm -all_load -ObjC`.

## 2. Configure the app target

### 2.1 Enable capabilities

In **Signing & Capabilities**, enable **Background Modes → Location updates**.
Add **Access WiFi Information** so TLKit can access Wi-Fi network details.

### 2.2 Request permissions

Add the following usage descriptions to the app’s `Info.plist`. Write the
messages in your users’ language and explain how your app uses the data.

| Key | What to explain |
| --- | --- |
| `NSLocationWhenInUseUsageDescription` | Why recording a trip requires the user’s location. |
| `NSLocationAlwaysAndWhenInUseUsageDescription` | Why automatic recording needs location while the app is in the background. |
| `NSMotionUsageDescription` | How motion data helps detect the start and end of a trip. |

During onboarding, request location access before starting trip recording.
For automatic background trips, guide users through granting **Always**
access. Trip recording requires **Precise Location** where that setting is
available. We also recommend requesting **Motion & Fitness** access to
improve detection and reduce battery use.

## 3. Start TLKit

### 3.1 Choose a monitoring mode

Pass one of these values to the initializer’s `mode:` parameter.

| Swift | Objective-C | Behavior |
| --- | --- | --- |
| `.automatic` | `TLMonitoringModeAutomatic` | TLKit detects when trips start and end. |
| `.manual` | `TLMonitoringModeManual` | Your app starts and stops each trip. |
| `.unmonitored` | `TLMonitoringModeUnmonitored` | TLKit does not monitor drives. |

### 3.2 Choose a region and authentication method

Use `.US` (`TLCloudAreaUS`) unless your account is provisioned for `.EU` (`TLCloudAreaEU`).
For data collection, pass the SHA-256 digest of the user’s email address
or another approved identifier. Use the same identifier on every launch.
For password-based accounts, replace `hashedId:` with `username:password:`
in the initializer below. Pass the username and password as separate arguments.

If your app manages its own tokens, implement `TLAuthenticationManagerDelegate`
and call `initWithAuthManager:mode:launchOptions:withResultToQueue:withHandler:`.
The delegate supplies credentials, retrieves tokens, handles invalid tokens,
and cleans up when the session ends. See `TLAuthenticationManagerDelegate.h`
for the required methods and the `TLAuthenticationHelper` login helpers.

### 3.3 First launch and background relaunch

Start TLKit after onboarding. Save whether the session should resume and
make the required settings and credentials available locally. Store
credentials securely, for example in the Keychain.

When iOS relaunches the app in the background, the user may never see a
screen. If TLKit was running, call the same startup routine directly from
`application(_:didFinishLaunchingWithOptions:)` in Swift or
`application:didFinishLaunchingWithOptions:` in Objective-C. Pass the current launch
options, which may be nil. Do not wait for a network request or a view
controller to load. Recreate your listeners after initialization succeeds.

**Header setup for both languages**

For Swift, put the following imports in your app’s bridging header, for
example `MyApp-Bridging-Header.h`. In the app target’s **Build Settings →
Objective-C Bridging Header**, set the path to that file relative to the
project directory. If you already have a bridging header, reuse it.
For Objective-C, add the same imports to your implementation file.

```objc
#import <TLKit/TLKit.h>
#import <TLKit/TLLaunchOptions.h>
#import <TLKit/TLActivityManager.h>
#import <TLKit/TLLocationManager.h>
#import <TLKit/TLActivityEvent.h>
#import <TLKit/TLTrip.h>
#import <TLKit/TLLocation.h>
#import <TLKit/TLTelematicsEvent.h>
```

In your Swift file, import UIKit. The bridging header makes the TLKit
types available directly.

```swift
import UIKit
```

The examples below use automatic mode. Call this method on your app
delegate with your API key, the user’s email, and the launch options
received from iOS. The authentication handler reports status changes.
Use `.authenticated` (`TLAuthenticationStatusAuthenticated`) to identify a successful login.
Handle password expiration, invalid credentials, and disabled accounts
using the status, even when the error is nil. The completion handler
reports SDK startup separately. Serialize startup calls in your app so
two callers cannot start initialization at the same time.

```swift
func startTLKit(apiKey: String, email: String,
                appLaunchOptions: [UIApplication.LaunchOptionsKey: Any]?) {
    guard !TLKit.isInitialized else { return }

    var options: [AnyHashable: Any] = [:]
    if let appLaunchOptions {
        options[TLAppDelegateLaunchOptionsKey] = appLaunchOptions
    }

    TLKit.initWithApiKey(
        apiKey,
        area: .US,
        hashedId: TLDigest.sha256(email),
        authHandler: { status, error in
            if status == .authenticated {
                // The user is authenticated.
            } else if status != .none || error != nil {
                // Handle the status and any accompanying error.
            }
        },
        mode: .automatic,
        launchOptions: options,
        withResultTo: .main
    ) { successful, error in
        guard successful, error == nil else {
            print("TLKit startup failed")
            return
        }
        print("TLKit started", TLKit.version)
        // Register listeners here.
    }
}
```

<details>
<summary>Objective-C</summary>

```objc
- (void)startTLKitWithKey:(NSString *)apiKey
                    email:(NSString *)email
         appLaunchOptions:(NSDictionary *)appLaunchOptions {
    if (TLKit.isInitialized) return;

    NSMutableDictionary *options = [NSMutableDictionary dictionary];
    if (appLaunchOptions) {
        options[TLAppDelegateLaunchOptionsKey] = appLaunchOptions;
    }

    [TLKit initWithApiKey:apiKey
                     area:TLCloudAreaUS
                 hashedId:[TLDigest sha256:email]
              authHandler:^(TLAuthenticationStatus status, NSError *error) {
                  if (status == TLAuthenticationStatusAuthenticated) {
                      // The user is authenticated.
                  } else if (status != TLAuthenticationStatusNone || error) {
                      // Handle the status and any accompanying error.
                  }
              }
                     mode:TLMonitoringModeAutomatic
            launchOptions:options
        withResultToQueue:dispatch_get_main_queue()
              withHandler:^(BOOL successful, NSError *error) {
                  if (!successful || error) {
                      NSLog(@"TLKit startup failed (%ld)", (long)error.code);
                      return;
                  }
                  NSLog(@"TLKit %@ started", TLKit.version);
                  // Register listeners here.
              }];
}
```

</details>

### 3.4 Pass optional profile information

To provide profile details or join groups, insert this block before
the call to `TLKit.initWithApiKey` in Swift or `[TLKit initWithApiKey:...]`
in Objective-C. Replace the example values with identifiers
from your organization. Keep the iOS launch options in the same dictionary.

```swift
let profile = TLLaunchOptions()
profile.firstname = "Bob"
profile.lastname = "Smith"
profile.externalId = "employee-42"
profile.addGroupExternalIds(["team_blue", "team_green"], toOrgId: 123)
options[TLLaunchOptionsKey] = profile
```

<details>
<summary>Objective-C</summary>

```objc
TLLaunchOptions *profile = [TLLaunchOptions new];
profile.firstname = @"Bob";
profile.lastname = @"Smith";
profile.externalId = @"employee-42";
[profile addGroupExternalIds:@[@"team_blue", @"team_green"] toOrgId:123];
options[TLLaunchOptionsKey] = profile;
```

</details>

You can also set `title` and `userInfo`. If your onboarding flow uses
numeric group IDs or invitation tokens, use `addGroupIds:toOrgId:` or
`addGroupTokens:toOrgId:` instead of `addGroupExternalIds:toOrgId:`.

## 4. Monitor trips and telematics events

### 4.1 Register listeners

Keep the managers alive for as long as you need their listeners. Declare
these properties on the object that owns the monitoring session.

```swift
private var activityManager: TLActivityManager?
private var locationManager: TLLocationManager?
private var manualTripId: UUID?
```

<details>
<summary>Objective-C</summary>

```objc
@property (nonatomic, strong) TLActivityManager *activityManager;
@property (nonatomic, strong) TLLocationManager *locationManager;
@property (nonatomic, strong) NSUUID *manualTripId;
```

</details>

After startup, create the managers and register listeners once per session.
A trip can produce several updates as TLKit refines its route. Update the
existing trip in your UI instead of creating a row for every callback.

```swift
activityManager = TLActivityManager()
locationManager = TLLocationManager()

activityManager?.listenForTripEvents(to: .main) { event, error in
    guard error == nil, let event else { return }
    // Use event.activity.id as the key in your local trip list.
    if event.type == .removed {
        // Remove this trip from the list.
    } else {
        // Insert or refresh the trip.
    }
}

activityManager?.listenForTelematicsEvents(to: .main) { event, error in
    guard error == nil, let event else { return }
    // Match event.tripId to the trip and event.eventId to the event.
    print("Driving event", event.typeStr)
}
```

<details>
<summary>Objective-C</summary>

```objc
self.activityManager = [TLActivityManager new];
self.locationManager = [TLLocationManager new];

[self.activityManager listenForTripEventsToQueue:dispatch_get_main_queue()
    withHandler:^(TLActivityEvent *event, NSError *error) {
        if (error || !event) return;
        // Use event.activity.id as the key in your local trip list.
        if (event.type == TLActivityEventRemoved) {
            // Remove this trip from the list.
        } else {
            // Insert or refresh the trip.
        }
    }];

[self.activityManager listenForTelematicsEventsToQueue:dispatch_get_main_queue()
    withHandler:^(TLTelematicsEvent *event, NSError *error) {
        if (error || !event) return;
        // Match event.tripId to the trip and event.eventId to the event.
    }];
```

</details>

Trip notifications can report `TLActivityEventStarted`, `TLActivityEventUpdated`,
`TLActivityEventStopped`, `TLActivityEventFinalized`, or `TLActivityEventRemoved`.
A stop does not guarantee that scores are ready. Inspect `event.activity.state`:
`TLActivityStateComplete` means recording has ended and analysis is ongoing.
`TLActivityStateAnalyzed` means analysis has finished. Scores on `TLTrip`
are optional.

### 4.2 Record a manual trip

Initialize TLKit with `.manual` (`TLMonitoringModeManual`). For a single active trip,
call the following from the start button. A second call returns the
current trip’s ID. If the result is nil, keep the UI in the stopped state.

```swift
if let tripId = activityManager?.startSingleManualTrip() {
    manualTripId = tripId
}
```

<details>
<summary>Objective-C</summary>

```objc
NSUUID *tripId = [self.activityManager startSingleManualTrip];
if (tripId) {
    self.manualTripId = tripId;
}
```

</details>

From the stop button, pass back the same ID. Keep a copy if you plan to
query that trip later.

```swift
if let tripId = manualTripId {
    activityManager?.stopManualTrip(tripId)
    manualTripId = nil
}
```

<details>
<summary>Objective-C</summary>

```objc
if (self.manualTripId) {
    [self.activityManager stopManualTrip:self.manualTripId];
    self.manualTripId = nil;
}
```

</details>

For overlapping trips, call `startManualTrip` for each one. Keep every
non-nil ID and stop each trip separately with `stopManualTrip:`.

After a relaunch, call `queryManualTripsToQueue:withHandler:` to recover
active manual trips and their IDs. Use `stopAllManualTrips` only when
the user intends to end every active manual trip.

### 4.3 Query trips and events

Trip queries can return activities across all organizations the user
belongs to. Filter the results if your UI shows only one organization.
To fetch up to 100 trips from the last 24 hours, use a bounded date range.

```swift
let end = Date()
let start = end.addingTimeInterval(-24 * 60 * 60)
activityManager?.queryTrips(from: start, to: end, withLimit: 100, to: .main) { trips, error in
    guard error == nil, let trips else { return }
    print("Trips found", trips.count)
}
```

<details>
<summary>Objective-C</summary>

```objc
NSDate *end = [NSDate date];
NSDate *start = [end dateByAddingTimeInterval:-24 * 60 * 60];
[self.activityManager queryTripsFromDate:start toDate:end withLimit:100
    toQueue:dispatch_get_main_queue()
    withHandler:^(NSArray *trips, NSError *error) {
        if (error) return;
        NSLog(@"Trips found: %lu", (unsigned long)trips.count);
    }];
```

</details>

For a known `tripId` (`UUID` in Swift, `NSUUID *` in Objective-C), query the trip and its telematics events
separately. A successful query can return an empty array.

```swift
activityManager?.queryTrip(by: tripId, to: .main) { trips, error in
    guard error == nil, let trip = trips?.first else { return }
    print("Trip state", trip.stateStr)
}

activityManager?.queryTelematicsEvents(forTrip: tripId, to: .main) { events, error in
    guard error == nil, let events else { return }
    print("Events found", events.count)
}
```

<details>
<summary>Objective-C</summary>

```objc
[self.activityManager queryTripById:tripId toQueue:dispatch_get_main_queue()
    withHandler:^(NSArray *trips, NSError *error) {
        if (error || !trips.firstObject) return;
        // Display trips.firstObject.
    }];

[self.activityManager queryTelematicsEventsForTrip:tripId
    toQueue:dispatch_get_main_queue()
    withHandler:^(NSArray *events, NSError *error) {
        if (error) return;
        NSLog(@"Events found: %lu", (unsigned long)events.count);
    }];
```

</details>

## 5. Listen for low-power location updates

### 5.1 Start location updates

Register a location listener if your app needs location history. History
only covers periods when a listener was registered.

```swift
locationManager?.listenForLocationEvents(to: .main, withHandler: { location in
    // Process the location update.
}, completion: { successful, error in
    if !successful || error != nil {
        print("Could not start location updates")
    }
})
```

<details>
<summary>Objective-C</summary>

```objc
[self.locationManager listenForLocationEventsToQueue:dispatch_get_main_queue()
    withHandler:^(TLLocation *location) {
        // Process the location update.
    }
    completion:^(BOOL successful, NSError *error) {
        if (!successful || error) NSLog(@"Could not start location updates");
    }];
```

</details>

Read `locationManager?.location()` in Swift or `[self.locationManager location]`
in Objective-C for the last received location.
It returns nil until the first update. Use `timestamp`, `coordinate`, and
`horizontalAccuracy` to decide whether the fix is suitable for your UI.

### 5.2 Query location history

Use the same `start` and `end` dates as in the trip query above.

```swift
locationManager?.queryLocations(from: start, to: end, withLimit: 30, to: .main) { locations, error in
    guard error == nil, let locations else { return }
    print("Locations found", locations.count)
}
```

<details>
<summary>Objective-C</summary>

```objc
[self.locationManager queryLocationsFromDate:start toDate:end withLimit:30
    toQueue:dispatch_get_main_queue()
    withHandler:^(NSArray<TLLocation *> *locations, NSError *error) {
        if (error) return;
        NSLog(@"Locations found: %lu", (unsigned long)locations.count);
    }];
```

</details>

## 6. Manage the SDK session

### 6.1 Check synchronization and configuration

`TLKit.isInitialized` indicates that the engine is running. To check
whether data is synchronized, read `TLKit.isSynchronized` or subscribe
to synchronization events. Use the same class to remove the listener.

```swift
TLKit.listenForEngineSync(to: .main) { successful, error in
    guard successful, error == nil else { return }
    // Refresh data that depends on synchronization.
}
```

<details>
<summary>Objective-C</summary>

```objc
[TLKit listenForEngineSyncToQueue:dispatch_get_main_queue()
    withHandler:^(BOOL successful, NSError *error) {
        if (!successful || error) return;
        // Refresh data that depends on synchronization.
    }];
```

</details>

### 6.2 Forward remote notifications when enabled

If your integration uses TLKit push notifications, forward the APNs
registration result from your app delegate.

1. On success, call `TLKit.didRegisterForRemoteNotifications(withDeviceToken: deviceToken)`
   or `[TLKit didRegisterForRemoteNotificationsWithDeviceToken:deviceToken]`.
2. On failure, call `TLKit.didFailToRegisterForRemoteNotificationsWithError(error)`
   or `[TLKit didFailToRegisterForRemoteNotificationsWithError:error]`.
3. For an incoming payload, call `TLKit.didReceiveRemoteNotification(userInfo, completionHandler: handler)`
   or `[TLKit didReceiveRemoteNotification:userInfo completionHandler:handler]`
   with a completion block. A return value of `true` (`YES`) means TLKit recognized
   the payload. Wait for the block to report the result. If the method returns
   `false` (`NO`), handle the notification in your app. Complete the iOS background
   fetch callback exactly once on either path.

### 6.3 Stop listeners and shut down TLKit

Remove listeners when their owner no longer needs updates.

```swift
TLKit.stopListeningForEngineSync()
activityManager?.stopListeningForTripEvents()
activityManager?.stopListeningForTelematicsEvents()
locationManager?.stopListeningForLocationEvents()
```

<details>
<summary>Objective-C</summary>

```objc
[TLKit stopListeningForEngineSync];
[self.activityManager stopListeningForTripEvents];
[self.activityManager stopListeningForTelematicsEvents];
[self.locationManager stopListeningForLocationEvents];
```

</details>

Choose one of the following shutdown paths.

#### 6.3.1 Shut down TLKit directly

Call `destroy` directly when you do not need to wait for a final upload.
For example, the current trip has already ended and the app has confirmed
that synchronization is complete. The completion handler confirms that
TLKit has stopped. It does not confirm that pending data was uploaded.

```swift
TLKit.destroyWithResult(to: .main) { successful, error in
    guard successful, error == nil else { return }
    // TLKit has stopped.
}
```

<details>
<summary>Objective-C</summary>

```objc
[TLKit destroyWithResultToQueue:dispatch_get_main_queue()
    withHandler:^(BOOL successful, NSError *error) {
        if (!successful || error) return;
        // TLKit has stopped.
    }];
```

</details>

#### 6.3.2 End the current trip and sync before shutdown

Use this path when your app needs to upload pending data before logout,
especially if a trip is still in progress. `stopActivityAndSync` ends the
current trip and requests synchronization. It leaves TLKit running.

Call `destroy` only after synchronization succeeds. If synchronization
fails, keep TLKit running so the app can report the failure and retry.

```swift
TLKit.stopActivityAndSync(to: .main) { synced, syncError in
    guard synced, syncError == nil else {
        print("Sync failed. TLKit is still running.")
        return
    }

    TLKit.destroyWithResult(to: .main) { stopped, stopError in
        guard stopped, stopError == nil else {
            print("TLKit shutdown failed")
            return
        }
        // Synchronization and shutdown are complete.
    }
}
```

<details>
<summary>Objective-C</summary>

```objc
[TLKit stopActivityAndSyncToQueue:dispatch_get_main_queue()
    withHandler:^(BOOL synced, NSError *syncError) {
        if (!synced || syncError) {
            NSLog(@"Sync failed. TLKit is still running.");
            return;
        }

        [TLKit destroyWithResultToQueue:dispatch_get_main_queue()
            withHandler:^(BOOL stopped, NSError *stopError) {
                if (!stopped || stopError) {
                    NSLog(@"TLKit shutdown failed");
                    return;
                }
                // Synchronization and shutdown are complete.
            }];
    }];
```

</details>

**Account deletion is permanent.** Reserve
`deleteAccountWithResultToQueue:withHandler:` for an explicit account
deletion request. It erases the account’s personal data and destroys
the engine.

## 7. Verify the integration

1. **Wrong SDK version** — Compare `TLKit.version` with the version in
   `Podfile.lock`. For manual installs, check for an older framework in the target.
2. **No trips** — On a physical device, check the selected mode and location
   permissions. In manual mode, verify that starting a trip returned an ID.
3. **Trips stop in the background** — Check **Location updates**, **Always**
   access, and the startup path in the app delegate.
4. **No location history** — Verify that listener registration succeeded
   before the requested interval.
5. **Unexpected interruptions** — TLKit does not bundle a crash reporter.
   Use your app’s crash reporting tool to investigate interruptions.
