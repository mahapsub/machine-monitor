import Darwin
import Foundation
import IOKit

public struct MachineLoadAverage: Equatable, Sendable {
    public let oneMinute: Double
    public let fiveMinutes: Double
    public let fifteenMinutes: Double

    public init(oneMinute: Double, fiveMinutes: Double, fifteenMinutes: Double) {
        self.oneMinute = oneMinute
        self.fiveMinutes = fiveMinutes
        self.fifteenMinutes = fifteenMinutes
    }
}

public struct MachineMetrics: Equatable, Sendable {
    public let hostName: String
    public let processorName: String
    public let operatingSystem: String
    public let architecture: String
    public let logicalCores: Int
    public let physicalCores: Int
    public let cpuUsage: Double
    public let cpuUserUsage: Double
    public let cpuSystemUsage: Double
    public let gpuUsage: Double?
    public let gpuName: String
    public let memoryUsedBytes: UInt64
    public let memoryTotalBytes: UInt64
    public let uptime: TimeInterval
    public let loadAverage: MachineLoadAverage
    public let updatedAt: Date

    public init(
        hostName: String,
        processorName: String,
        operatingSystem: String,
        architecture: String,
        logicalCores: Int,
        physicalCores: Int,
        cpuUsage: Double,
        cpuUserUsage: Double,
        cpuSystemUsage: Double,
        gpuUsage: Double? = nil,
        gpuName: String = "GPU",
        memoryUsedBytes: UInt64,
        memoryTotalBytes: UInt64,
        uptime: TimeInterval,
        loadAverage: MachineLoadAverage,
        updatedAt: Date = .now
    ) {
        self.hostName = hostName
        self.processorName = processorName
        self.operatingSystem = operatingSystem
        self.architecture = architecture
        self.logicalCores = logicalCores
        self.physicalCores = physicalCores
        self.cpuUsage = cpuUsage
        self.cpuUserUsage = cpuUserUsage
        self.cpuSystemUsage = cpuSystemUsage
        self.gpuUsage = gpuUsage
        self.gpuName = gpuName
        self.memoryUsedBytes = memoryUsedBytes
        self.memoryTotalBytes = memoryTotalBytes
        self.uptime = uptime
        self.loadAverage = loadAverage
        self.updatedAt = updatedAt
    }

    public var memoryUsage: Double {
        guard memoryTotalBytes > 0 else { return 0 }
        return min(max(Double(memoryUsedBytes) / Double(memoryTotalBytes), 0), 1)
    }
}

public final class MachineMetricsProvider: @unchecked Sendable {
    private var previousCPUTicks: [UInt64]?

    public init() {}

    public func snapshot(now: Date = .now) -> MachineMetrics {
        let processInfo = ProcessInfo.processInfo
        let cpu = cpuSnapshot()
        let gpu = gpuSnapshot()
        let totalMemory = UInt64(processInfo.physicalMemory)
        let memory = memorySnapshot(totalMemory: totalMemory)
        let loadAverage = loadAverageSnapshot()
        let version = processInfo.operatingSystemVersion

        return MachineMetrics(
            hostName: Host.current().localizedName ?? processInfo.hostName,
            processorName: sysctlString("machdep.cpu.brand_string")
                ?? sysctlString("hw.model")
                ?? "Mac",
            operatingSystem: "macOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)",
            architecture: sysctlString("hw.machine") ?? "unknown",
            logicalCores: sysctlInt("hw.logicalcpu") ?? processInfo.activeProcessorCount,
            physicalCores: sysctlInt("hw.physicalcpu") ?? processInfo.processorCount,
            cpuUsage: cpu.total,
            cpuUserUsage: cpu.user,
            cpuSystemUsage: cpu.system,
            gpuUsage: gpu.usage,
            gpuName: gpu.name ?? "GPU",
            memoryUsedBytes: memory.used,
            memoryTotalBytes: memory.total,
            uptime: processInfo.systemUptime,
            loadAverage: loadAverage,
            updatedAt: now
        )
    }

    private func cpuSnapshot() -> (total: Double, user: Double, system: Double) {
        var cpuInfo = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride
        )

        let result = withUnsafeMutablePointer(to: &cpuInfo) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }

        guard result == KERN_SUCCESS else {
            return (0, 0, 0)
        }

        let currentTicks = [
            UInt64(cpuInfo.cpu_ticks.0),
            UInt64(cpuInfo.cpu_ticks.1),
            UInt64(cpuInfo.cpu_ticks.2),
            UInt64(cpuInfo.cpu_ticks.3)
        ]

        guard let previousCPUTicks else {
            self.previousCPUTicks = currentTicks
            return (0, 0, 0)
        }

        self.previousCPUTicks = currentTicks

        let deltas = zip(currentTicks, previousCPUTicks).map { current, previous in
            current >= previous ? current - previous : 0
        }
        let totalTicks = deltas.reduce(0, +)

        guard totalTicks > 0 else {
            return (0, 0, 0)
        }

        let userTicks = deltas[0]
        let systemTicks = deltas[1]
        let idleTicks = deltas[2]
        let busyTicks = totalTicks > idleTicks ? totalTicks - idleTicks : 0

        return (
            Double(busyTicks) / Double(totalTicks),
            Double(userTicks) / Double(totalTicks),
            Double(systemTicks) / Double(totalTicks)
        )
    }

    private func memorySnapshot(totalMemory: UInt64) -> (used: UInt64, total: UInt64) {
        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )

        let result = withUnsafeMutablePointer(to: &vmStats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }

        guard result == KERN_SUCCESS else {
            return (0, totalMemory)
        }

        var pageSize: vm_size_t = 0
        guard host_page_size(mach_host_self(), &pageSize) == KERN_SUCCESS else {
            return (0, totalMemory)
        }
        let active = UInt64(vmStats.active_count)
        let wired = UInt64(vmStats.wire_count)
        let compressed = UInt64(vmStats.compressor_page_count)
        let used = (active + wired + compressed) * UInt64(pageSize)

        return (min(used, totalMemory), totalMemory)
    }

    private func gpuSnapshot() -> (usage: Double?, name: String?) {
        guard let matching = IOServiceMatching("IOAccelerator") else {
            return (nil, nil)
        }

        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return (nil, nil)
        }
        defer { IOObjectRelease(iterator) }

        var bestUsage: Double?
        var bestName: String?

        while true {
            let service = IOIteratorNext(iterator)
            guard service != 0 else {
                break
            }
            defer { IOObjectRelease(service) }

            var unmanagedProperties: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(
                service,
                &unmanagedProperties,
                kCFAllocatorDefault,
                0
            ) == KERN_SUCCESS,
            let properties = unmanagedProperties?.takeRetainedValue() as? [String: Any] else {
                continue
            }

            let performanceStatistics = properties["PerformanceStatistics"] as? [String: Any]
            let usage = numberValue(performanceStatistics?["Device Utilization %"])
                ?? numberValue(performanceStatistics?["Renderer Utilization %"])
                ?? numberValue(performanceStatistics?["Total Utilization %"])

            guard let usage else {
                continue
            }

            let normalizedUsage = min(max(usage / 100, 0), 1)
            if bestUsage == nil || normalizedUsage > bestUsage! {
                bestUsage = normalizedUsage
                bestName = stringValue(properties["model"])
                    ?? stringValue(properties["IOName"])
                    ?? stringValue(properties["IOClass"])
            }
        }

        return (bestUsage, bestName)
    }

    private func numberValue(_ value: Any?) -> Double? {
        if let number = value as? NSNumber {
            return number.doubleValue
        }
        if let number = value as? Double {
            return number
        }
        if let number = value as? Int {
            return Double(number)
        }
        return nil
    }

    private func stringValue(_ value: Any?) -> String? {
        guard let value = value as? String else {
            return nil
        }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func loadAverageSnapshot() -> MachineLoadAverage {
        var values = [Double](repeating: 0, count: 3)
        let count = values.withUnsafeMutableBufferPointer { buffer in
            getloadavg(buffer.baseAddress, Int32(buffer.count))
        }

        guard count == values.count else {
            return MachineLoadAverage(oneMinute: 0, fiveMinutes: 0, fifteenMinutes: 0)
        }

        return MachineLoadAverage(
            oneMinute: values[0],
            fiveMinutes: values[1],
            fifteenMinutes: values[2]
        )
    }

    private func sysctlInt(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size

        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else {
            return nil
        }

        return Int(value)
    }

    private func sysctlString(_ name: String) -> String? {
        var size = 0

        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else {
            return nil
        }

        var value = [CChar](repeating: 0, count: size)
        let result = value.withUnsafeMutableBytes { buffer in
            sysctlbyname(name, buffer.baseAddress, &size, nil, 0)
        }

        guard result == 0 else {
            return nil
        }

        let bytes = value.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
