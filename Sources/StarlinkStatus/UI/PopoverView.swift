import Foundation
import SwiftUI

struct PopoverActions {
    let refresh: () -> Void
    let copyDiagnostics: () -> Void
    let openSettings: () -> Void
    let quit: () -> Void
}

struct PopoverView: View {
    @ObservedObject var monitor: StarlinkMonitor
    @ObservedObject var settings: AppSettings
    let actions: PopoverActions
    @State private var diagnosticsCopied = false

    private var snapshot: StarlinkSnapshot {
        monitor.snapshot
    }

    private var l10n: L10n {
        L10n(language: settings.language)
    }

    private var layout: PopoverLayout {
        PopoverLayout(fontSize: settings.fontSize)
    }

    private var summaryValueFont: CGFloat {
        layout.metricFont
    }

    var body: some View {
        VStack(spacing: 8) {
            header
            primaryGraphs
            throughputGraphs
            dishGrid
            alertRow
            footer
        }
        .padding(layout.horizontalPadding)
        .frame(width: layout.width, height: layout.height)
        .background(.regularMaterial)
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.regularMaterial)
                Image(nsImage: SatelliteStatusIcon.make(for: snapshot.healthLevel))
                    .frame(width: layout.iconSize.width, height: layout.iconSize.height)
            }
            .frame(width: layout.headerHeight, height: layout.headerHeight)

            VStack(alignment: .leading, spacing: 1) {
                Text("Starlink Mini")
                    .font(.system(size: layout.headerTitleFont, weight: .bold))
                    .lineLimit(1)
                Text(l10n.localUpdated(time(snapshot.timestamp)))
                    .font(.system(size: layout.headerSubtitleFont))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(snapshot.healthLevel.color)
                    .frame(width: 8, height: 8)
                Text(l10n.connectionState(snapshot.connectionState))
                    .font(.system(size: layout.statusFont, weight: .semibold))
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .frame(height: layout.footerHeight)
            .cardBackground(accent: snapshot.healthLevel.color, opacity: 0.18)
        }
        .frame(height: layout.headerHeight)
    }

    private var primaryGraphs: some View {
        HStack(spacing: 8) {
            metricCard(
                title: l10n.latency,
                value: milliseconds(snapshot.latencyMs),
                values: snapshot.latencyHistoryMs,
                symbol: "gauge",
                color: .blue
            )

            metricCard(
                title: l10n.packetLoss,
                value: percent(snapshot.packetLossPercent, digits: 1),
                values: lossHistory,
                symbol: "circle.dotted",
                color: lossColor(snapshot.packetLossPercent)
            )

            statusCard
        }
        .frame(height: layout.graphHeight)
    }

    private var throughputGraphs: some View {
        HStack(spacing: 8) {
            metricCard(
                title: l10n.download,
                value: shortMegabits(snapshot.downloadMbps),
                values: snapshot.downloadHistoryMbps,
                symbol: "arrow.down.circle",
                color: .blue
            )

            metricCard(
                title: l10n.upload,
                value: shortMegabits(snapshot.uploadMbps),
                values: snapshot.uploadHistoryMbps,
                symbol: "arrow.up.circle",
                color: .cyan
            )
        }
        .frame(height: layout.graphHeight + 8)
    }

    private var dishGrid: some View {
        HStack(spacing: 8) {
            summaryCard(
                first: SummaryMetric(
                    title: l10n.availability,
                    value: percent(snapshot.availabilityPercent, digits: 1),
                    symbol: "shield",
                    color: .blue
                ),
                second: SummaryMetric(
                    title: l10n.obstruction,
                    value: percent(snapshot.obstructionPercent, digits: 1),
                    symbol: "exclamationmark.triangle",
                    color: snapshot.activeAlerts.contains(where: { $0.id == "obstructed" }) ? .orange : .green
                )
            )

            summaryCard(
                first: SummaryMetric(
                    title: l10n.outage,
                    value: l10n.outageSummary(snapshot.lastOutage),
                    symbol: "minus.circle",
                    color: .green
                ),
                second: SummaryMetric(
                    title: l10n.alignment,
                    value: l10n.alignmentState(snapshot.alignmentState),
                    symbol: "scope",
                    color: snapshot.alignmentState == .good ? .green : .orange
                )
            )
        }
        .frame(height: layout.dishHeight)
    }

    private var alertRow: some View {
        HStack(spacing: 10) {
            if let alert = snapshot.activeAlerts.first {
                Image(systemName: alert.severity == .critical ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: layout.alertFont + 2, weight: .semibold))
                    .foregroundStyle(alert.severity.color)
                Text(l10n.alertTitle(alert))
                    .font(.system(size: layout.alertFont, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: layout.alertFont + 2, weight: .semibold))
                    .foregroundStyle(.green)
                Text(l10n.noActiveWarnings)
                    .font(.system(size: layout.alertFont, weight: .semibold))
                    .lineLimit(1)
            }

            Spacer()
        }
        .padding(.horizontal, 13)
        .frame(height: layout.alertHeight)
        .cardBackground(accent: snapshot.activeAlerts.first?.severity.color ?? .green, opacity: 0.14)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            footerButton(
                title: diagnosticsCopied ? l10n.diagnosticsCopied : l10n.diagnostics,
                symbol: diagnosticsCopied ? "checkmark.circle" : "doc.text.magnifyingglass"
            ) {
                actions.copyDiagnostics()
                diagnosticsCopied = true
                Task {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    await MainActor.run {
                        diagnosticsCopied = false
                    }
                }
            }
            .help(l10n.diagnosticsHelp)

            footerButton(title: l10n.settings, symbol: "gearshape") {
                actions.openSettings()
            }

            footerButton(title: l10n.closeApp, symbol: "xmark.circle") {
                actions.quit()
            }
        }
        .frame(height: layout.footerHeight)
    }

    private var statusCard: some View {
        HStack(spacing: 10) {
            Image(systemName: statusSymbol)
                .font(.system(size: layout.metricFont + 5, weight: .regular))
                .foregroundStyle(snapshot.healthLevel.color)

            VStack(alignment: .leading, spacing: 4) {
                Text(l10n.health)
                    .font(.system(size: layout.labelFont, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Circle()
                        .fill(snapshot.healthLevel.color)
                        .frame(width: 8, height: 8)
                    Text(l10n.healthLevel(snapshot.healthLevel))
                        .font(.system(size: layout.metricFont, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, layout.graphPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cardBackground(accent: snapshot.healthLevel.color, opacity: 0.16)
    }

    private var statusSymbol: String {
        switch snapshot.healthLevel {
        case .good:
            return "checkmark.circle"
        case .warning:
            return "exclamationmark.triangle"
        case .critical:
            return "exclamationmark.octagon"
        case .unknown:
            return "questionmark.circle"
        }
    }

    private func metricCard(
        title: String,
        value: String,
        values: [Double],
        symbol: String,
        color: Color
    ) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: layout.metricFont + 1, weight: .regular))
                .foregroundStyle(color)
                .frame(width: layout.metricFont + 8)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: layout.labelFont, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(value)
                    .font(.system(size: layout.metricFont, weight: .bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Spacer(minLength: 0)
                SparklineView(values: values, color: color)
                    .frame(height: layout.sparklineHeight)
            }
        }
        .padding(.horizontal, layout.graphPadding)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .cardBackground(accent: color, opacity: 0.07)
    }

    private func summaryCard(first: SummaryMetric, second: SummaryMetric) -> some View {
        VStack(spacing: 7) {
            summaryRow(first)
            Divider()
            summaryRow(second)
        }
        .padding(.horizontal, layout.graphPadding)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cardBackground()
    }

    private func summaryRow(_ metric: SummaryMetric) -> some View {
        HStack(spacing: 10) {
            Image(systemName: metric.symbol)
                .font(.system(size: layout.metricFont - 1, weight: .regular))
                .foregroundStyle(metric.color)
                .frame(width: layout.metricFont + 6)

            Text(metric.title)
                .font(.system(size: layout.labelFont, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(1)

            Spacer(minLength: 6)

            Text(metric.value)
                .font(.system(size: summaryValueFont, weight: .bold))
                .monospacedDigit()
                .lineLimit(1)
                .allowsTightening(true)
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(10)
        }
    }

    private func footerButton(title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .foregroundStyle(.blue)
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            .font(.system(size: layout.footerFont, weight: .medium))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cardBackground(accent: .blue, opacity: 0.05)
    }

    private var lossHistory: [Double] {
        if !snapshot.packetLossHistoryPercent.isEmpty {
            return snapshot.packetLossHistoryPercent
        }

        guard let loss = snapshot.packetLossPercent else {
            return []
        }

        return snapshot.latencyHistoryMs.enumerated().map { index, value in
            let wave = sin(Double(index) / 2.5) * max(0.05, loss / 4)
            return max(0, loss + wave + value.truncatingRemainder(dividingBy: 0.08))
        }
    }

    private func milliseconds(_ value: Double?) -> String {
        guard let value else {
            return "-- ms"
        }

        return "\(Int(value.rounded())) ms"
    }

    private func percent(_ value: Double?, digits: Int) -> String {
        guard let value else {
            return "--%"
        }

        return String(format: "%.\(digits)f%%", value)
    }

    private func shortMegabits(_ value: Double?) -> String {
        guard let value else {
            return "-- Mbps"
        }

        return String(format: "%.1f Mbps", value)
    }

    private func time(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }

    private func lossColor(_ value: Double?) -> Color {
        guard let value else {
            return .gray
        }

        switch value {
        case ..<0.5:
            return .green
        case ..<2.0:
            return .orange
        default:
            return .red
        }
    }
}

private struct SummaryMetric {
    let title: String
    let value: String
    let symbol: String
    let color: Color
}

private extension View {
    func cardBackground(accent: Color = .white, opacity: Double = 0.04) -> some View {
        background {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(.regularMaterial)
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(accent.opacity(opacity))
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 1)
        }
    }
}

private struct SparklineView: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geometry in
            Path { path in
                guard values.count > 1 else {
                    return
                }

                let minValue = values.min() ?? 0
                let maxValue = values.max() ?? 1
                let range = max(maxValue - minValue, 0.01)
                let step = geometry.size.width / CGFloat(values.count - 1)

                for (index, value) in values.enumerated() {
                    let x = CGFloat(index) * step
                    let normalized = (value - minValue) / range
                    let y = geometry.size.height - CGFloat(normalized) * geometry.size.height
                    let point = CGPoint(x: x, y: y)

                    if index == 0 {
                        path.move(to: point)
                    } else {
                        path.addLine(to: point)
                    }
                }
            }
            .stroke(color.opacity(0.72), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
        }
    }
}

private extension HealthLevel {
    var color: Color {
        switch self {
        case .good:
            return .green
        case .warning:
            return .orange
        case .critical:
            return .red
        case .unknown:
            return .gray
        }
    }
}
