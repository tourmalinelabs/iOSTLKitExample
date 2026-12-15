/* *****************************************************************************
 * MonitoringSession.m
 * Copyright 2026 Tourmaline Labs, Inc. All rights reserved.
 * Confidential & Proprietary - Tourmaline Labs, Inc. ("TLI")
 *
 * The party receiving this software directly from TLI (the "Recipient")
 * may use this software as reasonably necessary solely for the purposes
 * set forth in the agreement between the Recipient and TLI (the
 * "Agreement"). The software may be used in source code form solely by
 * the Recipient's employees (if any) authorized by the Agreement. Unless
 * expressly authorized in the Agreement, the Recipient may not sublicense,
 * assign, transfer or otherwise provide the source code to any third
 * party. Tourmaline Labs, Inc. retains all ownership rights in and
 * to the software
 *
 * This notice supersedes any other TLI notices contained within the software
 * except copyright notices indicating different years of publication for
 * different portions of the software. This notice does not supersede the
 * application of any third party copyright notice to that third party's
 * code.
 * ****************************************************************************/

#import "MonitoringSession.h"
#import <TLKit/TLKit.h>
#import <TLKit/TLActivityEvent.h>
#import <TLKit/TLActivityManager.h>
#import <TLKit/TLTrip.h>
#import <TLKit/TLLocation.h>
#import <TLKit/TLTelematicsEvent.h>
#import <TLKit/TLLaunchOptions.h>

NSNotificationName const TLKitStatusDidChangeNotification = @"TLKitStatusDidChangeNotification";

static const NSUInteger TripLimit = 10;
static const NSUInteger RecordLimit = 20;
static const NSTimeInterval HistoryInterval = 7 * 24 * 60 * 60;
static NSString *const ResumeKey = @"SHOULD_RESTART_TLKIT_AT_LAUNCH_KEY";

@interface MonitoringSession ()
@property (nonatomic, copy) NSDictionary *launchOptions;
@property (nonatomic, strong) TLLocationManager *locationManager;
@property (nonatomic, readwrite, copy) NSString *authStatus;
@property (nonatomic, readwrite, getter=isBusy) BOOL busy;
@property (nonatomic, readwrite, copy) NSString *issue;
@property (nonatomic, readwrite, copy) NSArray<TLTrip *> *trips;
@property (nonatomic, readwrite, copy) NSArray<TLTelematicsEvent *> *events;
@property (nonatomic, readwrite, copy) NSArray<TLLocation *> *locations;
@property (nonatomic, strong) TLActivityManager *activityManager;
// A callback from a previous session must not update a new one.
@property (nonatomic) NSUInteger generation;
@end

@implementation MonitoringSession

- (void)restoreWithLaunchOptions:(NSDictionary<UIApplicationLaunchOptionsKey, id> *)options {
    self.authStatus = @"Not authenticated";
    self.launchOptions = options;
    if ([NSUserDefaults.standardUserDefaults boolForKey:ResumeKey]) {
        [self start];
    }
}

- (void)notifyObservers {
    [NSNotificationCenter.defaultCenter postNotificationName:TLKitStatusDidChangeNotification object:self];
}

- (void)start {
    if (self.busy || TLKit.isInitialized) {
        return;
    }

    NSString *key = [NSBundle.mainBundle objectForInfoDictionaryKey:@"TLKitAPIKey"];
    if (!key.length) {
        self.issue = @"Set TLKIT_API_KEY in Configuration/Examples.xcconfig and rebuild.";
        [self notifyObservers];
        return;
    }

    self.busy = YES;
    self.issue = nil;
    self.generation++;
    NSUInteger generation = self.generation;
    [self notifyObservers];

    // Use the same external ID for the profile and the authentication hash.
    NSString *externalID = @"BC-88329";
    TLLaunchOptions *profile = [TLLaunchOptions new];
    profile.externalId = externalID;
    [profile addGroupExternalIds:@[@"team_blue"] toOrgId:123];
    NSMutableDictionary *options = [@{TLLaunchOptionsKey : profile} mutableCopy];
    if (self.launchOptions) {
        options[TLAppDelegateLaunchOptionsKey] = self.launchOptions;
    }

    __weak typeof(self) weakSelf = self;

    TLAuthenticationStatusHandler authHandler = ^(TLAuthenticationStatus status, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (weakSelf.generation != generation) {
                return;
            }
            [weakSelf updateAuthentication:status error:error];
        });
    };

    [TLKit initWithApiKey:key
                     area:TLCloudAreaUS
                 hashedId:[TLDigest sha256:externalID]
              authHandler:authHandler
                     mode:TLMonitoringModeAutomatic
            launchOptions:options
        withResultToQueue:dispatch_get_main_queue()
              withHandler:^(BOOL success, NSError *error) {
        if (weakSelf.generation != generation) {
            return;
        }
        weakSelf.busy = NO;
        if (success && !error) {
            [NSUserDefaults.standardUserDefaults setBool:YES forKey:ResumeKey];
            [weakSelf startMonitoring];
        } else {
            weakSelf.generation++;
            weakSelf.issue = error.localizedDescription ?: @"Could not start TLKit.";
        }
        [weakSelf notifyObservers];
    }];
}

- (void)updateAuthentication:(TLAuthenticationStatus)status error:(NSError *)error {
    switch (status) {
        case TLAuthenticationStatusNone:
            self.authStatus = @"Waiting for authentication";
            break;
        case TLAuthenticationStatusAuthenticated:
            self.authStatus = @"Authenticated";
            break;
        case TLAuthenticationStatusPasswordExpired:
            self.authStatus = @"Password expired";
            break;
        case TLAuthenticationStatusPasswordInvalid:
            self.authStatus = @"Invalid password";
            break;
        case TLAuthenticationStatusUnActivated:
            self.authStatus = @"Account inactive";
            break;
        case TLAuthenticationStatusUserDisabled:
            self.authStatus = @"Account disabled";
            break;
        default:
            self.authStatus = error.localizedDescription ?: @"Authentication failed";
            break;
    }
    [self notifyObservers];
}

#pragma mark - Live updates

// Subscribe before querying history so updates can arrive while the queries run.
- (void)startMonitoring {
    self.activityManager = [TLActivityManager new];
    self.locationManager = [TLLocationManager new];
    self.trips = @[];
    self.events = @[];
    self.locations = @[];
    NSUInteger generation = self.generation;
    __weak typeof(self) weakSelf = self;

    [self.activityManager listenForTripEventsToQueue:dispatch_get_main_queue()
                                         withHandler:^(TLActivityEvent *event, NSError *error) {
        if (weakSelf.generation != generation) {
            return;
        }
        if (error) {
            weakSelf.issue = error.localizedDescription;
        } else if (event) {
            NSMutableArray<TLTrip *> *trips = weakSelf.trips.mutableCopy;
            NSUInteger index = [trips indexOfObjectPassingTest:^BOOL(TLTrip *trip, NSUInteger idx, BOOL *stop) {
                return [trip.id isEqual:event.activity.id];
            }];
            if (index != NSNotFound) {
                [trips removeObjectAtIndex:index];
            }
            if (event.type != TLActivityEventRemoved &&
                [event.activity isKindOfClass:TLTrip.class]) {
                [trips addObject:(TLTrip *)event.activity];
            }
            weakSelf.trips = [weakSelf latest:trips sortedBy:@"startTime" limit:TripLimit];
        }
        [weakSelf notifyObservers];
    }];

    [self.activityManager listenForTelematicsEventsToQueue:dispatch_get_main_queue()
                                               withHandler:^(TLTelematicsEvent *event, NSError *error) {
        if (weakSelf.generation != generation) {
            return;
        }
        if (error) {
            weakSelf.issue = error.localizedDescription;
        } else if (event) {
            [weakSelf mergeEvents:@[event]];
        }
        [weakSelf notifyObservers];
    }];

    [self.locationManager listenForLocationEventsToQueue:dispatch_get_main_queue()
                                             withHandler:^(TLLocation *location) {
        if (weakSelf.generation != generation) {
            return;
        }
        [weakSelf mergeLocations:@[location]];
        [weakSelf notifyObservers]; }
                                              completion:^(BOOL success, NSError *error) {
        if (weakSelf.generation != generation || (success && !error)) {
            return;
        }
        weakSelf.issue = error.localizedDescription ?: @"Location monitoring unavailable.";
        [weakSelf notifyObservers];
    }];
    [self loadHistory];
}

#pragma mark - History

- (NSArray *)latest:(NSArray *)records sortedBy:(NSString *)key limit:(NSUInteger)limit {
    NSSortDescriptor *descriptor = [NSSortDescriptor sortDescriptorWithKey:key ascending:NO];
    NSArray *sorted = [records sortedArrayUsingDescriptors:@[ descriptor ]];
    return [sorted subarrayWithRange:NSMakeRange(0, MIN(limit, sorted.count))];
}

- (void)mergeEvents:(NSArray<TLTelematicsEvent *> *)incoming {
    NSMutableDictionary<NSNumber *, TLTelematicsEvent *> *records = [NSMutableDictionary dictionary];
    for (TLTelematicsEvent *event in [self.events arrayByAddingObjectsFromArray:incoming]) {
        records[@(event.eventId)] = event;
    }
    self.events = [self latest:records.allValues sortedBy:@"time" limit:RecordLimit];
}

- (void)mergeLocations:(NSArray<TLLocation *> *)incoming {
    NSMutableDictionary<NSDate *, TLLocation *> *records = [NSMutableDictionary dictionary];
    for (TLLocation *fix in [self.locations arrayByAddingObjectsFromArray:incoming]) {
        records[fix.timestamp] = fix;
    }
    self.locations = [self latest:records.allValues sortedBy:@"timestamp" limit:RecordLimit];
}

- (void)loadHistory {
    NSDate *end = NSDate.date;
    NSDate *start = [end dateByAddingTimeInterval:-HistoryInterval];
    NSUInteger generation = self.generation;
    __weak typeof(self) weakSelf = self;

    [self.locationManager queryLocationsFromDate:start
                                          toDate:end
                                       withLimit:RecordLimit
                                         toQueue:dispatch_get_main_queue()
                                     withHandler:^(NSArray<TLLocation *> *fixes, NSError *error) {
        if (weakSelf.generation != generation) {
            return;
        }
        if (error) {
            weakSelf.issue = error.localizedDescription;
        } else {
            [weakSelf mergeLocations:fixes ?: @[]];
        }
        [weakSelf notifyObservers];
    }];

    [self.activityManager queryTripsFromDate:start
                                      toDate:end
                                   withLimit:TripLimit
                                     toQueue:dispatch_get_main_queue()
                                 withHandler:^(NSArray<TLActivity *> *activities, NSError *error) {
        if (weakSelf.generation != generation) {
            return;
        }
        if (error) {
            weakSelf.issue = error.localizedDescription;
            [weakSelf notifyObservers];
            return;
        }
        NSMutableDictionary<NSUUID *, TLTrip *> *records = [NSMutableDictionary dictionary];
        for (TLActivity *activity in activities) {
            if ([activity isKindOfClass:TLTrip.class]) {
                records[activity.id] = (TLTrip *)activity;
            }
        }
        // Keep live trip updates when the history query returns the same ID.
        for (TLTrip *trip in weakSelf.trips) {
            records[trip.id] = trip;
        }
        weakSelf.trips = [weakSelf latest:records.allValues
                                 sortedBy:@"startTime"
                                    limit:TripLimit];
        [weakSelf notifyObservers];

        [weakSelf loadEventsForLatestTrip];
    }];
}

// Limit the initial event query to the most recent trip.
- (void)loadEventsForLatestTrip {
    NSUInteger generation = self.generation;
    __weak typeof(self) weakSelf = self;
    NSUUID *tripID = self.trips.firstObject.id;
    if (!tripID) {
        return;
    }
    [self.activityManager queryTelematicsEventsForTrip:tripID
                                               toQueue:dispatch_get_main_queue()
                                           withHandler:^(NSArray *events, NSError *error) {
        if (weakSelf.generation != generation) {
            return;
        }
        if (error) {
            weakSelf.issue = error.localizedDescription;
        } else {
            [weakSelf mergeEvents:events ?: @[]];
        }
        [weakSelf notifyObservers];
    }];
}

#pragma mark - Shutdown

- (void)stop {
    if (self.busy || !TLKit.isInitialized) {
        return;
    }
    self.busy = YES;
    [self notifyObservers];

    __weak typeof(self) weakSelf = self;
    [TLKit destroyWithResultToQueue:dispatch_get_main_queue()
                        withHandler:^(BOOL success, NSError *error) {
        weakSelf.busy = NO;
        if (success && !error) {
            weakSelf.generation++;
            [NSUserDefaults.standardUserDefaults removeObjectForKey:ResumeKey];
            [weakSelf.activityManager stopListeningForTripEvents];
            [weakSelf.activityManager stopListeningForTelematicsEvents];
            weakSelf.activityManager = nil;
            weakSelf.trips = @[];
            weakSelf.events = @[];
            weakSelf.locations = @[];
            [weakSelf.locationManager stopListeningForLocationEvents];
            weakSelf.locationManager = nil;
            weakSelf.authStatus = @"Not authenticated";
            weakSelf.issue = nil;
        } else {
            weakSelf.issue = error.localizedDescription ?: @"Could not stop TLKit.";
        }
        [weakSelf notifyObservers];
    }];
}

@end
