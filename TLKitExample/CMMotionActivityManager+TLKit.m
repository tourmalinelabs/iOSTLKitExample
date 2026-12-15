/* *****************************************************************************
 * CMMotionActivityManager+TLKit.m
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

#import "CMMotionActivityManager+TLKit.h"

@implementation CMMotionActivityManager (TLKit)

- (void)requestAccessWithCompletion:(dispatch_block_t)completion {
    // Core Motion presents the permission prompt on the first activity query.
    NSDate *now = NSDate.date;
    [self queryActivityStartingFromDate:[now dateByAddingTimeInterval:-60]
        toDate:now
        toQueue:NSOperationQueue.mainQueue
        withHandler:^(NSArray<CMMotionActivity *> *activities, NSError *error) {
            completion();
        }];
}

+ (NSString *)formattedAuthorizationStatus {
    if (!self.isActivityAvailable) {
        return @"Unavailable";
    }
    switch (self.authorizationStatus) {
        case CMAuthorizationStatusRestricted:
            return @"Restricted";
        case CMAuthorizationStatusDenied:
            return @"Denied";
        case CMAuthorizationStatusAuthorized:
            return @"Allowed";
        default:
            return @"Not requested";
    }
}

@end
