//
//  SystemViews.swift
//  UBox
//
//  电池、电源、网络、USB、登录项、应用列表。
//

import SwiftUI
import AppKit

// MARK: - 电池健康

struct BatteryHealthView: View {
    @State private var info = BatteryInfo()
    @State private var loading = true

    var body: some View {
        ToolPage(title: "电池健康",
                 subtitle: "循环次数、设计容量与当前最大容量 · 对应 BatteryInfoView") {
            if loading {
                ProgressView().frame(maxWidth: .infinity, minHeight: 200)
            } else if !info.present {
                NoticeBar(text: "未检测到电池。台式机（Mac mini / Mac Studio / iMac）没有内置电池，此工具不可用。", kind: .warning)
            } else {
                HStack(alignment: .center, spacing: 24) {
                    DonutChart(usage: info.healthPercent / 100)
                        .frame(width: 150, height: 150)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("电池").font(.system(size: 16, weight: .bold))
                        InfoRow(label: "健康度", value: String(format: "%.0f%%", info.healthPercent),
                                valueColor: info.healthPercent > 80 ? .green : .orange)
                        InfoRow(label: "当前电量", value: "\(info.percent)%")
                        InfoRow(label: "状态", value: info.conditionText)
                        InfoRow(label: "循环次数", value: "\(info.cycleCount) 次")
                    }
                    Spacer()
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: DS.cardRadius, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )

                HStack(spacing: 10) {
                    StatTile(title: "设计容量", value: "\(info.designCapacity)", unit: "mAh", tint: .blue)
                    StatTile(title: "当前最大容量", value: "\(info.maxCapacity)", unit: "mAh", tint: .green)
                    StatTile(title: "电池温度", value: info.temperature.map { Fmt.temperature($0) } ?? "—", unit: "℃", tint: .orange)
                    StatTile(title: "当前功率", value: info.powerText.isEmpty ? "—" : info.powerText, tint: .purple)
                }

                InfoCard(title: "健康度说明") {
                    Text("健康度 = 当前最大容量 / 设计容量。Apple 官方建议：在 1000 次循环内、健康度高于 80% 属正常范围；低于 80% 可考虑更换电池。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .task {
            info = await BatteryService.read()
            loading = false
        }
    }
}

// MARK: - 电源信息

struct PowerInfoView: View {
    @State private var batteryText = ""
    @State private var settingsText = ""

    var body: some View {
        ToolPage(title: "电源信息", subtitle: "供电状态与 pmset 全部参数") {
            InfoCard(title: "pmset -g batt") {
                Text(batteryText.isEmpty ? "读取中…" : batteryText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            InfoCard(title: "pmset -g（电源管理）") {
                Text(settingsText.isEmpty ? "读取中…" : settingsText)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            NoticeBar(text: "修改电源参数需要管理员权限，本工具只读展示，避免影响系统休眠策略。")
        }
        .task {
            batteryText = await Shell.run("pmset -g batt 2>/dev/null", timeout: 10)
            settingsText = await Shell.run("pmset -g 2>/dev/null", timeout: 10)
        }
    }
}

// MARK: - 网络概览

struct NetworkOverviewView: View {
    @ObservedObject private var store = SnapshotStore.shared
    @State private var overview = NetworkOverviewInfo()
    @State private var loading = true

    var body: some View {
        ToolPage(title: "网络概览", subtitle: "接口、IP、网关与 DNS") {
            if loading {
                ProgressView().frame(maxWidth: .infinity, minHeight: 160)
            } else {
                HStack(spacing: 10) {
                    StatTile(title: "默认网关", value: overview.gateway.isEmpty ? "—" : overview.gateway, tint: .blue)
                    StatTile(title: "DNS", value: overview.dns.first ?? "—", tint: .teal)
                    StatTile(title: "活动接口", value: "\(overview.interfaces.count)", unit: "个", tint: .indigo)
                }

                if !overview.wifiName.isEmpty {
                    InfoCard(title: "Wi-Fi") {
                        InfoRow(label: "网络名称", value: overview.wifiName)
                        InfoRow(label: "信号", value: overview.wifiRSSI)
                    }
                }

                InfoCard(title: "接口") {
                    if overview.interfaces.isEmpty {
                        Text("未发现活动网络接口").font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    ForEach(overview.interfaces) { item in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(item.name).font(.system(size: 12, weight: .semibold, design: .monospaced))
                                Text(item.type).font(.system(size: 10)).foregroundStyle(.secondary)
                                Spacer()
                                if !item.hardware.isEmpty {
                                    Text(item.hardware).font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            ForEach(item.addresses, id: \.self) { address in
                                Text(address).font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                InfoCard(title: "DNS 服务器") {
                    if overview.dns.isEmpty {
                        Text("—").font(.system(size: 12)).foregroundStyle(.secondary)
                    } else {
                        ForEach(overview.dns, id: \.self) { server in
                            Text(server).font(.system(size: 12, design: .monospaced))
                        }
                    }
                }
            }
        }
        .task {
            await store.load()
            if let snapshot = store.snapshot {
                overview = await NetworkService.overview(snapshot: snapshot)
            }
            loading = false
        }
    }
}

// MARK: - 连通性测试

struct NetworkTestView: View {
    @State private var results: [NetProbeResult] = []
    @State private var running = false

    private let targets: [(String, String, UInt16)] = [
        ("Apple", "www.apple.com", 443),
        ("百度", "www.baidu.com", 443),
        ("GitHub", "github.com", 443),
        ("阿里云 DNS", "223.5.5.5", 53)
    ]

    var body: some View {
        ToolPage(title: "连通性测试",
                 subtitle: "DNS 解析 + TCP 握手耗时，判断是 DNS 慢还是线路不通") {
            HStack(spacing: 10) {
                Button(running ? "测试中…" : "开始测试") { run() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(running)
                Text("依次对 4 个节点做 DNS 解析与 TCP 握手，单点超时 3 秒").font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
            }

            InfoCard(title: "结果") {
                HStack {
                    Text("节点").frame(width: 90, alignment: .leading)
                    Text("DNS").frame(width: 80, alignment: .trailing)
                    Text("TCP").frame(width: 80, alignment: .trailing)
                    Text("地址 / 错误").frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(.secondary)

                if results.isEmpty {
                    Text("尚未测试").font(.system(size: 12)).foregroundStyle(.secondary).padding(.vertical, 6)
                }
                ForEach(results, id: \.id) { item in
                    ProbeRow(item: item)
                }
            }

            NoticeBar(text: "这是握手时延，不是带宽测速。DNS 快、TCP 慢通常是线路问题；两者都慢多为 DNS 或本地网络问题。")
        }
    }

    private func run() {
        running = true
        Task {
            let outcome = await NetworkService.probe(hosts: targets)
            await MainActor.run {
                results = outcome
                running = false
            }
        }
    }
}

struct ProbeRow: View {
    let item: NetProbeResult

    var body: some View {
        HStack {
            Text(item.name).frame(width: 90, alignment: .leading)
            Text(item.dnsMS.map { String(format: "%.0f ms", $0) } ?? "—")
                .frame(width: 80, alignment: .trailing)
                .foregroundStyle(.secondary)
            Text(item.tcpMS.map { String(format: "%.0f ms", $0) } ?? "—")
                .frame(width: 80, alignment: .trailing)
                .foregroundStyle(item.tcpMS == nil ? Color.red : Color.green)
            Text(item.error ?? item.address)
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(item.error == nil ? Color.secondary : Color.red)
                .lineLimit(1)
        }
        .font(.system(size: 11, design: .monospaced))
        .padding(.vertical, 1)
    }
}

// MARK: - USB 设备

struct USBDevicesView: View {
    @State private var devices: [USBDevice] = []
    @State private var loading = true

    var body: some View {
        ToolPage(title: "USB 设备",
                 subtitle: "当前连接的 USB / Thunderbolt 设备",
                 trailing: AnyView(
                    Button("刷新") { Task { await refresh() } }
                        .buttonStyle(SecondaryButtonStyle())
                 )) {
            if loading {
                ProgressView().frame(maxWidth: .infinity, minHeight: 200)
            } else if devices.isEmpty {
                NoticeBar(text: "未检测到 USB 设备（虚拟机或纯无线环境常见）。连接 U 盘、扩展坞后可刷新。")
            } else {
                InfoCard(title: "设备列表（\(devices.count)）") {
                    ForEach(devices) { device in
                        HStack(spacing: 8) {
                            Image(systemName: "cable.connector").foregroundStyle(.teal)
                            Text(device.name).font(.system(size: 12, weight: .medium))
                            Spacer()
                            Text(device.vendor).font(.system(size: 10)).foregroundStyle(.secondary)
                            if !device.speed.isEmpty {
                                Text(device.speed).font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .task { await refresh() }
    }

    private func refresh() async {
        loading = true
        devices = await USBService.list()
        loading = false
    }
}

// MARK: - 登录项

struct LoginItemsView: View {
    @State private var rows: [LoginItemRow] = []
    @State private var loading = true

    var body: some View {
        ToolPage(title: "登录项",
                 subtitle: "LaunchAgents 与后台服务",
                 trailing: AnyView(
                    Button("刷新") { Task { await refresh() } }
                        .buttonStyle(SecondaryButtonStyle())
                 )) {
            if loading {
                ProgressView().frame(maxWidth: .infinity, minHeight: 200)
            } else if rows.isEmpty {
                NoticeBar(text: "未发现用户级登录项。")
            } else {
                InfoCard(title: "条目（\(rows.count)）") {
                    ForEach(rows) { row in
                        HStack(spacing: 8) {
                            Image(systemName: row.kind.contains("LaunchAgent") ? "doc.badge.gearshape" : "gearshape.2")
                                .foregroundStyle(.orange)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(row.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                                Text(row.detail).font(.system(size: 10)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(row.kind).font(.system(size: 10)).foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            NoticeBar(text: "登录项管理可通过「系统设置 → 通用 → 登录项与扩展」进行，第三方后台服务建议由对应 App 自行关闭。")
        }
        .task { await refresh() }
    }

    private func refresh() async {
        loading = true
        rows = await LoginItemService.list()
        loading = false
    }
}

// MARK: - 应用列表

struct AppListView: View {
    @State private var apps: [AppEntry] = []
    @State private var loading = true
    @State private var query = ""

    private var visible: [AppEntry] {
        let keyword = query.trimmingCharacters(in: .whitespaces)
        guard !keyword.isEmpty else { return apps }
        return apps.filter { $0.name.localizedCaseInsensitiveContains(keyword) }
    }

    var body: some View {
        ToolPage(title: "应用列表",
                 subtitle: "/Applications 与 /System/Applications",
                 trailing: AnyView(
                    HStack(spacing: 8) {
                        TextField("筛选…", text: $query)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 140)
                        Text("\(visible.count) 个").font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                 )) {
            if loading {
                ProgressView().frame(maxWidth: .infinity, minHeight: 200)
            } else {
                InfoCard {
                    LazyVStack(spacing: 0) {
                        ForEach(visible) { app in
                            HStack(spacing: 8) {
                                Text(app.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                                Spacer()
                                Text(app.version).font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 60, alignment: .trailing)
                                Text(Fmt.bytes(Double(app.size)))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                                    .frame(width: 64, alignment: .trailing)
                                Button {
                                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: app.path)])
                                } label: {
                                    Image(systemName: "folder").font(.system(size: 10))
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                            Divider().opacity(0.4)
                        }
                    }
                }
            }
        }
        .task {
            apps = await AppService.list()
            loading = false
        }
    }
}
