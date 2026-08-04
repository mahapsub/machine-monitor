import AppKit
import Combine
import MenuBarManagerCore
import SwiftUI

@main
@MainActor
struct MachineMonitorApp {
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        application.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private let model = MachineMonitorModel()
    private var statusTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.imagePosition = .imageOnly
        statusItem.button?.action = #selector(togglePopover(_:))
        statusItem.button?.target = self

        popover.behavior = .transient
        popover.animates = true
        popover.contentSize = NSSize(width: 400, height: 620)
        popover.contentViewController = NSHostingController(
            rootView: MachineMonitorView(model: model) { [weak self] in
                self?.popover.performClose(nil)
            }
        )

        updateStatusItem()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateStatusItem()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        statusTimer = timer
    }

    @objc private func togglePopover(_ sender: Any?) {
        guard let button = statusItem.button else {
            return
        }

        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.becomeKey()
        }
    }

    private func updateStatusItem() {
        let cpuPercent = Int((model.metrics.cpuUsage * 100).rounded())
        let memoryPercent = Int((model.metrics.memoryUsage * 100).rounded())
        let memoryUsed = formatBytes(model.metrics.memoryUsedBytes)
        let memoryTotal = formatBytes(model.metrics.memoryTotalBytes)

        statusItem.button?.image = StatusBarMetricsIcon.image(
            cpuUsage: model.metrics.cpuUsage,
            memoryUsage: model.metrics.memoryUsage
        )
        statusItem.button?.title = ""
        statusItem.button?.toolTip = "Machine Monitor · CPU \(cpuPercent)% · Memory \(memoryUsed) of \(memoryTotal) (\(memoryPercent)%)"
    }
}

private enum StatusBarMetricsIcon {
    static func image(cpuUsage: Double, memoryUsage: Double) -> NSImage {
        let size = NSSize(width: 32, height: 20)
        let image = NSImage(size: size)

        image.lockFocus()
        drawPie(progress: cpuUsage, center: CGPoint(x: 9, y: 10), color: .systemBlue)
        drawPie(progress: memoryUsage, center: CGPoint(x: 23, y: 10), color: .systemPurple)
        image.unlockFocus()

        image.isTemplate = false
        image.accessibilityDescription = "CPU and memory usage"
        return image
    }

    private static func drawPie(progress: Double, center: CGPoint, color: NSColor) {
        let radius: CGFloat = 8
        let clampedProgress = min(max(progress, 0), 1)
        let bounds = NSRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        )

        NSColor.labelColor.withAlphaComponent(0.18).setFill()
        NSBezierPath(ovalIn: bounds).fill()

        guard clampedProgress > 0 else { return }

        let wedge = NSBezierPath()
        wedge.move(to: center)
        wedge.appendArc(
            withCenter: center,
            radius: radius,
            startAngle: 90,
            endAngle: 90 - (360 * CGFloat(clampedProgress)),
            clockwise: true
        )
        wedge.close()
        color.setFill()
        wedge.fill()
    }
}

@MainActor
final class MachineMonitorModel: ObservableObject {
    @Published private(set) var metrics: MachineMetrics
    @Published private(set) var cpuHistory: [Double]
    @Published private(set) var gpuHistory: [Double]
    @Published private(set) var memoryHistory: [Double]

    private let provider: MachineMetricsProvider
    private var refreshTimer: Timer?
    private let historyLimit = 36

    init(provider: MachineMetricsProvider = MachineMetricsProvider()) {
        self.provider = provider
        let initialMetrics = provider.snapshot()
        self.metrics = initialMetrics
        self.cpuHistory = [initialMetrics.cpuUsage]
        self.gpuHistory = [initialMetrics.gpuUsage ?? 0]
        self.memoryHistory = [initialMetrics.memoryUsage]

        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }

    func refresh() {
        metrics = provider.snapshot()
        cpuHistory.append(metrics.cpuUsage)
        gpuHistory.append(metrics.gpuUsage ?? gpuHistory.last ?? 0)
        memoryHistory.append(metrics.memoryUsage)

        if cpuHistory.count > historyLimit {
            cpuHistory.removeFirst(cpuHistory.count - historyLimit)
        }
        if gpuHistory.count > historyLimit {
            gpuHistory.removeFirst(gpuHistory.count - historyLimit)
        }
        if memoryHistory.count > historyLimit {
            memoryHistory.removeFirst(memoryHistory.count - historyLimit)
        }
    }
}

struct MachineMonitorView: View {
    @ObservedObject var model: MachineMonitorModel
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            ScrollView {
                VStack(spacing: 14) {
                    primaryMetrics
                    activityCard
                    systemCard
                }
                .padding(16)
            }

            Divider()
            footer
        }
        .frame(width: 400, height: 620)
        .background(.regularMaterial)
    }

    private var header: some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.accentColor.opacity(0.14))
                Image(systemName: "gauge.with.needle.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text("Machine Monitor")
                    .font(.system(.headline, design: .rounded).weight(.semibold))
                Text(model.metrics.hostName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 5) {
                Circle()
                    .fill(Color.green)
                    .frame(width: 6, height: 6)
                Text("LIVE")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Button(action: model.refresh) {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("Refresh now")

            Button(action: close) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("Close")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    private var primaryMetrics: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                MetricCard(
                    label: "CPU LOAD",
                    value: "\(Int((model.metrics.cpuUsage * 100).rounded()))%",
                    detail: "user \(percentage(model.metrics.cpuUserUsage)) · system \(percentage(model.metrics.cpuSystemUsage))",
                    tint: .blue,
                    progress: model.metrics.cpuUsage
                )

                MetricCard(
                    label: "MEMORY",
                    value: percentage(model.metrics.memoryUsage),
                    detail: "(formatBytes(model.metrics.memoryUsedBytes)) of (formatBytes(model.metrics.memoryTotalBytes))",
                    tint: .purple,
                    progress: model.metrics.memoryUsage
                )
            }
        }
    }

    private var activityCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            cardHeading("ACTIVITY", symbol: "waveform.path.ecg")

            VStack(spacing: 13) {
                ActivityRow(
                    title: "CPU usage",
                    value: percentage(model.metrics.cpuUsage),
                    values: model.cpuHistory,
                    tint: .blue,
                    isAvailable: true
                )

                ActivityRow(
                    title: "GPU usage",
                    value: model.metrics.gpuUsage.map { percentage($0) } ?? "N/A",
                    values: model.gpuHistory,
                    tint: .orange,
                    isAvailable: model.metrics.gpuUsage != nil
                )

                ActivityRow(
                    title: "Memory used",
                    value: percentage(model.metrics.memoryUsage),
                    values: model.memoryHistory,
                    tint: .purple,
                    isAvailable: true
                )
            }

            HStack(spacing: 8) {
                Text("LOAD AVG")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("1m \(model.metrics.loadAverage.oneMinute, format: .number.precision(.fractionLength(2)))")
                Text("5m \(model.metrics.loadAverage.fiveMinutes, format: .number.precision(.fractionLength(2)))")
                Text("15m \(model.metrics.loadAverage.fifteenMinutes, format: .number.precision(.fractionLength(2)))")
            }
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .foregroundStyle(.secondary)
        }
        .metricCardStyle()
    }

    private var systemCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            cardHeading("SYSTEM", symbol: "cpu")

            VStack(spacing: 0) {
                SystemRow(label: "PROCESSOR", value: model.metrics.processorName)
                Divider().opacity(0.55)
                SystemRow(label: "CORES", value: "\(model.metrics.physicalCores) physical · \(model.metrics.logicalCores) logical")
                Divider().opacity(0.55)
                SystemRow(label: "ARCHITECTURE", value: model.metrics.architecture)
                Divider().opacity(0.55)
                SystemRow(label: "UPTIME", value: formatUptime(model.metrics.uptime))
                Divider().opacity(0.55)
                SystemRow(label: "OPERATING SYSTEM", value: model.metrics.operatingSystem)
            }
        }
        .metricCardStyle()
    }

    private var footer: some View {
        HStack(spacing: 7) {
            Image(systemName: "clock")
                .foregroundStyle(.secondary)
            Text("Updated \(model.metrics.updatedAt, format: .dateTime.hour().minute().second())")
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }

    private func cardHeading(_ title: String, symbol: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
            Spacer()
        }
    }
}

private struct MetricCard: View {
    let label: String
    let value: String
    let detail: String
    let tint: Color
    let progress: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(label)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                Spacer()
                Circle()
                    .fill(tint)
                    .frame(width: 7, height: 7)
            }

            HStack(alignment: .center, spacing: 11) {
                RingGauge(progress: progress, tint: tint)
                VStack(alignment: .leading, spacing: 4) {
                    Text(value)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)
                    Text(detail)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
        .metricCardStyle()
    }
}

private struct RingGauge: View {
    let progress: Double
    let tint: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.14), lineWidth: 7)
            Circle()
                .trim(from: 0, to: min(max(progress, 0.015), 1))
                .stroke(tint, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 58, height: 58)
        .animation(.easeOut(duration: 0.25), value: progress)
    }
}

private struct ActivityRow: View {
    let title: String
    let value: String
    let values: [Double]
    let tint: Color
    let isAvailable: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                Spacer()
                Text(value)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(tint)
            }

            if isAvailable {
                Sparkline(values: values, tint: tint)
                    .frame(height: 32)
            } else {
                Text("No GPU utilization data from the current graphics driver")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 32)
            }
        }
    }
}

private struct Sparkline: View {
    let values: [Double]
    let tint: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.035))

            SparklineShape(values: values)
                .stroke(tint, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                .padding(.horizontal, 5)
                .padding(.vertical, 6)
        }
    }
}

private struct SparklineShape: Shape {
    let values: [Double]

    func path(in rect: CGRect) -> Path {
        guard !values.isEmpty else { return Path() }

        let count = max(values.count - 1, 1)
        var path = Path()

        for (index, value) in values.enumerated() {
            let x = rect.minX + (rect.width * CGFloat(index) / CGFloat(count))
            let normalized = min(max(value, 0), 1)
            let y = rect.maxY - (rect.height * CGFloat(normalized))

            if index == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }

        return path
    }
}

private struct SystemRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(width: 108, alignment: .leading)
            Spacer(minLength: 4)
            Text(value)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
        }
        .padding(.vertical, 8)
    }
}

private extension View {
    func metricCardStyle() -> some View {
        self
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(Color.primary.opacity(0.07), lineWidth: 1)
            }
    }
}

private func percentage(_ value: Double) -> String {
    "\(Int((value * 100).rounded()))%"
}

private func formatBytes(_ bytes: UInt64) -> String {
    let formatter = ByteCountFormatter()
    formatter.allowedUnits = [.useGB, .useMB]
    formatter.countStyle = .binary
    formatter.includesUnit = true
    formatter.allowsNonnumericFormatting = false
    return formatter.string(fromByteCount: Int64(bytes))
}

private func formatUptime(_ uptime: TimeInterval) -> String {
    let totalMinutes = max(0, Int(uptime / 60))
    let days = totalMinutes / (24 * 60)
    let hours = (totalMinutes / 60) % 24
    let minutes = totalMinutes % 60

    if days > 0 {
        return "\(days)d \(hours)h \(minutes)m"
    }
    if hours > 0 {
        return "\(hours)h \(minutes)m"
    }
    return "\(minutes)m"
}
