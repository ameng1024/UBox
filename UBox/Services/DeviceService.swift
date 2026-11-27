//
//  DeviceService.swift
//  UBox
//
//  电池、网络、USB、进程、登录项与应用列表等设备侧数据。
//

import Foundation
import AppKit
import Darwin

// MARK: - 电池

struct BatteryInfo {
    var present = false
    var cycleCount = 0
    var designCapacity = 0
    var maxCapacity = 0
    var currentCapacity = 0
    var percent = 0
    var isCharging = false
    var isPluggedIn = false
    var temperature: Double?
    var healthPercent: Double = 0
    var powerText = ""
    var conditionText = ""
}

enum BatteryService {

    static func read() async -> BatteryInfo {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var info = BatteryInfo()

                let ioreg = Shell.runSync("ioreg -rn AppleSmartBattery 2>/dev/null")
                let battery = Shell.runSync("pmset -g batt 2>/dev/null")

                info.present = !ioreg.isEmpty
                info.cycleCount = matchInt("CycleCount", in: ioreg) ?? 0
                info.designCapacity = matchInt("DesignCapacity", in: ioreg) ?? 0
                info.maxCapacity = matchInt("AppleRawMaxCapacity", in: ioreg)
                    ?? matchInt("NominalChargeCapacity", in: ioreg) ?? 0
                info.currentCapacity = matchInt("AppleRawCurrentCapacity", in: ioreg) ?? 0
                if let temp = matchInt("Temperature", in: ioreg) {
                    info.temperature = Double(temp) / 100
                }
                if info.designCapacity > 0, info.maxCapacity > 0 {
                    info.healthPercent = min(100, Double(info.maxCapacity) / Double(info.designCapacity) * 100)
                }

                info.isPluggedIn = battery.contains("AC Power")
                info.isCharging = battery.contains("charging") && !battery.contains("discharging")
                if let percent = firstMatch("(\\d+)%", in: battery), let value = Int(percent) {
                    info.percent = value
                }
                info.conditionText = info.isCharging ? "充电中" : (info.isPluggedIn ? "已接电源" : "放电中")

                if let power = matchInt("BatteryPower", in: ioreg) {
                    info.powerText = String(format: "%.2f W", Double(abs(power)) / 1000)
                }
                continuation.resume(returning: info)
            }
        }
    }
}

// MARK: - 网络

struct NetworkOverviewInfo {
    var gateway = ""
    var dns: [String] = []
    var wifiName = ""
    var wifiRSSI = ""
    var interfaces: [NetInterface] = []
}

struct NetProbeResult: Identifiable {
    let id = UUID()
    var name: String
    var host: String
    var dnsMS: Double?
    var tcpMS: Double?
    var address: String
    var error: String?
}

enum NetworkService {

    static func overview(snapshot: HardwareSnapshot) async -> NetworkOverviewInfo {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var info = NetworkOverviewInfo()
                info.interfaces = snapshot.interfaces

                let route = Shell.runSync("route -n get default 2>/dev/null")
                info.gateway = firstMatch("gateway:\\s*([0-9a-fA-F.:]+)", in: route)
                    ?? firstMatch("interface:\\s*([a-z0-9]+)", in: route) ?? ""

                let dns = Shell.runSync("scutil --dns 2>/dev/null | awk '/nameserver/ {print $3}' | sort -u | head -4")
                info.dns = dns.split(separator: "\n").map(String.init)

                let airport = Shell.runSync("system_profiler SPAirPortDataType 2>/dev/null")
                info.wifiName = firstMatch("Current Network Information:\\s*\\n\\s*([^:\\n]+):", in: airport) ?? ""
                info.wifiRSSI = firstMatch("Signal / Noise:\\s*(-?\\d+ dBm)", in: airport) ?? ""

                continuation.resume(returning: info)
            }
        }
    }

    /// 对一组目标做 DNS 解析 + TCP 握手计时。
    static func probe(hosts: [(String, String, UInt16)]) async -> [NetProbeResult] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let results = hosts.map { item -> NetProbeResult in
                    var result = NetProbeResult(name: item.0, host: item.1, address: "")
                    let dnsStart = DispatchTime.now().uptimeNanoseconds
                    var addr = sockaddr_storage()
                    let lookup = resolve(item.1, port: item.2, into: &addr)
                    result.dnsMS = Double(DispatchTime.now().uptimeNanoseconds - dnsStart) / 1e6
                    guard lookup.succeeded else {
                        result.error = "DNS 解析失败"
                        return result
                    }
                    result.address = lookup.address
                    let tcpStart = DispatchTime.now().uptimeNanoseconds
                    if connectSocket(addr, timeout: 3) {
                        result.tcpMS = Double(DispatchTime.now().uptimeNanoseconds - tcpStart) / 1e6
                    } else {
                        result.error = "连接超时"
                    }
                    return result
                }
                continuation.resume(returning: results)
            }
        }
    }

    private static func resolve(_ host: String, port: UInt16,
                                into storage: inout sockaddr_storage) -> (succeeded: Bool, address: String) {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        var info: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, String(port), &hints, &info) == 0, let first = info else {
            return (false, "")
        }
        defer { freeaddrinfo(info) }
        guard let addr = first.pointee.ai_addr else { return (false, "") }
        memcpy(&storage, addr, Int(first.pointee.ai_addrlen))

        var text = ""
        if addr.pointee.sa_family == AF_INET {
            var sin = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
            text = withUnsafePointer(to: &sin.sin_addr) { pointer in
                var host = pointer.pointee
                return String(cString: inet_ntoa(host))
            }
        } else {
            text = host
        }
        return (true, text)
    }

    private static func connectSocket(_ storage: sockaddr_storage, timeout: TimeInterval) -> Bool {
        let family = Int32(storage.ss_family)
        let socketFD = socket(family, SOCK_STREAM, 0)
        guard socketFD >= 0 else { return false }
        defer { close(socketFD) }

        var address = storage
        let length: socklen_t = family == AF_INET
            ? socklen_t(MemoryLayout<sockaddr_in>.size)
            : socklen_t(MemoryLayout<sockaddr_in6>.size)

        let flags = fcntl(socketFD, F_GETFL, 0)
        _ = fcntl(socketFD, F_SETFL, flags | O_NONBLOCK)

        let result = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(socketFD, $0, length)
            }
        }
        if result == 0 { return true }
        guard errno == EINPROGRESS else { return false }

        var pollFD = pollfd(fd: socketFD, events: Int16(POLLOUT), revents: 0)
        let milliseconds = Int32(timeout * 1000)
        guard poll(&pollFD, 1, milliseconds) > 0 else { return false }

        var error: Int32 = 0
        var size = Int32(MemoryLayout<Int32>.size)
        getsockopt(socketFD, SOL_SOCKET, SO_ERROR, &error, &size)
        return error == 0
    }
}

// MARK: - USB 设备

struct USBDevice: Identifiable {
    let id = UUID()
    var name: String
    var vendor: String
    var speed: String
}

enum USBService {
    static func list() async -> [USBDevice] {
        let text = await Shell.run("system_profiler -json SPUSBDataType 2>/dev/null", timeout: 25)
        guard let data = text.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = root["SPUSBDataType"] as? [[String: Any]] else { return [] }

        var devices: [USBDevice] = []
        func walk(_ nodes: [[String: Any]]) {
            for node in nodes {
                if let name = node["_name"] as? String {
                    devices.append(USBDevice(
                        name: name,
                        vendor: node["manufacturer"] as? String ?? node["vendor_id"] as? String ?? "",
                        speed: node["link_speed"] as? String ?? node["device_speed"] as? String ?? ""
                    ))
                }
                if let children = node["_items"] as? [[String: Any]] {
                    walk(children)
                }
            }
        }
        walk(items)
        return devices
    }
}

// MARK: - 进程

struct ProcessRow: Identifiable {
    let id = UUID()
    var pid: Int
    var cpu: Double
    var memory: Double      // 百分比
    var name: String
}

enum ProcessService {
    static func list() async -> [ProcessRow] {
        let text = await Shell.run("ps -Ao pid=,pcpu=,pmem=,comm= -r 2>/dev/null | head -60", timeout: 10)
        return text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            guard parts.count >= 4, let pid = Int(parts[0]),
                  let cpu = Double(parts[1]), let mem = Double(parts[2]) else { return nil }
            let name = parts[3...].joined(separator: " ")
            return ProcessRow(pid: pid, cpu: cpu, memory: mem,
                              name: (name as NSString).lastPathComponent)
        }
    }
}

// MARK: - 应用列表

struct AppEntry: Identifiable {
    let id = UUID()
    var name: String
    var version: String
    var path: String
    var size: UInt64
}

enum AppService {
    static func list() async -> [AppEntry] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let fm = FileManager.default
                let roots = ["/Applications", "/System/Applications"]
                var apps: [AppEntry] = []

                for root in roots {
                    guard let items = try? fm.contentsOfDirectory(atPath: root) else { continue }
                    for item in items where item.hasSuffix(".app") {
                        let path = root + "/" + item
                        let plist = path + "/Contents/Info.plist"
                        var name = (item as NSString).deletingPathExtension
                        var version = ""
                        if let data = fm.contents(atPath: plist),
                           let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
                            name = dict["CFBundleDisplayName"] as? String
                                ?? dict["CFBundleName"] as? String ?? name
                            version = dict["CFBundleShortVersionString"] as? String ?? ""
                        }
                        var size: UInt64 = 0
                        if let attrs = try? fm.attributesOfItem(atPath: path),
                           let number = attrs[.size] as? NSNumber {
                            size = number.uint64Value
                        }
                        apps.append(AppEntry(name: name, version: version, path: path, size: size))
                    }
                }
                apps.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                continuation.resume(returning: apps)
            }
        }
    }
}

// MARK: - 登录项

struct LoginItemRow: Identifiable {
    let id = UUID()
    var name: String
    var kind: String
    var detail: String
}

enum LoginItemService {
    static func list() async -> [LoginItemRow] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var rows: [LoginItemRow] = []
                // 1. 用户 LaunchAgents（不调用 System Events，避免触发自动化权限授权）
                let agents = (NSHomeDirectory() as NSString).appendingPathComponent("Library/LaunchAgents")
                if let files = try? FileManager.default.contentsOfDirectory(atPath: agents) {
                    for file in files where file.hasSuffix(".plist") {
                        rows.append(LoginItemRow(name: (file as NSString).deletingPathExtension,
                                                 kind: "用户 LaunchAgent",
                                                 detail: "~/Library/LaunchAgents"))
                    }
                }

                // 2. 后台服务（launchctl）
                let launchd = Shell.runSync("launchctl list 2>/dev/null | tail -n +2 | awk '{print $3}' | grep -v '^com.apple' | head -30")
                for line in launchd.split(separator: "\n") {
                    let name = String(line).trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty {
                        rows.append(LoginItemRow(name: name, kind: "后台服务", detail: "launchctl"))
                    }
                }

                continuation.resume(returning: rows)
            }
        }
    }
}
