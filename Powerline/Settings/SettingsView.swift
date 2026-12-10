import ServiceManagement
import SwiftUI

/// Вікно налаштувань: мова, автозапуск, адреса, нагадування, про програму.
struct SettingsView: View {
    @Bindable var model: AppModel
    @Environment(\.openURL) private var openURL

    private var prefs: Preferences { model.prefs }

    var body: some View {
        @Bindable var prefs = model.prefs
        @Bindable var updates = model.updates
        Form {
            Section(L10n.general) {
                Picker(L10n.languageLabel, selection: $prefs.language) {
                    ForEach(AppLanguage.allCases) { Text(verbatim: $0.nativeName).tag($0) }
                }
                .pickerStyle(.segmented)

                Toggle(isOn: Binding(get: { model.loginItem.state != .disabled },
                                     set: { model.loginItem.setEnabled($0) })) {
                    Text(verbatim: L10n.launchAtLogin)
                    Text(verbatim: L10n.launchAtLoginHint)
                }
                if model.loginItem.state == .requiresApproval {
                    hint(L10n.loginNeedsApproval, color: Tokens.Power.possible) {
                        SMAppService.openSystemSettingsLoginItems()
                    }
                }
                if let error = model.loginItem.lastError {
                    Text(verbatim: error).font(.caption).foregroundStyle(.red)
                }

                Toggle(L10n.showCountdown, isOn: $prefs.showsCountdown)
            }

            Section(L10n.location) {
                Picker(L10n.region, selection: $model.regionID) {
                    ForEach(model.regions) { region in
                        Text(verbatim: "\(region.localizedTitle) — \(region.localizedOperator)").tag(region.id)
                    }
                }
                Picker(L10n.group, selection: $model.group) {
                    if model.group == nil { Text(verbatim: L10n.chooseGroup).tag(String?.none) }
                    ForEach(model.groups, id: \.self) { Text(verbatim: L10n.groupName($0)).tag(String?.some($0)) }
                }
                Button(L10n.findGroup) { openURL(model.siteURL) }
                    .buttonStyle(.link)
            }

            Section(L10n.notifications) {
                Toggle(L10n.notifyBefore, isOn: $prefs.notificationsEnabled)
                Group {
                    Picker(L10n.leadTime, selection: $prefs.leadMinutes) {
                        ForEach(Preferences.leadTimes, id: \.self) { Text(verbatim: L10n.minutes($0)).tag($0) }
                    }
                    Toggle(L10n.notifyPossible, isOn: $prefs.notifyPossible)
                    Toggle(L10n.notifyPowerBack, isOn: $prefs.notifyPowerBack)
                    Picker(L10n.alertStyle, selection: $prefs.alertStyle) {
                        Text(verbatim: L10n.styleStandard).tag(Preferences.AlertStyle.standard)
                        Text(verbatim: L10n.styleCritical).tag(Preferences.AlertStyle.critical)
                    }
                    .pickerStyle(.menu)
                    if prefs.alertStyle == .critical {
                        Text(verbatim: L10n.styleCriticalHint)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        permissionHint
                    }
                    HStack {
                        Spacer()
                        Button(L10n.sendTest) { model.notifier.sendTest(style: prefs.alertStyle) }
                    }
                }
                .disabled(!prefs.notificationsEnabled)
            }

            Section {
                LabeledContent(L10n.version, value: Self.version)
                Toggle(L10n.autoCheckUpdates, isOn: $updates.autoCheck)
                updateRow
                LabeledContent(L10n.developer) {
                    HStack(spacing: 8) {
                        Text(verbatim: L10n.developerName)
                        UkrainianFlag()
                            .help(L10n.madeInUkraine)
                            .accessibilityLabel(Text(verbatim: L10n.madeInUkraine))
                    }
                }
            } header: {
                Text(verbatim: L10n.about)
            } footer: {
                Text(verbatim: L10n.dataSourceValue)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .navigationTitle(L10n.settingsTitle)
        .id(prefs.language)
        .task { await syncPermission() }
        .onChange(of: prefs.notificationsEnabled) { Task { await syncPermission() } }
        .onChange(of: prefs.alertStyle) { Task { await syncPermission() } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.loginItem.refresh()
            Task { await model.notifier.refreshPermission() }
        }
    }

    @ViewBuilder
    private var permissionHint: some View {
        switch model.notifier.permission {
        case .denied:
            hint(L10n.notificationsDenied, color: Tokens.Power.off) { Notifier.openSystemNotificationSettings() }
        case .banners:
            hint(L10n.bannersHint, color: .secondary) { Notifier.openSystemNotificationSettings() }
        case .alerts, .notDetermined, .unknown:
            EmptyView()
        }
    }

    private func hint(_ text: String, color: Color, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: text)
                .font(.caption)
                .foregroundStyle(color)
                .fixedSize(horizontal: false, vertical: true)
            Button(L10n.openSystemSettings, action: action)
                .controlSize(.small)
        }
    }

    @ViewBuilder
    private var updateRow: some View {
        let updates = model.updates
        HStack {
            switch updates.state {
            case .available(let version, let url):
                Text(verbatim: L10n.updateAvailable(version)).foregroundStyle(Tokens.Colors.accent)
                Spacer()
                Button(L10n.download) { openURL(url) }.buttonStyle(.borderedProminent)
            default:
                Text(verbatim: statusText(updates.state)).foregroundStyle(.secondary)
                Spacer()
                Button(L10n.checkNow) { Task { await updates.check() } }
                    .disabled(updates.state == .checking)
            }
        }
    }

    private func statusText(_ state: UpdateChecker.State) -> String {
        switch state {
        case .checking: L10n.checking
        case .upToDate: L10n.upToDate
        case .failed: L10n.updateFailed
        case .idle, .available: ""
        }
    }

    /// Дозвіл потрібен лише для звичайних сповіщень; критичне вікно працює без нього.
    private func syncPermission() async {
        if prefs.notificationsEnabled, prefs.alertStyle == .standard {
            await model.notifier.requestPermissionIfNeeded()
        } else {
            await model.notifier.refreshPermission()
        }
    }

    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }
}
