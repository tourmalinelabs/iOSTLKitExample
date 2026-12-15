/* *****************************************************************************
 * MonitoringSession.swift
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

import Combine
import UIKit

/// One session per process, including launches that do not create a window.
@MainActor
final class MonitoringSession: ObservableObject {
    enum Phase: String {
        case stopped = "Start TLKit"
        case starting = "Starting…"
        case running = "Stop TLKit"
        case stopping = "Stopping…"

        var isBusy: Bool {
            self == .starting || self == .stopping
        }
    }

    private enum HistoryLimits {
        static let trips = 10
        static let records = 20
        static let interval: TimeInterval = 7 * 24 * 60 * 60
    }

    @Published private(set) var phase = Phase.stopped
    @Published private(set) var status = "Not authenticated"
    @Published private(set) var trips: [TLTrip] = []
    @Published private(set) var locations: [TLLocation] = []
    @Published private(set) var events: [TLTelematicsEvent] = []
    @Published private(set) var issue: String?

    private var activityManager: TLActivityManager?
    private var locationManager: TLLocationManager?
    private var launchOptions: [UIApplication.LaunchOptionsKey: Any]?

    // Ignore delayed callbacks from an earlier session after a stop and restart.
    private var sessionID = UUID()
    private let resumeKey = "resumeMonitoring"

    var summary: String {
        let description = phase == .running ? "Automatic · " + status : status
        return [description, issue]
            .compactMap { $0 }
            .joined(separator: "\n")
    }

    /// Forward launch options even when iOS starts the app without a window.
    func restore(_ options: [UIApplication.LaunchOptionsKey: Any]?) {
        launchOptions = options
        if UserDefaults.standard.bool(forKey: resumeKey) { start() }
    }

    /// Ignore repeated taps while TLKit is starting or stopping.
    func toggle() {
        switch phase {
        case .stopped: start()
        case .running: stop()
        case .starting, .stopping: break
        }
    }

    private func start() {
        guard let key = Bundle.main.object(forInfoDictionaryKey: "TLKitAPIKey") as? String, !key.isEmpty
                else {
            issue = "Set TLKIT_API_KEY in Configuration/Examples.xcconfig and rebuild."
            return
        }

        // Use the same external ID for the profile and the authentication hash.
        let profile = TLLaunchOptions()
        let externalID = "BC-88329"
        profile.externalId = externalID
        profile.addGroupExternalIds(["team_blue"], toOrgId: 123)
        var options: [AnyHashable: Any] = [TLLaunchOptionsKey: profile]
        if let launchOptions {
            options[TLAppDelegateLaunchOptionsKey] = launchOptions
        }

        phase = .starting
        issue = nil
        let id = UUID()
        sessionID = id
        TLKit.initWithApiKey(
            key,
            area: .US,
            hashedId: TLDigest.sha256(externalID),
            authHandler: { @Sendable [weak self] status, error in
                let message = switch status {
                case .authenticated: "Authenticated"
                case .none: "Waiting for authentication"
                default: error?.localizedDescription ?? "Authentication failed (\(status.rawValue))"
                }
                Task { @MainActor in
                    guard let self, self.sessionID == id else { return }
                    self.status = message
                }
            },
            mode: .automatic,
            launchOptions: options,
            withResultTo: .main,
            withHandler: { [weak self] success, error in
                guard let self, self.sessionID == id else { return }
                guard success, error == nil else {
                    self.sessionID = UUID()
                    self.phase = .stopped
                    self.issue = error?.localizedDescription ?? "Could not start TLKit."
                    return
                }
                UserDefaults.standard.set(true, forKey: self.resumeKey)
                self.phase = .running
                self.monitor()
            }
        )
    }

    private func stop() {
        phase = .stopping
        TLKit.destroyWithResult(to: .main) { [weak self] success, error in
            guard let self else { return }
            guard success, error == nil else {
                self.issue = error?.localizedDescription ?? "Could not stop TLKit."
                self.phase = .running
                return
            }
            UserDefaults.standard.removeObject(forKey: self.resumeKey)
            self.sessionID = UUID()
            self.activityManager?.stopListeningForTripEvents()
            self.activityManager?.stopListeningForTelematicsEvents()
            self.locationManager?.stopListeningForLocationEvents()
            self.activityManager = nil
            self.locationManager = nil
            self.trips = []
            self.events = []
            self.locations = []
            self.status = "Not authenticated"
            self.issue = nil
            self.phase = .stopped
        }
    }

    // MARK: - Live updates

    private func monitor() {
        let activity = TLActivityManager()
        let location = TLLocationManager()
        activityManager = activity
        locationManager = location

        activity.listenForTripEvents(to: .main) { [weak self, weak activity] event, error in
            guard let self, let activity, self.activityManager === activity else { return }
            if let error {
                self.issue = error.localizedDescription
                return
            }
            guard let event else { return }
            var trips = self.trips.filter { $0.id != event.activity.id }
            if event.type != .removed, let trip = event.activity as? TLTrip { trips.append(trip) }
            self.trips = Array(trips.sorted { $0.startTime > $1.startTime }.prefix(HistoryLimits.trips))
        }

        activity.listenForTelematicsEvents(to: .main) { [weak self, weak activity] event, error in
            guard let self, let activity, self.activityManager === activity else { return }
            if let error {
                self.issue = error.localizedDescription
                return
            }
            if let event { self.mergeEvents([event]) }
        }

        let id = sessionID
        location.listenForLocationEvents(
            to: .main,
            withHandler: { [weak self, weak location] fix in
                guard let self, let location, self.locationManager === location else { return }
                self.mergeLocations([fix])
            },
            completion: { [weak self] success, error in
                guard !success || error != nil else { return }
                let message = error?.localizedDescription ?? "Location monitoring unavailable."
                Task { @MainActor in
                    guard let self, self.sessionID == id else { return }
                    self.issue = message
                }
            }
        )
        loadHistory()
    }

    // MARK: - History

    // Register listeners first, then merge the initial snapshot with live updates.
    private func loadHistory() {

        let end = Date()
        let start = end.addingTimeInterval(-HistoryLimits.interval)
        let id = sessionID

        locationManager?.queryLocations(
            from: start,
            to: end,
            withLimit: Int32(HistoryLimits.records),
            to: .main
        ) { [weak self] fixes, error in
            guard let self, self.sessionID == id else { return }
            if let error {
                self.issue = error.localizedDescription
                return
            }
            self.mergeLocations(fixes ?? [])
        }

        activityManager?.queryTrips(
            from: start,
            to: end,
            withLimit: Int32(HistoryLimits.trips),
            to: .main
        ) { [weak self] results, error in
            guard let self, self.sessionID == id else { return }
            if let error {
                self.issue = error.localizedDescription
                return
            }
            let history = (results ?? []).compactMap { $0 as? TLTrip }
            // Keep live trip updates when the history query returns the same ID.
            let byID = Dictionary(
                (self.trips + history).map { ($0.id, $0) },
                uniquingKeysWith: { first, _ in first }
            )
            self.trips = Array(byID.values.sorted { $0.startTime > $1.startTime }.prefix(HistoryLimits.trips))
            self.loadEventsForLatestTrip()
        }
    }

    // Limit the initial event query to the most recent trip.
    private func loadEventsForLatestTrip() {
        let id = sessionID
        guard let latest = trips.first else { return }
        activityManager?.queryTelematicsEvents(forTrip: latest.id, to: .main) {
            [weak self] events, error in
            guard let self, self.sessionID == id else { return }
            if let error {
                self.issue = error.localizedDescription
                return
            }
            self.mergeEvents(events as? [TLTelematicsEvent] ?? [])
        }
    }

    private func mergeEvents(_ incoming: [TLTelematicsEvent]) {
        let unique = Dictionary(
            (incoming + events).map { ($0.eventId, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        events = Array(unique.values.sorted { $0.time > $1.time }.prefix(HistoryLimits.records))
    }

    private func mergeLocations(_ incoming: [TLLocation]) {
        let unique = Dictionary(
            (incoming + locations).map { ($0.timestamp, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        locations = Array(unique.values.sorted { $0.timestamp > $1.timestamp }.prefix(HistoryLimits.records))
    }
}
