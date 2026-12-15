/* *****************************************************************************
 * ExampleApp.swift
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

import SwiftUI

@main
struct ExampleApp: App {
    // Use the same session for SwiftUI and background app launches.
    @UIApplicationDelegateAdaptor(ExampleDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            Dashboard(session: delegate.session)
        }
    }
}

private struct Dashboard: View {
    @ObservedObject var session: MonitoringSession
    @StateObject private var permissions = Permissions()

    var body: some View {
        NavigationView {
            List {
                permissionsSection
                monitoringSection
                if session.phase == .running {
                    historySection
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("TLKit Example")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    navigationTitle
                }
            }
        }
        .navigationViewStyle(.stack)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) {
            _ in
            permissions.refresh()
        }
    }

    private var navigationTitle: some View {
        HStack(spacing: 7) {
            // Clip the same wordmark used by the launch screen to its symbol.
            Image("Logo")
                .resizable()
                .frame(width: 129, height: 58)
                .frame(width: 40, height: 28, alignment: .leading)
                .clipped()
            Text("TLKit Example").font(.system(size: 21, weight: .bold))
            Text("(SwiftUI)").font(.system(size: 16, weight: .medium)).foregroundColor(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tourmo TLKit Example (SwiftUI)")
        .accessibilityAddTraits(.isHeader)
    }

    private var permissionsSection: some View {
        Section {
            Button(action: permissions.requestLocation) {
                permission("Location", "location", permissions.locationStatus)
            }
            Button(action: permissions.requestMotion) {
                permission(
                    "Motion & Fitness",
                    "figure.walk",
                    permissions.motionStatus,
                    enabled: permissions.motionAvailable
                )
            }
            .disabled(!permissions.motionAvailable)
            Button(action: permissions.openSettings) {
                Label("Open Settings", systemImage: "gear")
            }
        } header: {
            Text("Permissions")
        } footer: {
            Text("For automatic trips, enable Always and Precise Location.")
        }
    }

    private var monitoringSection: some View {
        Section {
            Button(action: session.toggle) {
                Label(
                    session.phase.rawValue,
                    systemImage: session.phase == .running ? "stop.circle" : "play.circle"
                )
            }
            .foregroundColor(session.phase == .running ? .red : .accentColor)
            .disabled(session.phase.isBusy)
        } header: {
            HStack {
                Text("TLKit")
                Spacer()
                Text(TLKit.version()).font(.caption).fontWeight(.regular)
            }
        } footer: {
            Text(session.summary)
        }
    }

    private var historySection: some View {
        Section("History") {
            ForEach(History.allCases) { history in
                NavigationLink {
                    HistoryList(history: history, session: session)
                } label: {
                    Label {
                        Text(history.rawValue).foregroundColor(.primary)
                    } icon: {
                        Image(systemName: history.symbol).foregroundColor(.secondary)
                    }
                }
            }
        }
    }

    private func permission(
        _ title: String,
        _ symbol: String,
        _ status: Permissions.Status,
        enabled: Bool = true
    ) -> some View {
        HStack {
            Label {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).foregroundColor(enabled ? .primary : .secondary)
                    HStack(spacing: 6) {
                        Circle().fill(Color(uiColor: status.color)).frame(width: 8, height: 8)
                        Text(status.text).font(.subheadline).foregroundColor(.secondary)
                    }
                }
            } icon: {
                Image(systemName: symbol).foregroundColor(.secondary)
            }
            Spacer()
            if enabled {
                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundColor(
                    Color(uiColor: .tertiaryLabel)
                )
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct HistoryList: View {
    let history: History
    @ObservedObject var session: MonitoringSession

    var body: some View {
        let rows = history.rows(in: session)
        List {
            if rows.isEmpty { Text("No data yet") }
            ForEach(rows) { row in
                Text(row.lines.joined(separator: "\n"))
            }
        }
        .font(.subheadline)
        .listStyle(.plain)
        .navigationTitle(history.rawValue)
        .navigationBarTitleDisplayMode(.inline)
    }
}
