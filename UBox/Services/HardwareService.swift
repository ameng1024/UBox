//
//  HardwareService.swift
//  UBox
//
//  硬件数据采集：sysctl + IOKit + system_profiler -json，对应 Windows 版的 WMI 采集层。
//

import Foundation
import Darwin
import IOKit

// MARK: - 数据模型

struct DisplaySpec: Identifiable, Hashable {
    let id = UUID()
    var name: String
    var resolution: String
    var pixels: String
    var isMain: Bool
    var isBuiltIn: Bool
}

struct VolumeSpec: Identifiable, Hashable {
    let id = UUID()
    var name: String
    var mountPoint: String
    var fileSystem: String
    var total: UInt64
    var free: UInt64
    var smart: String
    var device: String
    var medium: String
    var isInternal: Bool

    var used: UInt64 { total > free ? total - free : 0 }
    var usage: Double { total > 0 ? Double(used) / Double(total) : 0 }
}

struct NetInterface: Identifiable, Hashable {
    let id = UUID()
    var name: String
    var type: String
    var addresses: [String]
    var hardware: String
}

struct HardwareSnapshot {
    var machineName = ""
    var modelIdentifier = ""
    var modelNumber = ""
    var chip = ""
    var serialNumber = ""
    var hardwareUUID = ""
    var memoryBytes: UInt64 = 0
    var memoryType = ""
    var memoryVendor = ""
    var totalCores = 0
    var performanceCores = 0
    var efficiencyCores = 0
    var l2Cache: UInt64 = 0
    var cacheLine = 0
    var pageSize = 0
    var gpuName = ""
    var metalSupport = ""
    var osVersion = ""
    var osBuild = ""
    var kernelVersion = ""
    var uptime: TimeInterval = 0
    var bootVolume = ""
    var displays: [DisplaySpec] = []
    var volumes: [VolumeSpec] = []
    var interfaces: [NetInterface] = []
    var collectedAt = Date()

    var cpuCoreSummary: String {
        guard totalCores > 0 else { return "—" }
        if performanceCores > 0 && efficiencyCores > 0 {
            return "\(totalCores) 核（\(performanceCores) 性能 + \(efficiencyCores) 能效）"
        }
        return "\(totalCores) 核"
    }
}

// MARK: - 采集器

enum HardwareCollector {

    static func collect() async -> HardwareSnapshot {
        var snapshot = HardwareSnapshot()
        snapshot.collectedAt = Date()

        // 1. 快速 sysctl 项（毫秒级）
        snapshot.modelIdentifier = sysctlString("hw.model") ?? ""
        snapshot.memoryBytes = sysctlUInt64("hw.memsize") ?? 0
        snapshot.totalCores = Int(sysctlUInt64("hw.physicalcpu") ?? 0)
        snapshot.pageSize = Int(sysctlUInt64("hw.pagesize") ?? 0)
        snapshot.l2Cache = sysctlUInt64("hw.l2cachesize") ?? 0
        snapshot.cacheLine = Int(sysctlUInt64("hw.cachelinesize") ?? 0)
        snapshot.performanceCores = Int(sysctlUInt64("hw.perflevel0.physicalcpu") ?? 0)
        snapshot.efficiencyCores = Int(sysctlUInt64("hw.perflevel1.physicalcpu") ?? 0)
        snapshot.uptime = ProcessInfo.processInfo.systemUptime
        snapshot.serialNumber = ioPlatformString("IOPlatformSerialNumber") ?? ""
        snapshot.hardwareUUID = ioPlatformString("IOPlatformUUID") ?? ""

        // 2. 慢速的 system_profiler + 版本信息，并行执行
        async let profilerJSON = Shell.run(
            "system_profiler -json SPHardwareDataType SPMemoryDataType SPDisplaysDataType SPStorageDataType SPNetworkDataType 2>/dev/null",
            timeout: 40)
        async let swVers = Shell.run("sw_vers", timeout: 6)
        async let uname = Shell.run("uname -r", timeout: 6)

        let jsonText = await profilerJSON
        let versText = await swVers
        let kernelText = await uname

        snapshot.osVersion = firstMatch("ProductVersion:\\s*([0-9.]+)", in: versText) ?? ""
        snapshot.osBuild = firstMatch("BuildVersion:\\s*([0-9A-Za-z.]+)", in: versText) ?? ""
        snapshot.kernelVersion = kernelText.trimmingCharacters(in: .whitespacesAndNewlines)

        if let data = jsonText.data(using: .utf8),
           let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            applyProfiler(root, to: &snapshot)
        }

        if let fs = try? FileManager.default.attributesOfFileSystem(forPath: "/"),
           let free = fs[.systemFreeSize] as? NSNumber {
            snapshot.bootVolume = "可用 \(Fmt.bytes(free.doubleValue))"
        }

        return snapshot
    }

    // MARK: 解析 system_profiler

    private static func applyProfiler(_ root: [String: Any], to snapshot: inout HardwareSnapshot) {
        if let hardware = (root["SPHardwareDataType"] as? [[String: Any]])?.first {
            snapshot.machineName = hardware["machine_name"] as? String ?? ""
            snapshot.modelIdentifier = hardware["machine_model"] as? String ?? snapshot.modelIdentifier
            snapshot.modelNumber = hardware["model_number"] as? String ?? ""
            snapshot.chip = hardware["chip_type"] as? String ?? ""
            snapshot.serialNumber = hardware["serial_number"] as? String ?? snapshot.serialNumber
            snapshot.hardwareUUID = hardware["platform_UUID"] as? String ?? snapshot.hardwareUUID

            if snapshot.totalCores == 0, let proc = hardware["number_processors"] as? String {
                // 形如 "proc 10:0:4:6"
                let parts = proc.replacingOccurrences(of: "proc ", with: "").split(separator: ":")
                if parts.count >= 4 {
                    snapshot.totalCores = Int(parts[1]) ?? 0
                    snapshot.performanceCores = Int(parts[2]) ?? 0
                    snapshot.efficiencyCores = Int(parts[3]) ?? 0
                }
            }
        }

        if let memory = (root["SPMemoryDataType"] as? [[String: Any]])?.first {
            snapshot.memoryType = memory["dimm_type"] as? String ?? ""
            snapshot.memoryVendor = memory["dimm_manufacturer"] as? String ?? ""
            if snapshot.memoryBytes == 0, let size = memory["SPMemoryDataType"] as? String,
               let gb = firstMatch("([0-9.]+)\\s*GB", in: size), let value = Double(gb) {
                snapshot.memoryBytes = UInt64(value * 1_000_000_000)
            }
        }

        if let gpu = (root["SPDisplaysDataType"] as? [[String: Any]])?.first {
            snapshot.gpuName = gpu["_name"] as? String ?? ""
            if let metal = gpu["spdisplays_mtlgpufamilysupport"] as? String {
                snapshot.metalSupport = metal
                    .replacingOccurrences(of: "spdisplays_", with: "")
                    .replacingOccurrences(of: "metal", with: "Metal ")
            }
            if let displays = gpu["spdisplays_ndrvs"] as? [[String: Any]] {
                snapshot.displays = displays.map { item in
                    DisplaySpec(
                        name: item["_name"] as? String ?? "显示器",
                        resolution: item["_spdisplays_resolution"] as? String ?? "",
                        pixels: item["_spdisplays_pixels"] as? String ?? "",
                        isMain: (item["spdisplays_main"] as? String) == "spdisplays_yes",
                        isBuiltIn: (item["spdisplays_connection_type"] as? String) == "spdisplays_internal"
                    )
                }
            }
        }

        if let storage = root["SPStorageDataType"] as? [[String: Any]] {
            snapshot.volumes = storage.compactMap { item in
                let drive = item["physical_drive"] as? [String: Any] ?? [:]
                guard let total = item["size_in_bytes"] as? UInt64 else { return nil }
                return VolumeSpec(
                    name: item["_name"] as? String ?? "未命名卷",
                    mountPoint: item["mount_point"] as? String ?? "",
                    fileSystem: item["file_system"] as? String ?? "",
                    total: total,
                    free: item["free_space_in_bytes"] as? UInt64 ?? 0,
                    smart: drive["smart_status"] as? String ?? "",
                    device: drive["device_name"] as? String ?? "",
                    medium: drive["medium_type"] as? String ?? "",
                    isInternal: (drive["is_internal_disk"] as? String) == "yes"
                )
            }
        }

        if let network = root["SPNetworkDataType"] as? [[String: Any]] {
            snapshot.interfaces = network.compactMap { item in
                guard let name = item["interface"] as? String else { return nil }
                var addresses: [String] = []
                if let ipv4 = item["IPv4"] as? [String: Any] {
                    if let list = ipv4["Addresses"] as? [String] {
                        addresses.append(contentsOf: list)
                    }
                    if let addr = ipv4["Address"] as? String {
                        addresses.append(addr)
                    }
                }
                return NetInterface(
                    name: name,
                    type: item["type"] as? String ?? item["hardware"] as? String ?? "",
                    addresses: addresses,
                    hardware: (item["Ethernet"] as? [String: Any])?["MAC Address"] as? String ?? ""
                )
            }.filter { !$0.addresses.isEmpty || $0.type.lowercased().contains("wi-fi") || $0.type.lowercased().contains("ethernet") }
        }
    }

    // MARK: sysctl / IOKit 工具

    static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
    }

    static func sysctlUInt64(_ name: String) -> UInt64? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var value: UInt64 = 0
        var localSize = MemoryLayout<UInt64>.size
        let result = withUnsafeMutablePointer(to: &value) { pointer in
            sysctlbyname(name, pointer, &localSize, nil, 0)
        }
        if result == 0, localSize == MemoryLayout<UInt64>.size { return value }

        // 某些键是 32 位整数
        var int32Value: Int32 = 0
        localSize = MemoryLayout<Int32>.size
        let result32 = withUnsafeMutablePointer(to: &int32Value) { pointer in
            sysctlbyname(name, pointer, &localSize, nil, 0)
        }
        return result32 == 0 ? UInt64(int32Value) : nil
    }

    private static func ioPlatformString(_ key: String) -> String? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard let value = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() else { return nil }
        return value as? String
    }
}

// MARK: - 实时监控

struct CPULoadSample {
    var user: Double = 0
    var system: Double = 0
    var idle: Double = 0
    var usage: Double { min(max(user + system, 0), 1) }
}

struct MemorySample {
    var total: UInt64 = 0
    var used: UInt64 = 0
    var wired: UInt64 = 0
    var compressed: UInt64 = 0
    var swapUsed: UInt64 = 0

    var usage: Double { total > 0 ? Double(used) / Double(total) : 0 }
}

/// 进程级实时采样（CPU 使用率需要前后两次采样求差）。
final class SystemMonitor {
    static let shared = SystemMonitor()

    private var previousTicks: (user: UInt32, system: UInt32, idle: UInt32, nice: UInt32)?

    func cpuSample() -> CPULoadSample {
        guard let ticks = hostCPULoad() else { return CPULoadSample() }
        let current = (user: ticks.cpu_ticks.0, system: ticks.cpu_ticks.1,
                       idle: ticks.cpu_ticks.2, nice: ticks.cpu_ticks.3)

        defer { previousTicks = current }
        guard let previous = previousTicks else { return CPULoadSample() }

        let user = Double(current.user - previous.user)
        let system = Double(current.system - previous.system)
        let idle = Double(current.idle - previous.idle)
        let nice = Double(current.nice - previous.nice)
        let total = user + system + idle + nice
        guard total > 0 else { return CPULoadSample() }

        return CPULoadSample(user: (user + nice) / total, system: system / total, idle: idle / total)
    }

    func memorySample() -> MemorySample {
        let pageSize = UInt64(HardwareCollector.sysctlUInt64("hw.pagesize") ?? 16384)
        let total = HardwareCollector.sysctlUInt64("hw.memsize") ?? 0
        var sample = MemorySample(total: total)

        var stats = vm_statistics64_data_t()
        let slotCount = MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        var count = integer_t(slotCount)
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: slotCount) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        if result == KERN_SUCCESS {
            let active = UInt64(stats.active_count) * pageSize
            let inactive = UInt64(stats.inactive_count) * pageSize
            let wired = UInt64(stats.wire_count) * pageSize
            let compressed = UInt64(stats.compressor_page_count) * pageSize
            sample.wired = wired
            sample.compressed = compressed
            sample.used = active + wired + compressed + inactive
        }

        let swapText = Shell.runSync("sysctl -n vm.swapusage")
        if let used = firstMatch("used = ([0-9.]+)M", in: swapText), let mb = Double(used) {
            sample.swapUsed = UInt64(mb * 1_000_000)
        }
        return sample
    }

    private func hostCPULoad() -> host_cpu_load_info_data_t? {
        var info = host_cpu_load_info_data_t()
        var count = integer_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        return result == KERN_SUCCESS ? info : nil
    }
}
