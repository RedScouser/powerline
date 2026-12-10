import SwiftUI

/// Поповер меню-бару: місто й черга, статус, наступне відключення, таймлайн на сьогодні й завтра.
struct PopoverView: View {
    @Bindable var model: AppModel
    @State private var noticeExpanded = false

    private var calendar: Calendar { .kyiv }

    var body: some View {
        let status = model.status
        VStack(alignment: .leading, spacing: Tokens.Spacing.m) {
            PopoverHeader(model: model)
            HeroCard(model: model, status: status)
            if model.group != nil, model.schedule != nil { timelines }
            warnings
            if let notice = model.schedule?.notice { noticeCard(notice) }
            Rectangle().fill(Tokens.Colors.divider).frame(height: 1)
            PopoverFooter(model: model, status: status)
        }
        .padding(Tokens.Spacing.m)
        .frame(width: Tokens.Size.popoverWidth)
        .background(GlowBackground(base: Tokens.Colors.bgBase.opacity(0.8), glows: glows(status.state)))
        .preferredColorScheme(.dark)
        .animation(Tokens.Motion.fade, value: status.state)
        .id(model.prefs.language)
    }

    private func glows(_ state: PowerState) -> [GlowBackground.Glow] {
        [
            .init(color: PowerIcon.color(state), center: UnitPoint(x: 0.9, y: 0), radius: 220, opacity: 0.22),
            .init(color: Tokens.Colors.accent, center: UnitPoint(x: 0, y: 1), radius: 200, opacity: 0.12),
        ]
    }

    // MARK: Таймлайни

    private var timelines: some View {
        let today = model.now
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let tomorrowOutages = model.outages.filter { calendar.isDate($0.start, inSameDayAs: tomorrow) }
        let isForecast = !tomorrowOutages.isEmpty && tomorrowOutages.allSatisfy(\.isForecast)
        return VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    CaptionText(text: L10n.today.uppercased())
                    Spacer()
                    CaptionText(text: L10n.nowAt(TimeText.time(today)), color: Tokens.Colors.textPrimary)
                }
                TimelineBar(pieces: PowerEngine.pieces(model.outages, day: today, calendar: calendar),
                            progress: PowerEngine.dayProgress(today, calendar: calendar),
                            hasData: model.hasData(on: today))
            }
            VStack(alignment: .leading, spacing: 6) {
                CaptionText(text: tomorrowCaption(tomorrow: tomorrow, isForecast: isForecast).uppercased())
                TimelineBar(pieces: PowerEngine.pieces(model.outages, day: tomorrow, calendar: calendar),
                            progress: nil, hasData: model.hasData(on: tomorrow))
            }
            TimelineLegend()
        }
    }

    private func tomorrowCaption(tomorrow: Date, isForecast: Bool) -> String {
        if !model.hasData(on: tomorrow) { return "\(L10n.tomorrow) · \(L10n.notPublished)" }
        return isForecast ? "\(L10n.tomorrow) · \(L10n.forecast)" : L10n.tomorrow
    }

    // MARK: Попередження

    @ViewBuilder
    private var warnings: some View {
        switch model.dataWarning {
        case .offline(let last):
            WarningRow(text: L10n.staleFetch(TimeText.time(last) + dayPrefix(last)), icon: "wifi.exclamationmark")
        case .operatorDown(let stamp):
            WarningRow(text: L10n.operatorDown(stamp), icon: "exclamationmark.icloud")
        case .fallback:
            WarningRow(text: L10n.fallbackSource, icon: "arrow.triangle.branch", color: Tokens.Colors.textSecondary)
        case nil:
            EmptyView()
        }
    }

    /// Для давніх даних додаємо дату: «08:12 (вт, 09.12)».
    private func dayPrefix(_ date: Date) -> String {
        TimeText.dayLabel(date, now: model.now).map { " (\($0))" } ?? ""
    }

    private func noticeCard(_ text: String) -> some View {
        Button {
            withAnimation(Tokens.Motion.spring) { noticeExpanded.toggle() }
        } label: {
            HStack(alignment: .top, spacing: Tokens.Spacing.xs) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Tokens.Power.possible)
                    .padding(.top, 1)
                Text(verbatim: text)
                    .font(Tokens.Fonts.small)
                    .foregroundStyle(Tokens.Colors.textSecondary)
                    .lineLimit(noticeExpanded ? nil : 3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(Tokens.Spacing.s)
            .background(GlassSurface())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct WarningRow: View {
    var text: String
    var icon: String
    var color: Color = Tokens.Power.possible

    var body: some View {
        Label {
            Text(verbatim: text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: icon)
        }
        .font(Tokens.Fonts.small)
        .foregroundStyle(color)
    }
}
