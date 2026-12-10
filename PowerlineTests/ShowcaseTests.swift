import AppKit
import SwiftUI
import Testing
@testable import Powerline

/// Картинки для README: Київ, черга 2.1, реальний графік з фіду (знімок 10.12.2026), «зараз» 16:00.
/// `make snapshots` кладе їх у Snapshots/ (showcase.png, showcase-settings.png).
extension SerialTests {
@MainActor @Suite
struct ShowcaseTests {
    static let now = kyiv(16)

    func model(language: AppLanguage = .uk) throws -> AppModel {
        let schedule = try FeedDecoding.primary(Fixture.data("showcase-kyiv"))
        return AppModel.preview(schedule: schedule, group: "2.1", now: Self.now, language: language)
    }

    @Test func showcase() throws {
        L10n.language = .uk
        let model = try model()
        #expect(model.region.localizedTitle == "Київ")
        #expect(model.status.next?.start == kyiv(16, 30))
        // У Києві на завтра прогноз є лише для черг x.2 — для 2.1 день ще не опубліковано.
        #expect(model.hasData(on: kyiv(16)))
        #expect(!model.hasData(on: kyiv(12, day: 11)))
        try LocalizedTests().render(ShowcaseView(model: model, hover: kyiv(18)), name: "showcase", scheme: .dark,
                                    minHeight: 600)
    }

    @Test func settings() throws {
        let model = try model()
        try LocalizedTests().render(SettingsView(model: model), name: "showcase-settings", scheme: nil)
    }
}
}

/// Композиція для README: смуга меню-бару, поповер з підказкою на таймлайні й «критичне» сповіщення.
private struct ShowcaseView: View {
    let model: AppModel
    let hover: Date

    static let size = CGSize(width: 1360, height: 640)
    static let popoverX: CGFloat = 600

    var body: some View {
        ZStack(alignment: .topLeading) {
            GlowBackground(base: Color(hex: 0x0B0B0E), glows: [
                .init(color: Tokens.Power.on, center: UnitPoint(x: 0.15, y: 0.2), radius: 520, opacity: 0.22),
                .init(color: Tokens.Colors.accent, center: UnitPoint(x: 0.95, y: 0.95), radius: 520, opacity: 0.20),
                .init(color: Tokens.Power.possible, center: UnitPoint(x: 0.75, y: 0.05), radius: 380, opacity: 0.14),
            ])
            menuBar
            intro
                .frame(height: Self.size.height, alignment: .center)
                .offset(x: 80, y: 10)
            // Поповер — під іконкою в меню-барі, як у справжньому застосунку.
            PopoverView(model: model)
                .environment(\.timelineHoverPreview, hover)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(0.10), lineWidth: 1))
                .shadow(color: .black.opacity(0.55), radius: 40, y: 20)
                .offset(x: Self.popoverX, y: 40)
            // «Критичне» сповіщення — у правому верхньому куті під меню-баром, де його показує застосунок.
            CriticalAlertView(title: "Відключення через 30 хв", message: "Черга 2.1 · 16:30 – 22:00", state: .off) {}
                .shadow(color: .black.opacity(0.5), radius: 30, y: 14)
                .offset(x: Self.size.width - 340 - 24, y: 42)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .clipped()
        .environment(\.colorScheme, .dark)
    }

    private var menuBar: some View {
        ZStack(alignment: .leading) {
            Color.black.opacity(0.35)
            // Іконка Powerline (виділена, бо поповер відкритий) — над центром поповера.
            Image(nsImage: PowerIcon.menuBarImage(model.status.state))
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5).fill(.white.opacity(0.18)))
                .position(x: Self.popoverX + Tokens.Size.popoverWidth / 2, y: 15)
            HStack(spacing: 18) {
                Spacer()
                Image(systemName: "wifi").font(.system(size: 13, weight: .semibold))
                Image(systemName: "battery.75percent").font(.system(size: 15))
                Text(verbatim: "Чт 10 груд.  16:00").font(.system(size: 13, weight: .medium))
            }
            .padding(.horizontal, 18)
        }
        .foregroundStyle(.white.opacity(0.9))
        .frame(width: Self.size.width, height: 30)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.l) {
            Image(nsImage: NSImage(named: "AppIcon") ?? NSApp.applicationIconImage)
                .resizable()
                .frame(width: 112, height: 112)
                .padding(-10)
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                Text(verbatim: "Powerline")
                    .font(.system(size: 60, weight: .bold, design: .rounded))
                    .foregroundStyle(Tokens.Colors.textPrimary)
                Text(verbatim: "Чи є світло — одним поглядом\nу меню-барі вашого Mac")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(Tokens.Colors.textSecondary)
                    .fixedSize()
            }
            VStack(alignment: .leading, spacing: Tokens.Spacing.s) {
                feature("bolt.fill", Tokens.Power.on, "Статус вашої черги в реальному часі")
                feature("chart.bar.xaxis", Tokens.Power.possible, "Графік на сьогодні й завтра")
                feature("bell.badge.fill", Tokens.Power.off, "Попередження за 30 хв до відключення")
            }
            .padding(.top, Tokens.Spacing.xs)
        }
        .frame(width: 480, alignment: .leading)
    }

    private func feature(_ symbol: String, _ color: Color, _ text: String) -> some View {
        HStack(spacing: Tokens.Spacing.s) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 34, height: 34)
                .background(Circle().fill(color.opacity(0.16)))
            Text(verbatim: text)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Tokens.Colors.textPrimary)
        }
    }
}
