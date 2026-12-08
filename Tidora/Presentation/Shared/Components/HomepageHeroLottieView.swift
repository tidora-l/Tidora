import Lottie
import SwiftUI

struct HomepageHeroLottieView: View {
    var weather: HomepageWeatherSummary?
    var isLoadingWeather: Bool = false
    var fishingTip: String?
    var isLoadingTip: Bool = false
    var onDismissTip: (() -> Void)?
    var onOpenChat: (() -> Void)?

    private let animationName = "HomepageIllustration"
    private let primaryText = Color.white
    private let secondaryText = Color.white.opacity(0.78)
    private let textShadow = Color.black.opacity(0.45)

    var body: some View {
        ZStack(alignment: .topLeading) {
            Group {
                if let animation = LottieAnimation.named(animationName) {
                    LottieView(animation: animation)
                        .playing(loopMode: .loop)
                        .animationSpeed(1.0)
                } else {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(WorkbenchTheme.mint.opacity(0.12))
                        .overlay {
                            WorkbenchIcon(icon: .fishingPole, size: 36, color: WorkbenchTheme.deepSea)
                        }
                }
            }

            weatherOverlay
                .padding(14)
        }
        .aspectRatio(1242.0 / 720.0, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityText)
    }

    private var weatherOverlay: some View {
        VStack(alignment: .leading, spacing: 10) {
            if isLoadingWeather && weather == nil {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(primaryText)
                    Text("Loading today’s weather…")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(primaryText)
                        .boardTextShadow(textShadow)
                }
            } else if let weather {
                weatherHeader(weather)
                weatherMetrics(weather)
            }

            Spacer(minLength: 0)

            if fishingTip != nil || isLoadingTip {
                tipRow
            } else {
                aiEntryButton
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var aiEntryButton: some View {
        Button {
            onOpenChat?()
        } label: {
            HStack(alignment: .center, spacing: 10) {
                WorkbenchIcon(icon: .aiRobot, size: 22, color: WorkbenchTheme.mint)
                    .boardTextShadow(textShadow)
                    .frame(width: 28, height: 28)

                Text("Anything I can help with? Ask me a question.")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(primaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .boardTextShadow(textShadow)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open Tidora AI chat")
    }

    private func weatherHeader(_ weather: HomepageWeatherSummary) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("TODAY’S CONDITIONS")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(secondaryText)
                .boardTextShadow(textShadow)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(alignment: .center, spacing: 10) {
                WorkbenchIcon(
                    icon: WeatherConditionVisual.icon(for: weather.condition),
                    size: 28,
                    color: primaryText
                )
                .boardTextShadow(textShadow)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(weather.temperatureText)
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(primaryText)
                        Text(weather.condition)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(primaryText)
                            .lineLimit(1)
                    }
                    .boardTextShadow(textShadow)

                    if let location = weather.locationLabel, !location.isEmpty {
                        Text(location)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(secondaryText)
                            .lineLimit(1)
                            .boardTextShadow(textShadow)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func weatherMetrics(_ weather: HomepageWeatherSummary) -> some View {
        HStack(spacing: 16) {
            metricLabel(
                icon: .weatherWind,
                title: "Wind",
                value: weather.windText ?? "--"
            )
            metricLabel(
                icon: .weatherHumidity,
                title: "Humidity",
                value: weather.humidityText ?? "--"
            )
            Spacer(minLength: 0)
        }
    }

    private func metricLabel(icon: WorkbenchAssetIcon, title: String, value: String) -> some View {
        HStack(spacing: 6) {
            WorkbenchIcon(icon: icon, size: 13, color: primaryText)
            Text("\(title) \(value)")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(primaryText)
                .lineLimit(1)
        }
        .boardTextShadow(textShadow)
    }

    private var tipRow: some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                onOpenChat?()
            } label: {
                WorkbenchIcon(icon: .aiRobot, size: 22, color: WorkbenchTheme.mint)
                    .boardTextShadow(textShadow)
                    .frame(width: 28, height: 28, alignment: .top)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open Tidora AI chat")

            Button {
                onOpenChat?()
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text("TIDORA AI TIP")
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.7)
                        .foregroundStyle(secondaryText)
                        .boardTextShadow(textShadow)

                    tipBody
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            tipDismissControl
        }
    }

    private var tipBody: some View {
        ZStack(alignment: .topLeading) {
            Text(tipBodyHeightReserve)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .hidden()
                .accessibilityHidden(true)

            if let fishingTip, !(isLoadingTip && fishingTip.isEmpty) {
                TypewriterText(
                    fullText: fishingTip,
                    font: .system(size: 13, weight: .semibold),
                    color: primaryText,
                    lineLimit: 2
                )
                .boardTextShadow(textShadow)
            } else {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(primaryText)
                    Text("Writing a short tip for today…")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(primaryText)
                        .lineLimit(2)
                }
                .boardTextShadow(textShadow)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var tipBodyHeightReserve: String {
        "Placeholder tip line one for layout.\nPlaceholder tip line two for layout."
    }

    @ViewBuilder
    private var tipDismissControl: some View {
        let canDismiss = fishingTip != nil && onDismissTip != nil
        Button {
            onDismissTip?()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(primaryText.opacity(canDismiss ? 0.85 : 0))
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
                .boardTextShadow(textShadow)
        }
        .buttonStyle(.plain)
        .disabled(!canDismiss)
        .accessibilityHidden(!canDismiss)
        .accessibilityLabel("Dismiss tip")
    }

    private var accessibilityText: String {
        var parts = ["Homepage weather board"]
        if let weather {
            parts.append(contentsOf: [weather.condition, weather.temperatureText])
            if let wind = weather.windText { parts.append(wind) }
            if let humidity = weather.humidityText { parts.append(humidity) }
            if let location = weather.locationLabel { parts.append(location) }
        }
        if let fishingTip {
            parts.append(fishingTip)
        }
        return parts.joined(separator: ", ")
    }
}

private struct TypewriterText: View {
    let fullText: String
    let font: Font
    let color: Color
    var lineLimit: Int = 2
    var characterInterval: Duration = .milliseconds(18)

    @State private var visibleCount = 0
    @State private var animationToken = UUID()

    var body: some View {
        Text(displayedText)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(lineLimit)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(fullText)
            .onAppear {
                restartTyping()
            }
            .onChange(of: fullText) { _, _ in
                restartTyping()
            }
    }

    private var displayedText: String {
        guard !fullText.isEmpty else { return "" }
        let end = min(visibleCount, fullText.count)
        return String(fullText.prefix(end))
    }

    private func restartTyping() {
        let token = UUID()
        animationToken = token
        visibleCount = 0
        guard !fullText.isEmpty else { return }

        Task { @MainActor in
            for index in 1...fullText.count {
                try? await Task.sleep(for: characterInterval)
                guard animationToken == token else { return }
                visibleCount = index
            }
        }
    }
}

private extension View {
    func boardTextShadow(_ color: Color) -> some View {
        shadow(color: color, radius: 2, y: 1)
    }
}
