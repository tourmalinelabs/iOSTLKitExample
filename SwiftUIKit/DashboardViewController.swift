/* *****************************************************************************
 * DashboardViewController.swift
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

final class DashboardViewController: UITableViewController {
    private enum Section: Int {
        case permissions
        case monitoring
        case history
    }

    private let session: MonitoringSession
    private let permissions = Permissions()
    private var subscriptions = Set<AnyCancellable>()

    init(session: MonitoringSession) {
        self.session = session
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "TLKit Example"
        navigationItem.titleView = makeTitleView()
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "row")

        session.objectWillChange.merge(with: permissions.objectWillChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.tableView.reloadData() }
            .store(in: &subscriptions)
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in self?.permissions.refresh() }
            .store(in: &subscriptions)
    }

    private func makeTitleView() -> UIView {
        // Show only the symbol from the launch screen's Tourmo wordmark.
        let mark = UIImageView(image: UIImage(named: "Logo"))
        mark.layer.contentsRect = CGRect(x: 0, y: 0.26, width: 0.31, height: 0.48)
        // The navigation bar can temporarily provide less height during layout.
        // Cap the symbol's size and let it shrink proportionally with the title.
        mark.widthAnchor.constraint(lessThanOrEqualToConstant: 40).isActive = true
        mark.heightAnchor.constraint(equalTo: mark.widthAnchor, multiplier: 28.0 / 40.0).isActive = true
        let heading = UILabel()
        heading.text = title
        heading.font = .systemFont(ofSize: 21, weight: .bold)
        let language = UILabel()
        language.text = "(Swift)"
        language.font = .systemFont(ofSize: 16, weight: .medium)
        language.textColor = .secondaryLabel
        let stack = UIStackView(arrangedSubviews: [mark, heading, language])
        stack.alignment = .center
        stack.spacing = 7
        stack.isAccessibilityElement = true
        stack.accessibilityLabel = "Tourmo TLKit Example (Swift)"
        stack.accessibilityTraits = .header
        return stack
    }

    private func subtitle(_ status: Permissions.Status) -> NSAttributedString {
        let text = NSMutableAttributedString(
            string: "● ",
            attributes: [
                .foregroundColor: status.color,
                .font: UIFont.systemFont(ofSize: 10),
                .baselineOffset: 1
            ]
        )
        text.append(NSAttributedString(string: status.text))
        return text
    }

    // MARK: - Dashboard sections

    override func numberOfSections(in tableView: UITableView) -> Int { session.phase == .running ? 3 : 2 }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .permissions: 3
        case .monitoring: 1
        default: History.allCases.count
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .permissions: "Permissions"
        case .monitoring: "TLKit"
        default: "History"
        }
    }

    override func tableView(
        _ tableView: UITableView,
        willDisplayHeaderView view: UIView,
        forSection section: Int
    ) {
        guard let header = view as? UITableViewHeaderFooterView else { return }
        var content = UIListContentConfiguration.groupedHeader()
        content.text = self.tableView(tableView, titleForHeaderInSection: section)
        content.secondaryText = section == Section.monitoring.rawValue ? TLKit.version() : nil
        content.prefersSideBySideTextAndSecondaryText = true
        content.secondaryTextProperties.font = .preferredFont(forTextStyle: .caption1)
        header.contentConfiguration = content
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .permissions: "For automatic trips, enable Always and Precise Location."
        case .monitoring: session.summary
        default: nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "row", for: indexPath)
        var content = UIListContentConfiguration.subtitleCell()
        var enabled = true
        var accent: UIColor?
        var permission: Permissions.Status?
        switch (Section(rawValue: indexPath.section), indexPath.row) {
        case (.permissions, 0):
            content.text = "Location"
            permission = permissions.locationStatus
            content.image = UIImage(systemName: "location")
        case (.permissions, 1):
            content.text = "Motion & Fitness"
            permission = permissions.motionStatus
            content.image = UIImage(systemName: "figure.walk")
            enabled = permissions.motionAvailable
        case (.permissions, _):
            accent = view.tintColor
            content.text = "Open Settings"
            content.image = UIImage(systemName: "gear")
        case (.monitoring, _):
            accent = session.phase == .running ? .systemRed : view.tintColor
            content.text = session.phase.rawValue
            content.image = UIImage(systemName: session.phase == .running ? "stop.circle" : "play.circle")
            enabled = !session.phase.isBusy
        default:
            let history = History.allCases[indexPath.row]
            content.text = history.rawValue
            content.image = UIImage(systemName: history.symbol)
        }
        if let permission {
            content.secondaryAttributedText = subtitle(permission)
            content.secondaryTextProperties.numberOfLines = 0
            content.textToSecondaryTextVerticalPadding = 3
        }
        cell.accessibilityLabel = [content.text, permission?.text].compactMap { $0 }.joined(separator: ", ")
        cell.accessoryType =
            enabled && (permission != nil || indexPath.section == Section.history.rawValue)
            ? .disclosureIndicator : .none
        content.textProperties.color = enabled ? (accent ?? .label) : .secondaryLabel
        content.imageProperties.tintColor = enabled ? (accent ?? .secondaryLabel) : .tertiaryLabel
        content.secondaryTextProperties.color = .secondaryLabel
        cell.contentConfiguration = content
        cell.selectionStyle = enabled ? .default : .none
        cell.accessibilityTraits = enabled ? .button : .staticText
        return cell
    }

    // MARK: - Actions

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch (Section(rawValue: indexPath.section), indexPath.row) {
        case (.permissions, 0): permissions.requestLocation()
        case (.permissions, 1): permissions.requestMotion()
        case (.permissions, 2): permissions.openSettings()
        case (.monitoring, _): session.toggle()
        case (.history, _):
            let screen = HistoryViewController(history: History.allCases[indexPath.row], session: session)
            navigationController?.pushViewController(screen, animated: true)
        default: break
        }
    }
}

// MARK: - History

private final class HistoryViewController: UITableViewController {
    private let history: History
    private let session: MonitoringSession
    private var rows: [History.Row] = []
    private var subscription: AnyCancellable?

    init(history: History, session: MonitoringSession) {
        self.history = history
        self.session = session
        super.init(style: .plain)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = history.rawValue
        navigationItem.largeTitleDisplayMode = .never
        tableView.allowsSelection = false
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "record")
        // Read the updated values after @Published has committed its change.
        subscription = session.objectWillChange.receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.reload() }
        reload()
    }

    private func reload() {
        rows = history.rows(in: session)
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        max(1, rows.count)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "record", for: indexPath)
        var content = UIListContentConfiguration.cell()
        content.textProperties.font = .preferredFont(forTextStyle: .subheadline)
        content.textProperties.numberOfLines = 0
        content.text = rows.isEmpty ? "No data yet" : rows[indexPath.row].lines.joined(separator: "\n")
        cell.contentConfiguration = content
        return cell
    }
}
