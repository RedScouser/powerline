import SwiftUI

/// Шапка: місто (меню регіонів) ліворуч, черга (меню черг) праворуч.
struct PopoverHeader: View {
    @Bindable var model: AppModel

    var body: some View {
        HStack(alignment: .center) {
            regionMenu
            Spacer(minLength: Tokens.Spacing.s)
            groupMenu
        }
    }

    private var regionMenu: some View {
        Menu {
            ForEach(model.regions) { region in
                Toggle(isOn: Binding(get: { model.regionID == region.id },
                                     set: { if $0 { model.regionID = region.id } })) {
                    Text(verbatim: "\(region.localizedTitle) — \(region.localizedOperator)")
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: model.region.localizedTitle)
                    .font(Tokens.Fonts.title)
                    .foregroundStyle(Tokens.Colors.textPrimary)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Tokens.Colors.textTertiary)
            }
            .frame(height: 26)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(model.region.localizedOperator)
    }

    private var groupMenu: some View {
        Menu {
            Picker(selection: $model.group) {
                ForEach(model.groups, id: \.self) { group in
                    Text(verbatim: L10n.groupName(group)).tag(String?.some(group))
                }
            } label: { EmptyView() }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: model.group.map(L10n.groupName) ?? L10n.chooseGroup)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
            }
            .font(Tokens.Fonts.small.weight(.medium))
            .foregroundStyle(model.group == nil ? Tokens.Power.possible : Tokens.Colors.textPrimary)
            .padding(.horizontal, Tokens.Spacing.s)
            .frame(height: 28)
            .background(GlassSurface(shape: .capsule))
            .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

/// Центральна картка: наступне відключення / коли увімкнуть / підказка обрати чергу.
struct HeroCard: View {
    let model: AppModel
    let status: PowerStatus

    var body: some View {
        VStack(spacing: Tokens.Spacing.xxs) {
            content
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Tokens.Spacing.m)
        .padding(.horizontal, Tokens.Spacing.s)
        .background(GlassSurface())
    }

    @ViewBuilder
    private var content: some View {
        let now = model.now
        if model.group == nil {
            message(L10n.chooseGroup, L10n.chooseGroupHint)
        } else if model.schedule == nil {
            if model.isRefreshing || model.lastError == nil {
                ProgressView().controlSize(.small).padding(.bottom, Tokens.Spacing.xxs)
                message(nil, L10n.loading)
            } else {
                message(L10n.loadFailed, model.lastError)
            }
        } else if let current = status.current {
            let isOff = status.state == .off
            caption(isOff ? L10n.outageNow : L10n.possibleNow, day: nil,
                    color: isOff ? Tokens.Power.off : Tokens.Power.possible)
            big(TimeText.interval(current.start, current.end))
            subtitle(isOff ? L10n.comesBackIn(TimeText.duration(current.end.timeIntervalSince(now)))
                           : L10n.endsIn(TimeText.duration(current.end.timeIntervalSince(now))))
        } else if let next = status.next {
            caption(next.kind == .off ? L10n.nextOutage : L10n.nextPossible,
                    day: TimeText.dayLabel(next.start, now: now),
                    color: next.kind == .off ? Tokens.Colors.textSecondary : Tokens.Power.possible)
            big(TimeText.interval(next.start, next.end))
            subtitle(L10n.startsIn(TimeText.duration(next.start.timeIntervalSince(now))))
        } else if !model.hasData(on: now) {
            message(L10n.noSchedule, L10n.noScheduleHint)
        } else {
            message(L10n.noOutages, L10n.noOutagesHint)
        }
    }

    private func caption(_ text: String, day: String?, color: Color) -> some View {
        CaptionText(text: [text, day].compactMap { $0 }.joined(separator: " · ").uppercased(), color: color)
    }

    private func big(_ text: String) -> some View {
        Text(verbatim: text)
            .font(Tokens.Fonts.display)
            .foregroundStyle(Tokens.Colors.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .contentTransition(.numericText())
    }

    private func subtitle(_ text: String) -> some View {
        Text(verbatim: text)
            .font(Tokens.Fonts.body)
            .foregroundStyle(Tokens.Colors.textSecondary)
    }

    @ViewBuilder
    private func message(_ title: String?, _ detail: String?) -> some View {
        if let title {
            Text(verbatim: title)
                .font(Tokens.Fonts.bodyStrong)
                .foregroundStyle(Tokens.Colors.textPrimary)
        }
        if let detail {
            Text(verbatim: detail)
                .font(Tokens.Fonts.small)
                .foregroundStyle(Tokens.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Низ поповера: поточний стан ліворуч; час оновлення, меню й «Оновити» праворуч.
struct PopoverFooter: View {
    @Bindable var model: AppModel
    let status: PowerStatus
    @Environment(\.openURL) private var openURL
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack(spacing: Tokens.Spacing.xs) {
            statusLabel
            Spacer(minLength: Tokens.Spacing.xxs)
            refreshStamp
            RefreshButton(isRefreshing: model.isRefreshing) {
                Task { await model.refresh() }
            }
            settingsMenu
        }
    }

    private var statusLabel: some View {
        HStack(spacing: 6) {
            Image(systemName: PowerIcon.symbol(status.state))
            Text(verbatim: status.state == .possible ? L10n.powerPossibleShort : PowerIcon.title(status.state))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .font(Tokens.Fonts.small.weight(.semibold))
        .foregroundStyle(PowerIcon.color(status.state))
        .accessibilityElement(children: .combine)
    }

    /// «Оновлено о 15:06»; бурштиновим, якщо останнє оновлення не вдалося.
    @ViewBuilder
    private var refreshStamp: some View {
        if let lastSuccess = model.lastSuccess {
            Text(verbatim: L10n.updatedAt(TimeText.time(lastSuccess)))
                .font(Tokens.Fonts.caption)
                .monospacedDigit()
                .foregroundStyle(model.lastError == nil ? Tokens.Colors.textSecondary : Tokens.Power.possible)
                .lineLimit(1)
                .fixedSize()
        }
    }

    private var settingsMenu: some View {
        Menu {
            Button(L10n.settingsMenu) { SettingsWindow.open(openWindow) }
                .keyboardShortcut(",")
            Button(L10n.findGroup) { openURL(model.siteURL) }
            Divider()
            Button(L10n.quit) { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Tokens.Colors.textPrimary)
                .frame(width: Tokens.Size.buttonHeight, height: Tokens.Size.buttonHeight)
                .background(GlassSurface(shape: .capsule))
                .contentShape(Capsule())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(L10n.more)
        .accessibilityLabel(Text(verbatim: L10n.more))
    }
}

/// Кругла кнопка оновлення (стрілки по колу); під час оновлення стрілки обертаються.
private struct RefreshButton: View {
    var isRefreshing: Bool
    var action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 14, weight: .semibold))
                .symbolEffect(.rotate, isActive: isRefreshing)
                .foregroundStyle(Tokens.Colors.textPrimary)
                .frame(width: Tokens.Size.buttonHeight, height: Tokens.Size.buttonHeight)
                .background(GlassSurface(isHovered: isHovered, shape: .capsule))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(Tokens.Motion.quick, value: isHovered)
        .keyboardShortcut("r")
        .disabled(isRefreshing)
        .help(L10n.refresh)
        .accessibilityLabel(Text(verbatim: L10n.refresh))
    }
}
