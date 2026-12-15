/* *****************************************************************************
 * TripsTableViewController.m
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

#import "TripsTableViewController.h"
#import "TripCell.h"
#import "AppDelegate.h"

@interface TripsTableViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, weak) IBOutlet UITableView *tableView;
@end

@implementation TripsTableViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Trips";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.tableView.allowsSelection = NO;
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(refresh:)
                                               name:TLKitStatusDidChangeNotification
                                             object:AppDelegate.instance.session];
}

- (void)refresh:(NSNotification *)notification {
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return MAX(1, AppDelegate.instance.session.trips.count);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSArray *records = AppDelegate.instance.session.trips;
    if (!records.count) {
        UITableViewCell *empty = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                                        reuseIdentifier:nil];
        UIListContentConfiguration *content = UIListContentConfiguration.cellConfiguration;
        content.text = @"No data yet";
        empty.contentConfiguration = content;
        return empty;
    }
    TripCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TripCellIdentifier"
                                                     forIndexPath:indexPath];
    [cell configureCellWithTrip:records[indexPath.row]];
    return cell;
}

@end
