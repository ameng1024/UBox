//
//  DiskViews.swift
//  UBox
//
//  磁盘概览、存储空间、磁盘测速。
//

import SwiftUI

// MARK: - 磁盘概览

struct DiskOverviewView: View {
    @ObservedObject private var store = SnapshotStore.shared
    @State private var diskutilText = ""

    var body: some View {
        ToolPage(title: "磁盘概览",
                 subtitle: "容量、文件系统与 SMART · 对应 CrystalDiskInfo",
                 trailing: AnyView(
                    Button("复制 diskutil") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(diskutilText, forType: .string)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                 )) {
            if let snapshot = store.snapshot {
                HStack(spacing: 10) {
                    StatTile(title: "卷数量", value: "\(snapshot.volumes.count)", unit: "个", tint: .indigo)
                    StatTile(title: "总容量",
                             value: Fmt.bytes(Double(snapshot.volumes.map(\.total).reduce(0, +))), tint: .blue)
                    StatTile(title: "总可用",
                             value: Fmt.bytes(Double(snapshot.volumes.map(\.free).reduce(0, +))), tint: .green)
                }

                ForEach(snapshot.volumes) { volume in
                    InfoCard {
                        HStack(spacing: 10) {
                            ToolIconView(icon: "externaldrive.fill", tint: .indigo, size: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(volume.name).font(.system(size: 13, weight: .semibold))
                                Text("\(volume.fileSystem) · \(volume.mountPoint)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(Fmt.bytes(Double(volume.used))) / \(Fmt.bytes(Double(volume.total)))")
                                    .font(.system(size: 11, design: .monospaced))
                                Text(smartText(volume))
                                    .font(.system(size: 10))
                                    .foregroundStyle(volume.smart.lowercased().contains("verified") ? .green : .secondary)
                            }
                        }
                        MetricBar(label: "已用空间", value: volume.usage,
                                  text: String(format: "%.0f%%", volume.usage * 100),
                                  tint: volume.usage > 0.9 ? .red : DS.accent)
                        HStack(spacing: 16) {
                            Text("设备：\(volume.device.isEmpty ? "—" : volume.device)")
                            Text("介质：\(volume.medium.isEmpty ? "—" : volume.medium)")
                            Text(volume.isInternal ? "内置" : "外置")
                        }
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.tertiary)
                    }
                }
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 200)
            }

            InfoCard(title: "diskutil list") {
                Text(diskutilText.isEmpty ? "读取中…" : diskutilText)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }

            NoticeBar(text: "SMART 状态 “Verified” 表示磁盘自检正常。Apple Silicon 内置 SSD 不提供通电次数与写入量等详细 SMART 属性，需第三方工具（需提权）。")
        }
        .task {
            await store.load()
            diskutilText = await Shell.run("diskutil list 2>/dev/null", timeout: 15)
        }
    }

    private func smartText(_ volume: VolumeSpec) -> String {
        if volume.smart.isEmpty { return "SMART —" }
        return "SMART \(volume.smart)"
    }
}

// MARK: - 存储空间

struct StorageSpaceView: View {
    @ObservedObject private var store = SnapshotStore.shared

    var body: some View {
        ToolPage(title: "存储空间", subtitle: "各卷已用 / 可用比例") {
            if let snapshot = store.snapshot {
                let main = snapshot.volumes.max { $0.total < $1.total }
                HStack(spacing: 24) {
                    DonutChart(usage: main?.usage ?? 0)
                        .frame(width: 150, height: 150)
                    VStack(alignment: .leading, spacing: 10) {
                        if let main {
                            Text(main.name).font(.system(size: 16, weight: .bold))
                            InfoRow(label: "总容量", value: Fmt.bytes(Double(main.total)))
                            InfoRow(label: "已使用", value: Fmt.bytes(Double(main.used)))
                            InfoRow(label: "可用", value: Fmt.bytes(Double(main.free)))
                            InfoRow(label: "使用率", value: String(format: "%.1f%%", main.usage * 100),
                                    valueColor: main.usage > 0.9 ? .red : .primary)
                        }
                    }
                    Spacer()
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: DS.cardRadius, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )

                InfoCard(title: "全部卷") {
                    ForEach(snapshot.volumes) { volume in
                        MetricBar(label: "\(volume.name)（\(volume.mountPoint)）",
                                  value: volume.usage,
                                  text: "\(Fmt.bytes(Double(volume.free))) 可用",
                                  tint: volume.usage > 0.9 ? .red : DS.accent)
                    }
                }

                NoticeBar(text: "APFS 卷共享容器空间，多个卷的容量相加可能大于物理磁盘容量。")
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 220)
            }
        }
        .task { await store.load() }
    }
}

/// 环形占用图。
struct DonutChart: View {
    let usage: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.08), lineWidth: 16)
            Circle()
                .trim(from: 0, to: min(max(usage, 0), 1))
                .stroke(usage > 0.9 ? Color.red : DS.accent,
                        style: StrokeStyle(lineWidth: 16, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 1) {
                Text(String(format: "%.0f%%", usage * 100))
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                Text("已使用").font(.system(size: 10)).foregroundStyle(.secondary)
            }
        }
        .padding(6)
    }
}

// MARK: - 磁盘测速

struct DiskSpeedView: View {
    @State private var running = false
    @State private var stage = ""
    @State private var progress: Double = 0
    @State private var result: DiskSpeedResult?
    @State private var sizeMB = 512

    var body: some View {
        ToolPage(title: "磁盘测速",
                 subtitle: "顺序与 4K 随机读写 · 对应 CrystalDiskMark") {
            HStack(spacing: 10) {
                Button(running ? "测试中…" : "开始测速") { run() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(running)
                Picker("测试文件", selection: $sizeMB) {
                    Text("256 MB").tag(256)
                    Text("512 MB").tag(512)
                    Text("1 GB").tag(1024)
                }
                .pickerStyle(.segmented)
                .frame(width: 260)
                .disabled(running)
                Spacer()
            }

            if running {
                VStack(alignment: .leading, spacing: 8) {
                    MetricBar(label: stage.isEmpty ? "准备中" : stage, value: progress,
                              text: String(format: "%.0f%%", progress * 100), tint: .green)
                    Text("正在向临时目录写入测试文件，测试结束后自动删除。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }

            if let result {
                HStack(spacing: 10) {
                    SpeedTile(title: "顺序写入", value: result.sequentialWriteMBs, tint: .blue)
                    SpeedTile(title: "顺序读取", value: result.sequentialReadMBs, tint: .green)
                    SpeedTile(title: "4K 随机写", value: result.randomWriteMBs, tint: .orange)
                    SpeedTile(title: "4K 随机读", value: result.randomReadMBs, tint: .purple)
                }
                InfoCard(title: "测试信息") {
                    InfoRow(label: "顺序文件", value: Fmt.bytes(Double(result.sequentialBytes)))
                    InfoRow(label: "随机次数", value: "\(result.randomOps) 次 × 4 KB")
                    InfoRow(label: "临时目录", value: result.location)
                }
                NoticeBar(text: "写入测试受系统页缓存影响可能偏高；读取已使用 F_NOCACHE 绕过缓存。结果与磁盘剩余空间、机型散热有关。")
            } else if !running {
                NoticeBar(text: "测试会在临时目录生成最多 1 GB 的临时文件，请保证磁盘至少剩余 2 GB；测试过程中不要关闭窗口。")
            }

            InfoCard(title: "测试项目") {
                InfoRow(label: "顺序写入", value: "1 MB 块连续写满测试文件", mono: false)
                InfoRow(label: "顺序读取", value: "1 MB 块连续读，F_NOCACHE 绕过页缓存", mono: false)
                InfoRow(label: "4K 随机写", value: "2,000 次 4 KB 随机偏移写入", mono: false)
                InfoRow(label: "4K 随机读", value: "2,000 次 4 KB 随机偏移读取", mono: false)
                InfoRow(label: "临时文件", value: "测试结束自动删除", mono: false)
            }
        }
        .task { autoRunIfNeeded() }
    }

    private func autoRunIfNeeded() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["UBOX_AUTORUN"] != nil, result == nil, !running {
            sizeMB = 256
            run()
        }
        #endif
    }

    private func run() {
        running = true
        progress = 0
        stage = "准备中"
        result = nil
        Task {
            let outcome = await DiskBenchmark.run(sizeMB: sizeMB) { stageText, value in
                stage = stageText
                progress = value
            }
            await MainActor.run {
                result = outcome
                running = false
                stage = "完成"
            }
        }
    }
}

struct SpeedTile: View {
    let title: String
    let value: Double
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 11)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(String(format: value >= 100 ? "%.0f" : "%.1f", value))
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(tint)
                Text("MB/s").font(.system(size: 10)).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }
}
