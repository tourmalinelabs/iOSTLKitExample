/* *****************************************************************************
 * MonitoringSession.h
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

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Posted on the main queue when the session status or history changes.
FOUNDATION_EXPORT NSNotificationName const TLKitStatusDidChangeNotification;

@class TLTrip, TLTelematicsEvent, TLLocation;

/// Owns the TLKit managers for the lifetime of the app, across all scenes.
@interface MonitoringSession : NSObject

@property (nonatomic, readonly, copy) NSString *authStatus;
@property (nonatomic, readonly, getter=isBusy) BOOL busy;
@property (nonatomic, readonly, nullable, copy) NSString *issue;

@property (nonatomic, readonly, copy) NSArray<TLTrip *> *trips;
@property (nonatomic, readonly, copy) NSArray<TLTelematicsEvent *> *events;
@property (nonatomic, readonly, copy) NSArray<TLLocation *> *locations;

/// Pass launch options before connecting a scene so background launches can resume monitoring.
- (void)restoreWithLaunchOptions:(nullable NSDictionary<UIApplicationLaunchOptionsKey, id> *)options;

/// Start automatic monitoring and remember the choice after initialization succeeds.
- (void)start;

/// Destroy TLKit and clear the restart preference only if shutdown succeeds.
- (void)stop;

@end

NS_ASSUME_NONNULL_END
