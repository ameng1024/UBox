//
//  SensorService.swift
//  UBox
//
//  Apple Silicon 传感器读取：通过 IOHIDEventSystemClient 读取温度传感器。
//  这是 Core Temp / HWiNFO 温度面板在 macOS 上的对应实现，无需 root 权限。
//  属于 IOKit 未公开接口，仅用于本机只读监控；上架 App Store 需换用公开 API。
//

import Foundation
import IOKit

// IOHIDEventSystemClient 相关符号未在公开头文件中导出，这里直接按 ABI 声明。
@_silgen_name("IOHIDEventSystemClientCreateWithType")
private func IOHIDEventSystemClientCreateWithType(_ allocator: CFAllocator?, _ type: Int32, _ options: CFDictionary?) -> OpaquePointer?

@_silgen_name("IOHIDEventSystemClientCopyServices")
private func IOHIDEventSystemClientCopyServices(_ client: OpaquePointer) -> CFArray?

@_silgen_name("IOHIDServiceClientCopyProperty")
private func IOHIDServiceClientCopyProperty(_ service: CFTypeRef, _ key: CFString) -> CFTypeRef?

@_silgen_name("IOHIDServiceClientCopyEvent")
private func IOHIDServiceClientCopyEvent(_ service: CFTypeRef, _ type: Int32, _ matching: Int32, _ options: Int32) -> CFTypeRef?

@_silgen_name("IOHIDEventGetFloatValue")
private func IOHIDEventGetFloatValue(_ event: OpaquePointer, _ field: Int32) -> Double

struct SensorReading: Identifiable, Hashable {
    let id = UUID()
    var name: String
    var celsius: Double
    var kind: Kind

    enum Kind: String {
        case cpu = "CPU"
        case gpu = "GPU"
        case ssd = "SSD"
        case battery = "电池"
        case other = "其他"
    }
}

/// 传感器汇总：给「硬件概览」「烤机」等页面用的关键读数。
struct SensorSummary {
    var cpu: Double?
    var gpu: Double?
    var ssd: Double?
    var battery: Double?
    var readings: [SensorReading]

    var cpuText: String { cpu.map { Fmt.temperature($0) + " ℃" } ?? "不支持" }
}

final class SensorService {
    static let shared = SensorService()

    private var client: OpaquePointer?
    private let kIOHIDEventTypeTemperature: Int32 = 15

    private init() {
        // type = 1 对应 kIOHIDEventSystemClientTypeMonitor
        client = IOHIDEventSystemClientCreateWithType(kCFAllocatorDefault, 1, nil)
    }

    var isAvailable: Bool { client != nil }

    /// 读取全部温度传感器（已去重、已过滤无效读数）。
    func readAll() -> [SensorReading] {
        guard let client, let services = IOHIDEventSystemClientCopyServices(client) else {
            return []
        }
        let array = services as NSArray

        var buckets: [String: [Double]] = [:]
        for case let service as CFTypeRef in array {
            guard let event = IOHIDServiceClientCopyEvent(service, kIOHIDEventTypeTemperature, 0, 0) else { continue }
            let value = IOHIDEventGetFloatValue(unsafeBitCast(event, to: OpaquePointer.self),
                                                kIOHIDEventTypeTemperature << 16)
            guard value > 1, value < 150 else { continue }

            let name = (IOHIDServiceClientCopyProperty(service, "Product" as CFString) as? String) ?? "未知传感器"
            buckets[name, default: []].append(value)
        }

        return buckets
            .map { name, values in
                SensorReading(name: name,
                              celsius: values.reduce(0, +) / Double(values.count),
                              kind: Self.kind(for: name))
            }
            .sorted { lhs, rhs in
                if lhs.kind == rhs.kind { return lhs.name < rhs.name }
                return lhs.kind.rawValue < rhs.kind.rawValue
            }
    }

    func summary() -> SensorSummary {
        let readings = readAll()
        func peak(_ kind: SensorReading.Kind) -> Double? {
            readings.filter { $0.kind == kind }.map(\.celsius).max()
        }
        return SensorSummary(cpu: peak(.cpu), gpu: peak(.gpu), ssd: peak(.ssd),
                             battery: peak(.battery), readings: readings)
    }

    private static func kind(for name: String) -> SensorReading.Kind {
        let lower = name.lowercased()
        if lower.contains("tdie") { return .cpu }
        if lower.contains("tdev") { return .gpu }
        if lower.contains("nand") || lower.contains("ssd") || lower.contains("flash") { return .ssd }
        if lower.contains("gas gauge") || lower.contains("battery") { return .battery }
        return .other
    }
}
