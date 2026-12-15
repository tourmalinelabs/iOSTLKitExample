/* *****************************************************************************
 * Permissions.swift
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
import CoreLocation
import CoreMotion
import UIKit

/// Keeps the dashboard in sync with system authorization and device capabilities.
@MainActor
final class Permissions: NSObject, ObservableObject, CLLocationManagerDelegate {
    struct Status {
        let text: String
        let color: UIColor
    }

    private let location = CLLocationManager()
    let motionAvailable = CMMotionActivityManager.isActivityAvailable()
    private let motion = CMMotionActivityManager()

    @Published private(set) var locationStatus = Status(text: "Not requested", color: .systemOrange)
    @Published private(set) var motionStatus = Status(text: "Not requested", color: .systemOrange)

    override init() {
        super.init()
        location.delegate = self
        refresh()
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in refresh() }
    }

    /// Recheck both permissions when the app returns from Settings.
    func refresh() {
        let precise = location.accuracyAuthorization == .fullAccuracy
        let accuracy = precise ? "Precise" : "Approximate"
        // Automatic trips need both background access and full accuracy.
        locationStatus =
            switch location.authorizationStatus {
            case .authorizedAlways:
                Status(text: "Always · \(accuracy)", color: precise ? .systemGreen : .systemOrange)
            case .authorizedWhenInUse:
                Status(text: "While using · \(accuracy)", color: .systemOrange)
            case .restricted: Status(text: "Restricted", color: .systemRed)
            case .denied: Status(text: "Denied", color: .systemRed)
            default: Status(text: "Not requested", color: .systemOrange)
            }

        guard motionAvailable else {
            motionStatus = Status(text: "Unavailable", color: .systemGray)
            return
        }
        motionStatus =
            switch CMMotionActivityManager.authorizationStatus() {
            case .authorized: Status(text: "Allowed", color: .systemGreen)
            case .denied: Status(text: "Denied", color: .systemRed)
            case .restricted: Status(text: "Restricted", color: .systemRed)
            default: Status(text: "Not requested", color: .systemOrange)
            }
    }

    // Ask for background access only after the user grants foreground access.
    func requestLocation() {
        switch location.authorizationStatus {
        case .notDetermined: location.requestWhenInUseAuthorization()
        case .authorizedWhenInUse: location.requestAlwaysAuthorization()
        default: openSettings()
        }
    }

    func requestMotion() {
        guard motionAvailable else { return }
        guard CMMotionActivityManager.authorizationStatus() == .notDetermined else {
            openSettings()
            return
        }
        // The first activity query triggers the Core Motion permission prompt.
        let now = Date()
        motion.queryActivityStarting(from: now.addingTimeInterval(-60), to: now, to: .main) {
            [weak self] _, _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}
