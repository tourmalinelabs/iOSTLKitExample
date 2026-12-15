/* *****************************************************************************
 * LandingTableViewController.m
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

#import "LandingTableViewController.h"
#import "AppDelegate.h"
#import "CLLocationManager+TLKit.h"
#import "CMMotionActivityManager+TLKit.h"
#import <TLKit/TLKit.h>

typedef NS_ENUM(NSInteger, DashboardSection) {
    DashboardSectionPermissions,
    DashboardSectionMonitoring,
    DashboardSectionHistory
};

@interface LandingTableViewController () <CLLocationManagerDelegate>
@property (nonatomic, strong) CLLocationManager *locationManager;
@property (nonatomic, strong) CMMotionActivityManager *motionManager;
@end

@implementation LandingTableViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"TLKit Example";
    self.navigationItem.titleView = [self makeTitleView];
    // Permission subtitles must fit even at larger Dynamic Type sizes.
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 60;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"row"];
    self.locationManager = [CLLocationManager new];
    self.locationManager.delegate = self;
    self.motionManager = [CMMotionActivityManager new];

    // Refresh permissions when the user returns from Settings.
    for (NSNotificationName name in @[TLKitStatusDidChangeNotification, UIApplicationDidBecomeActiveNotification]) {
        [NSNotificationCenter.defaultCenter addObserver:self
                                               selector:@selector(refresh:)
                                                   name:name
                                                 object:nil];
    }
}

- (UIView *)makeTitleView {
    // Use the symbol from the launch screen's Tourmo wordmark.
    UIImageView *mark = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"Logo"]];
    mark.layer.contentsRect = CGRectMake(0, 0.26, 0.31, 0.48);
    // The navigation bar can temporarily provide less height during layout.
    // Cap the symbol's size and let it shrink proportionally with the title.
    [mark.widthAnchor constraintLessThanOrEqualToConstant:40].active = YES;
    [mark.heightAnchor constraintEqualToAnchor:mark.widthAnchor multiplier:28.0 / 40.0].active = YES;

    UILabel *heading = [UILabel new];
    heading.text = self.title;
    heading.font = [UIFont systemFontOfSize:21 weight:UIFontWeightBold];
    UILabel *language = [UILabel new];
    language.text = @"(ObjC)";
    language.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    language.textColor = UIColor.secondaryLabelColor;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[ mark, heading, language ]];
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 7;
    stack.isAccessibilityElement = YES;
    stack.accessibilityLabel = @"Tourmo TLKit Example (ObjC)";
    stack.accessibilityTraits = UIAccessibilityTraitHeader;
    return stack;
}

#pragma mark - Permission status

- (UIColor *)locationColor {
    switch (self.locationManager.authorizationStatus) {
        case kCLAuthorizationStatusAuthorizedAlways:
            return self.locationManager.accuracyAuthorization == CLAccuracyAuthorizationFullAccuracy
            ? UIColor.systemGreenColor
            : UIColor.systemOrangeColor;
        case kCLAuthorizationStatusDenied:
        case kCLAuthorizationStatusRestricted:
            return UIColor.systemRedColor;
        default:
            return UIColor.systemOrangeColor;
    }
}

- (UIColor *)motionColor {
    if (!CMMotionActivityManager.isActivityAvailable) {
        return UIColor.systemGrayColor;
    }
    switch (CMMotionActivityManager.authorizationStatus) {
        case CMAuthorizationStatusAuthorized:
            return UIColor.systemGreenColor;
        case CMAuthorizationStatusRestricted:
        case CMAuthorizationStatusDenied:
            return UIColor.systemRedColor;
        default:
            return UIColor.systemOrangeColor;
    }
}

- (NSAttributedString *)subtitleForStatus:(NSString *)status color:(UIColor *)color {
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:@"● " attributes:@{
        NSForegroundColorAttributeName : color,
        NSFontAttributeName : [UIFont systemFontOfSize:10],
        NSBaselineOffsetAttributeName : @1
    }];
    [text appendAttributedString:[[NSAttributedString alloc] initWithString:status]];
    return text;
}

- (void)refresh:(NSNotification *)notification {
    [self.tableView reloadData];
}

- (void)locationManagerDidChangeAuthorization:(CLLocationManager *)manager {
    [self.tableView reloadData];
}

#pragma mark - Dashboard sections

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return TLKit.isInitialized && !AppDelegate.instance.session.busy ? 3 : 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section == DashboardSectionMonitoring ? 1 : 3;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == DashboardSectionPermissions) {
        return @"Permissions";
    }
    if (section == DashboardSectionMonitoring) {
        return @"TLKit";
    }
    return @"History";
}

- (void)tableView:(UITableView *)tableView
willDisplayHeaderView:(UIView *)view
       forSection:(NSInteger)section {
    if (![view isKindOfClass:UITableViewHeaderFooterView.class]) {
        return;
    }
    UIListContentConfiguration *content = UIListContentConfiguration.groupedHeaderConfiguration;
    content.text = [self tableView:tableView titleForHeaderInSection:section];
    content.secondaryText = section == DashboardSectionMonitoring ? TLKit.version : nil;
    content.prefersSideBySideTextAndSecondaryText = YES;
    content.secondaryTextProperties.font = [UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];
    ((UITableViewHeaderFooterView *)view).contentConfiguration = content;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == DashboardSectionPermissions) {
        return @"For automatic trips, enable Always and Precise Location.";
    }
    if (section != DashboardSectionMonitoring) {
        return nil;
    }

    MonitoringSession *session = AppDelegate.instance.session;
    NSString *status = session.authStatus;
    if (TLKit.isInitialized) {
        status = [@"Automatic · " stringByAppendingString:status];
    }
    return session.issue ? [status stringByAppendingFormat:@"\n%@", session.issue] : status;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"row" forIndexPath:indexPath];
    UIListContentConfiguration *content = UIListContentConfiguration.subtitleCellConfiguration;
    NSInteger row = indexPath.row;
    BOOL enabled = YES;
    UIColor *accent = nil;
    NSString *status = nil;
    if (indexPath.section == DashboardSectionPermissions) {
        content.text = @[ @"Location", @"Motion & Fitness", @"Open Settings" ][row];
        content.image = [UIImage systemImageNamed:@[ @"location", @"figure.walk", @"gear" ][row]];
        if (row == 0) {
            status = self.locationManager.formattedAuthorizationStatus;
            content.secondaryAttributedText = [self subtitleForStatus:status color:self.locationColor];
        } else if (row == 1) {
            enabled = CMMotionActivityManager.isActivityAvailable;
            status = CMMotionActivityManager.formattedAuthorizationStatus;
            content.secondaryAttributedText = [self subtitleForStatus:status color:self.motionColor];
        } else {
            accent = self.view.tintColor;
        }
    } else if (indexPath.section == DashboardSectionMonitoring) {
        accent = TLKit.isInitialized ? UIColor.systemRedColor : self.view.tintColor;
        enabled = !AppDelegate.instance.session.busy;
        content.text = TLKit.isInitialized ? @"Stop TLKit" : @"Start TLKit";
        if (!enabled) {
            content.text = TLKit.isInitialized ? @"Stopping…" : @"Starting…";
        }
        content.image = [UIImage systemImageNamed:TLKit.isInitialized ? @"stop.circle" : @"play.circle"];
    } else {
        content.text = @[ @"Trips", @"Driving events", @"Locations" ][row];
        content.image = [UIImage systemImageNamed:@[ @"car", @"waveform.path.ecg", @"mappin" ][row]];
    }
    content.textProperties.color = enabled ? (accent ?: UIColor.labelColor) : UIColor.secondaryLabelColor;
    content.imageProperties.tintColor =
    enabled ? (accent ?: UIColor.secondaryLabelColor) : UIColor.tertiaryLabelColor;
    content.textToSecondaryTextVerticalPadding = 3;
    cell.accessibilityLabel =
    status ? [NSString stringWithFormat:@"%@, %@", content.text, status] : content.text;
    content.secondaryTextProperties.numberOfLines = 0;
    content.secondaryTextProperties.color = UIColor.secondaryLabelColor;
    cell.accessoryType = enabled && (status || indexPath.section == DashboardSectionHistory)
    ? UITableViewCellAccessoryDisclosureIndicator
    : UITableViewCellAccessoryNone;
    cell.contentConfiguration = content;
    cell.userInteractionEnabled = enabled;
    cell.accessibilityTraits = enabled ? UIAccessibilityTraitButton : UIAccessibilityTraitNotEnabled;
    return cell;
}

#pragma mark - Actions

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == DashboardSectionHistory) {
        [self performSegueWithIdentifier:@[ @"trips", @"events", @"locations" ][indexPath.row] sender:self];
    } else if (indexPath.section == DashboardSectionMonitoring) {
        MonitoringSession *session = AppDelegate.instance.session;
        if (TLKit.isInitialized) {
            [session stop];
        } else {
            [session start];
        }
    } else if (indexPath.row == 0) {
        [self requestLocationAccess];
    } else if (indexPath.row == 1) {
        [self requestMotionAccess];
    } else {
        [self openSettings];
    }
}

// Request background access only after the user grants foreground access.
- (void)requestLocationAccess {
    switch (self.locationManager.authorizationStatus) {
        case kCLAuthorizationStatusNotDetermined:
            [self.locationManager requestWhenInUseAuthorization];
            break;
        case kCLAuthorizationStatusAuthorizedWhenInUse:
            [self.locationManager requestAlwaysAuthorization];
            break;
        default:
            [self openSettings];
            break;
    }
}

- (void)requestMotionAccess {
    if (CMMotionActivityManager.authorizationStatus != CMAuthorizationStatusNotDetermined) {
        [self openSettings];
        return;
    }

    __weak typeof(self) weakSelf = self;
    [self.motionManager requestAccessWithCompletion:^{
        [weakSelf.tableView reloadData];
    }];
}

- (void)openSettings {
    NSURL *url = [NSURL URLWithString:UIApplicationOpenSettingsURLString];
    [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
}

@end
