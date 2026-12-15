/* *****************************************************************************
 * History.swift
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

import CoreLocation
import Foundation

/// Keep navigation stable while new readings change the contents of a screen.
enum History: String, CaseIterable, Identifiable {
    case trips = "Trips"
    case events = "Driving events"
    case locations = "Locations"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .trips: "car"
        case .events: "waveform.path.ecg"
        case .locations: "mappin"
        }
    }

    struct Row: Identifiable {
        let id: String
        let lines: [String]
    }

    @MainActor
    func rows(in session: MonitoringSession) -> [Row] {
        switch self {
        case .trips:
            session.trips.map { trip in
                let route = trip.locations as? [CLLocation]
                return Row(
                    id: trip.id.uuidString,
                    lines: [
                        "ID: \(trip.id.uuidString)",
                        "Type: \(trip.typeStr)",
                        "State: \(trip.stateStr)",
                        "Analysis state: \(trip.analysisStateStr)",
                        "Distance: \(trip.distance.formatted()) meters",
                        "Start time: \(timestamp(trip.startTime, in: trip.startTimeZone))",
                        "End time: \(timestamp(trip.endTime, in: trip.endTimeZone))",
                        "Start location: \(coordinates(route?.first?.coordinate))",
                        "End location: \(coordinates(route?.last?.coordinate))",
                        "Start address: \(address(trip.startAddress))",
                        "End address: \(address(trip.endAddress))",
                    ]
                )
            }
        case .events:
            session.events.map { event in
                Row(
                    id: String(event.eventId),
                    lines: [
                        "Trip ID: \(event.tripId.uuidString)",
                        "Type: \(event.typeStr)",
                        "Time: \(timestamp(event.time, in: event.timeZone))",
                        "Duration (seconds): \(event.duration.formatted())",
                        "Coordinate: \(coordinates(.init(latitude: event.latitude, longitude: event.longitude)))",
                        "Speed: \(event.speed.formatted())",
                        "Severity: \(event.severity.formatted())",
                    ]
                )
            }
        case .locations:
            session.locations.map { fix in
                Row(
                    id: String(fix.timestamp.timeIntervalSince1970),
                    lines: [
                        "Location: \(coordinates(fix.coordinate))",
                        "Time: \(timestamp(fix.timestamp, in: fix.timezone))",
                        "Address: \(address(fix.address))",
                        "State: \(fix.activityStateStr)",
                    ]
                )
            }
        }
    }

    private func coordinates(_ point: CLLocationCoordinate2D?) -> String {
        guard let point else { return "–" }
        return String(format: "%.6f, %.6f", point.latitude, point.longitude)
    }

    private func address(_ value: String?) -> String {
        guard let value, !value.isEmpty else { return "–" }
        return value
    }

    // A trip may cross time zones. Display each endpoint in its original zone.
    private func timestamp(_ date: Date, in zone: TimeZone) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .standard, timeZone: zone))
    }
}
