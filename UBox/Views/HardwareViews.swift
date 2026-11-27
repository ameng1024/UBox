//
//  HardwareViews.swift
//  UBox
//
//  硬件概览、系统信息、传感器监控、硬件报告、CPU 详情。
//

import SwiftUI
import AppKit

// MARK: - 硬件概览

struct HardwareOverviewView: View {
    @ObservedObject private var store = SnapshotStore.shared

    var body: some View {
        ToolPage(title: "硬件概览",
                 subtitle: "整机配置一屏看全 · sysctl / IOKit / system_profiler",
                 trailing: AnyView(
                    Button("重新采集") { Task { await store.load(force: true) } }
                        .buttonStyle(SecondaryButtonStyle())
                 )) {
            if let snapshot = store.snapshot {
                content(snapshot)
            } else {
                loadingState
            }
        }
        .task { await store.load() }
    }

    private var loadingState: some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small)
            Text("正在读取硬件信息，system_profiler 首次采集约需 3–8 秒…")
                .font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }

    @ViewBuilder
    private func content(_ snapshot: HardwareSnapshot) -> some View {
        HStack(spacing: 12) {
            ToolIconView(icon: "desktopcomputer", tint: .blue, size: 50)
            VStack(alignment: .leading, spacing: 3) {
                Text(snapshot.machineName.isEmpty ? snapshot.modelIdentifier : snapshot.machineName)
                    .font(.system(size: 17, weight: .bold))
                Text("\(snapshot.chip) · \(snapshot.modelIdentifier)")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer()
            Button("复制配置") { copyReport(snapshot) }
                .buttonStyle(PrimaryButtonStyle())
        }

        HStack(spacing: 10) {
            StatTile(title: "处理器", value: "\(snapshot.totalCores)", unit: "核", tint: .blue)
            StatTile(title: "内存", value: Fmt.memory(snapshot.memoryBytes).replacingOccurrences(of: " GB", with: ""),
                     unit: "GB", tint: .mint)
            StatTile(title: "磁盘可用", value: snapshot.volumes.first.map { Fmt.bytes(Double($0.free)) } ?? "—",
                     unit: "", tint: .indigo)
            StatTile(title: "显示器", value: "\(snapshot.displays.count)", unit: "台", tint: .purple)
        }

        InfoCard(title: "处理器") {
            InfoRow(label: "芯片", value: snapshot.chip)
            InfoRow(label: "核心", value: snapshot.cpuCoreSummary)
            InfoRow(label: "缓存 L2", value: snapshot.l2Cache > 0 ? Fmt.bytes(Double(snapshot.l2Cache)) : "—")
            InfoRow(label: "缓存行", value: snapshot.cacheLine > 0 ? "\(snapshot.cacheLine) B" : "—")
        }

        InfoCard(title: "内存") {
            InfoRow(label: "容量", value: Fmt.memory(snapshot.memoryBytes))
            InfoRow(label: "类型", value: snapshot.memoryType)
            InfoRow(label: "厂商", value: snapshot.memoryVendor)
            InfoRow(label: "页大小", value: snapshot.pageSize > 0 ? "\(snapshot.pageSize / 1024) KB" : "—")
        }

        InfoCard(title: "显卡与显示器") {
            InfoRow(label: "GPU", value: snapshot.gpuName)
            InfoRow(label: "Metal", value: snapshot.metalSupport)
            ForEach(snapshot.displays) { display in
                InfoRow(label: display.name,
                        value: "\(display.resolution) · \(display.pixels) \(display.isBuiltIn ? "内建" : "外接")")
            }
        }

        InfoCard(title: "存储") {
            ForEach(snapshot.volumes.prefix(4)) { volume in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(volume.name).font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Text("\(Fmt.bytes(Double(volume.used))) / \(Fmt.bytes(Double(volume.total)))")
                            .font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.08))
                            Capsule().fill(volume.usage > 0.9 ? Color.red : DS.accent)
                                .frame(width: max(2, geo.size.width * volume.usage))
                        }
                    }
                    .frame(height: 5)
                }
                .padding(.vertical, 2)
            }
        }

        InfoCard(title: "网络") {
            ForEach(snapshot.interfaces) { item in
                InfoRow(label: "\(item.name) \(item.type)", value: item.addresses.joined(separator: ", "))
            }
        }

        InfoCard(title: "系统") {
            InfoRow(label: "macOS", value: "\(snapshot.osVersion) (\(snapshot.osBuild))")
            InfoRow(label: "内核", value: snapshot.kernelVersion)
            InfoRow(label: "机型", value: "\(snapshot.modelIdentifier) · \(snapshot.modelNumber)")
            InfoRow(label: "序列号", value: snapshot.serialNumber)
            InfoRow(label: "UUID", value: snapshot.hardwareUUID)
        }
    }

    private func copyReport(_ snapshot: HardwareSnapshot) {
        let text = """
        【硬件配置】\(snapshot.machineName) / \(snapshot.chip)
        机型：\(snapshot.modelIdentifier)  序列号：\(snapshot.serialNumber)
        处理器：\(snapshot.cpuCoreSummary)
        内存：\(Fmt.memory(snapshot.memoryBytes)) \(snapshot.memoryType)
        显卡：\(snapshot.gpuName)  \(snapshot.metalSupport)
        系统：macOS \(snapshot.osVersion) (\(snapshot.osBuild))
        """
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

// MARK: - 系统信息

struct SystemInfoView: View {
    @ObservedObject private var store = SnapshotStore.shared
    @State private var unameText = ""
    @State private var bootTime = ""

    var body: some View {
        ToolPage(title: "系统信息", subtitle: "版本、机型与运行时长") {
            if let snapshot = store.snapshot {
                HStack(spacing: 10) {
                    StatTile(title: "macOS", value: snapshot.osVersion, tint: .indigo)
                    StatTile(title: "内核", value: snapshot.kernelVersion, tint: .teal)
                    StatTile(title: "已运行", value: uptimeText(snapshot.uptime), tint: .orange)
                }
                InfoCard(title: "系统") {
                    InfoRow(label: "系统版本", value: "macOS \(snapshot.osVersion) (\(snapshot.osBuild))")
                    InfoRow(label: "内核版本", value: snapshot.kernelVersion)
                    InfoRow(label: "机型标识", value: snapshot.modelIdentifier)
                    InfoRow(label: "机型名称", value: snapshot.machineName)
                    InfoRow(label: "芯片", value: snapshot.chip)
                    InfoRow(label: "序列号", value: snapshot.serialNumber)
                    InfoRow(label: "硬件 UUID", value: snapshot.hardwareUUID)
                    InfoRow(label: "启动盘可用", value: snapshot.bootVolume)
                }
                InfoCard(title: "内核信息（uname -a）") {
                    Text(unameText.isEmpty ? "读取中…" : unameText)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 200)
            }
        }
        .task {
            await store.load()
            unameText = await Shell.run("uname -a", timeout: 5)
        }
    }

    private func uptimeText(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        let days = total / 86400
        let hours = (total % 86400) / 3600
        let minutes = (total % 3600) / 60
        if days > 0 { return "\(days)天\(hours)小时" }
        if hours > 0 { return "\(hours)小时\(minutes)分" }
        return "\(minutes)分"
    }
}

// MARK: - 传感器监控

struct SensorMonitorView: View {
    @State private var readings: [SensorReading] = []
    @State private var summary = SensorSummary(readings: [])
    @State private var timer: Timer?

    var body: some View {
        ToolPage(title: "传感器监控",
                 subtitle: "Apple Silicon 温度传感器 · IOHID 只读，无需 root") {
            if !SensorService.shared.isAvailable || readings.isEmpty {
                NoticeBar(text: "未读取到温度传感器。部分机型或系统版本可能限制该接口，可尝试重启后再打开。",
                          kind: .warning)
            }

            HStack(spacing: 10) {
                StatTile(title: "CPU 温度", value: summary.cpu.map { Fmt.temperature($0) } ?? "—",
                         unit: "℃", tint: .red)
                StatTile(title: "SSD 温度", value: summary.ssd.map { Fmt.temperature($0) } ?? "—",
                         unit: "℃", tint: .orange)
                StatTile(title: "电池温度", value: summary.battery.map { Fmt.temperature($0) } ?? "—",
                         unit: "℃", tint: .green)
                StatTile(title: "传感器数", value: "\(readings.count)", unit: "个", tint: .secondary)
            }

            InfoCard(title: "全部传感器（每秒刷新）") {
                ScrollView {
                    VStack(alignment: .leading, spacing: 1) {
                        ForEach(readings) { reading in
                            HStack {
                                Text(reading.kind.rawValue)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(reading.kind == .cpu ? Color.red : (reading.kind == .ssd ? Color.orange : Color.secondary))
                                    .frame(width: 34, alignment: .leading)
                                Text(reading.name)
                                    .font(.system(size: 12, design: .monospaced))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: 8)
                                Text("\(Fmt.temperature(reading.celsius))°")
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                                    .lineLimit(1)
                                    .frame(width: 70, alignment: .trailing)
                            }
                            .padding(.vertical, 1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.never)
                .frame(height: 288)
            }

            NoticeBar(text: "传感器名称为 Apple 内部命名（PMU tdie = CPU die，NAND = 闪存，gas gauge = 电池）。负值或异常读数已自动过滤。")
        }
        .onAppear { refresh(); startTimer() }
        .onDisappear { timer?.invalidate(); timer = nil }
    }

    private func refresh() {
        readings = SensorService.shared.readAll()
        summary = SensorService.shared.summary()
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            Task { @MainActor in refresh() }
        }
    }
}

// MARK: - 硬件报告

struct HardwareReportView: View {
    @ObservedObject private var store = SnapshotStore.shared
    @State private var report = ""
    @State private var savedPath = ""

    var body: some View {
        ToolPage(title: "硬件报告", subtitle: "导出 Markdown 配置清单") {
            HStack {
                Button("生成报告") { Task { await generate() } }
                    .buttonStyle(PrimaryButtonStyle())
                Button("保存为 .md") { save() }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(report.isEmpty)
                Button("复制") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(report, forType: .string)
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(report.isEmpty)
                Spacer()
                if !savedPath.isEmpty {
                    Text("已保存：\(savedPath)").font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }

            if report.isEmpty {
                NoticeBar(text: "点击「生成报告」后会把整机配置整理成 Markdown，包含处理器、内存、显卡、存储、网络与系统版本。")
            } else {
                InfoCard(title: "预览") {
                    Text(report)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .task { await store.load() }
    }

    private func generate() async {
        await store.load()
        guard let s = store.snapshot else { return }
        report = """
        # 硬件配置报告

        | 项目 | 信息 |
        | --- | --- |
        | 机型 | \(s.machineName)（\(s.modelIdentifier)） |
        | 型号 | \(s.modelNumber) |
        | 芯片 | \(s.chip) |
        | 处理器 | \(s.cpuCoreSummary) |
        | 内存 | \(Fmt.memory(s.memoryBytes)) \(s.memoryType) \(s.memoryVendor) |
        | 显卡 | \(s.gpuName) · \(s.metalSupport) |
        | 系统 | macOS \(s.osVersion)（\(s.osBuild)） |
        | 内核 | \(s.kernelVersion) |
        | 序列号 | \(s.serialNumber) |
        | 硬件 UUID | \(s.hardwareUUID) |

        ## 存储
        \(s.volumes.map { "- \($0.name)：\(Fmt.bytes(Double($0.used))) / \(Fmt.bytes(Double($0.total)))（\($0.fileSystem)，SMART：\($0.smart)）" }.joined(separator: "\\n"))

        ## 显示器
        \(s.displays.map { "- \($0.name)：\($0.resolution)（\($0.pixels)）" }.joined(separator: "\\n"))

        ## 网络
        \(s.interfaces.map { "- \($0.name)（\($0.type)）：\($0.addresses.joined(separator: ", "))" }.joined(separator: "\\n"))

        > 由UBox Mac 版生成 · \(Date().formatted(date: .numeric, time: .standard))
        """
    }

    private func save() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "硬件报告.md"
        panel.allowedContentTypes = []
        if panel.runModal() == .OK, let url = panel.url {
            try? report.write(to: url, atomically: true, encoding: .utf8)
            savedPath = url.path
        }
    }
}

// MARK: - CPU 详情

struct CPUInfoView: View {
    @ObservedObject private var store = SnapshotStore.shared
    @State private var properties: [(String, String)] = []

    var body: some View {
        ToolPage(title: "CPU 详情", subtitle: "型号、核心、缓存与指令集") {
            if let snapshot = store.snapshot {
                HStack(spacing: 10) {
                    StatTile(title: "芯片", value: snapshot.chip, tint: .blue)
                    StatTile(title: "物理核心", value: "\(snapshot.totalCores)", unit: "核", tint: .indigo)
                    StatTile(title: "性能核", value: "\(snapshot.performanceCores)", unit: "核", tint: .orange)
                    StatTile(title: "能效核", value: "\(snapshot.efficiencyCores)", unit: "核", tint: .green)
                }
                InfoCard(title: "处理器") {
                    InfoRow(label: "品牌", value: snapshot.chip)
                    InfoRow(label: "核心拓扑", value: snapshot.cpuCoreSummary)
                    InfoRow(label: "逻辑处理器", value: "\(ProcessInfo.processInfo.processorCount)")
                    InfoRow(label: "架构", value: architecture)
                    InfoRow(label: "L2 缓存", value: snapshot.l2Cache > 0 ? Fmt.bytes(Double(snapshot.l2Cache)) : "—")
                    InfoRow(label: "缓存行", value: "\(snapshot.cacheLine) B")
                    InfoRow(label: "页大小", value: "\(snapshot.pageSize / 1024) KB")
                }
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 160)
            }

            InfoCard(title: "特性与指令集（sysctl）") {
                ForEach(properties, id: \.0) { item in
                    InfoRow(label: item.0, value: item.1)
                }
            }

            NoticeBar(text: "Apple Silicon 不提供公开的实时核心频率接口，频率信息需 powermetrics（root）。此处展示可公开获取的规格与指令集。")
        }
        .task {
            await store.load()
            let keys = ["hw.optional.arm64", "hw.optional.neon", "hw.cputype", "hw.cpusubtype",
                        "hw.targettype", "hw.packages", "hw.tbfrequency", "machdep.cpu.brand_string"]
            properties = keys.compactMap { key in
                guard let value = HardwareCollector.sysctlString(key) ?? HardwareCollector.sysctlUInt64(key).map(String.init),
                      !value.isEmpty else { return nil }
                return (key, value)
            }
        }
    }

    private var architecture: String {
        #if arch(arm64)
        return "ARM64（Apple Silicon）"
        #else
        return "x86_64（Intel）"
        #endif
    }
}
