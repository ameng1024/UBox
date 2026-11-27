//
//  CPUMemoryViews.swift
//  UBox
//
//  CPU 跑分、CPU 烤机、内存详情、内存带宽、进程排行。
//

import SwiftUI

// MARK: - CPU 跑分

struct CPUBenchmarkView: View {
    @State private var running = false
    @State private var result: CPUBenchMarkResult?
    @State private var bestSingle: Double = UserDefaults.standard.double(forKey: "bench.cpu.single.best")
    @State private var bestMulti: Double = UserDefaults.standard.double(forKey: "bench.cpu.multi.best")

    private let limit = 3_000_000

    var body: some View {
        ToolPage(title: "CPU 跑分",
                 subtitle: "质数计算基准 · 单核与全核吞吐，对应 wPrime / Fritz Chess") {
            HStack(spacing: 10) {
                Button(running ? "测试中…" : "开始跑分") { run() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(running)
                Text("工作量：统计 \(limit) 以内的素数，单核与 \(ProcessInfo.processInfo.activeProcessorCount) 线程各跑一遍")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
            }

            if running {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("正在计算，约需 3–8 秒（M 系列芯片）…").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 120)
            } else if let result {
                HStack(spacing: 10) {
                    StatTile(title: "单核耗时", value: String(format: "%.2f", result.singleSeconds), unit: "s", tint: .blue)
                    StatTile(title: "多核耗时", value: String(format: "%.2f", result.multiSeconds), unit: "s", tint: .green)
                    StatTile(title: "多核加速", value: String(format: "%.1f", result.acceleration), unit: "×", tint: .purple)
                }
                HStack(spacing: 10) {
                    StatTile(title: "单核得分", value: String(format: "%.2f", result.singleScore), unit: "Mops/s", tint: .blue)
                    StatTile(title: "多核得分", value: String(format: "%.2f", result.multiScore), unit: "Mops/s", tint: .green)
                    StatTile(title: "历史最佳（多核）",
                             value: bestMulti > 0 ? String(format: "%.2f", bestMulti) : "—",
                             unit: "Mops/s", tint: .orange)
                }
                NoticeBar(text: "得分 = 统计数量 / 耗时，单位为百万个数每秒。不同芯片、不同系统负载下会浮动，建议在插电、空闲状态下测试。")
            } else {
                NoticeBar(text: "点击「开始跑分」运行基准。测试期间会把所有核心占满数秒，属正常现象。")
            }

            InfoCard(title: "测试规则") {
                InfoRow(label: "工作量", value: "统计 2…3,000,000 内的素数", mono: false)
                InfoRow(label: "单核", value: "单线程跑一遍全量区间", mono: false)
                InfoRow(label: "多核", value: "按核心数均分区间并行计算", mono: false)
                InfoRow(label: "得分", value: "统计数量 / 耗时（Mops/s）", mono: false)
                InfoRow(label: "参考", value: "同机型多跑几次取最高分，用于判断散热与降频", mono: false)
            }
        }
        .task { autoRunIfNeeded() }
    }

    private func autoRunIfNeeded() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["UBOX_AUTORUN"] != nil, result == nil, !running {
            run()
        }
        #endif
    }

    private func run() {
        running = true
        Task {
            let outcome = await CPUBenchmark.run(limit: limit)
            await MainActor.run {
                result = outcome
                running = false
                if outcome.multiScore > bestMulti {
                    bestMulti = outcome.multiScore
                    UserDefaults.standard.set(bestMulti, forKey: "bench.cpu.multi.best")
                }
                if outcome.singleScore > bestSingle {
                    bestSingle = outcome.singleScore
                    UserDefaults.standard.set(bestSingle, forKey: "bench.cpu.single.best")
                }
            }
        }
    }
}

// MARK: - CPU 烤机

struct CPUStressView: View {
    @State private var stressor = CPUStressor()
    @State private var running = false
    @State private var elapsed: TimeInterval = 0
    @State private var temperature: Double?
    @State private var history: [Double] = []
    @State private var timer: Timer?

    private let threads = ProcessInfo.processInfo.activeProcessorCount

    var body: some View {
        ToolPage(title: "CPU 烤机",
                 subtitle: "全核满载做浮点运算，实时观察温度 · 对应 Prime95 一键烤机") {
            HStack(spacing: 10) {
                Button(running ? "停止烤机" : "开始烤机") { running ? stop() : start() }
                    .buttonStyle(PrimaryButtonStyle())
                Text("线程：\(threads)（与逻辑核心数一致）")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                if running {
                    Text("已运行 \(timeText)")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                }
            }

            HStack(spacing: 10) {
                StatTile(title: "运行时长", value: timeText, tint: .blue)
                StatTile(title: "CPU 温度", value: temperature.map { Fmt.temperature($0) } ?? "—", unit: "℃", tint: .red)
                StatTile(title: "满载温度峰值", value: history.max().map { Fmt.temperature($0) } ?? "—", unit: "℃", tint: .orange)
            }

            InfoCard(title: "温度曲线") {
                if history.isEmpty {
                    Text("开始烤机后每秒记录一次 CPU 温度").font(.system(size: 12)).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 100)
                } else {
                    TemperatureChart(values: history)
                        .frame(height: 120)
                }
            }

            NoticeBar(text: "烤机时 CPU 会持续满载，温度升高、风扇（如有）转速拉满是正常现象。建议观察 3–10 分钟后停止；若出现明显卡顿或温度长时间超过 100 ℃，请立即停止。",
                      kind: .warning)
        }
        .onDisappear { stop() }
    }

    private var timeText: String {
        let total = Int(elapsed)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    private func start() {
        stressor.stop()
        stressor = CPUStressor()
        stressor.start(threads: threads)
        running = true
        elapsed = 0
        history = []
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            elapsed += 1
            let summary = SensorService.shared.summary()
            temperature = summary.cpu
            if let cpu = summary.cpu { history.append(cpu) }
        }
    }

    private func stop() {
        stressor.stop()
        timer?.invalidate()
        timer = nil
        running = false
    }
}

/// 简易温度折线。
struct TemperatureChart: View {
    let values: [Double]

    var body: some View {
        GeometryReader { geo in
            let maximum = max(values.max() ?? 100, 60)
            let minimum = min(values.min() ?? 30, 40)
            let range = max(maximum - minimum, 1)
            ZStack(alignment: .bottomLeading) {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: geo.size.height))
                    path.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height))
                }
                .stroke(Color.primary.opacity(0.08))

                Path { path in
                    for (index, value) in values.enumerated() {
                        let x = values.count <= 1 ? 0 : geo.size.width * CGFloat(index) / CGFloat(values.count - 1)
                        let y = geo.size.height * (1 - CGFloat((value - minimum) / range))
                        if index == 0 { path.move(to: CGPoint(x: x, y: y)) }
                        else { path.addLine(to: CGPoint(x: x, y: y)) }
                    }
                }
                .stroke(DS.accent, lineWidth: 2)

                Text("\(Int(minimum))–\(Int(maximum)) ℃")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }
}

// MARK: - 内存详情

struct MemoryInfoView: View {
    @ObservedObject private var store = SnapshotStore.shared
    @State private var sample = MemorySample()
    @State private var timer: Timer?

    var body: some View {
        ToolPage(title: "内存详情", subtitle: "统一内存容量、类型与实时压力分布") {
            HStack(spacing: 10) {
                StatTile(title: "总容量", value: Fmt.memory(sample.total), tint: .mint)
                StatTile(title: "已用", value: Fmt.bytes(Double(sample.used)), tint: .orange)
                StatTile(title: "压缩内存", value: Fmt.bytes(Double(sample.compressed)), tint: .purple)
                StatTile(title: "交换已用", value: Fmt.bytes(Double(sample.swapUsed)), tint: .red)
            }

            InfoCard(title: "实时占用") {
                MetricBar(label: "已用内存", value: sample.usage,
                          text: "\(Fmt.bytes(Double(sample.used))) / \(Fmt.bytes(Double(sample.total)))",
                          tint: sample.usage > 0.85 ? .red : DS.accent)
                MetricBar(label: "有线内存（不可换出）", value: sample.total > 0 ? Double(sample.wired) / Double(sample.total) : 0,
                          text: Fmt.bytes(Double(sample.wired)), tint: .indigo)
                MetricBar(label: "压缩内存", value: sample.total > 0 ? Double(sample.compressed) / Double(sample.total) : 0,
                          text: Fmt.bytes(Double(sample.compressed)), tint: .purple)
            }

            if let snapshot = store.snapshot {
                InfoCard(title: "规格") {
                    InfoRow(label: "容量", value: Fmt.memory(snapshot.memoryBytes))
                    InfoRow(label: "类型", value: snapshot.memoryType)
                    InfoRow(label: "厂商", value: snapshot.memoryVendor)
                    InfoRow(label: "页大小", value: "\(snapshot.pageSize / 1024) KB")
                }
            }

            NoticeBar(text: "Apple Silicon 使用统一内存，CPU 与 GPU 共享同一块内存，因此没有独立显存，也不存在插槽 / 双通道概念。")
        }
        .task {
            await store.load()
            refresh()
        }
        .onAppear {
            timer?.invalidate()
            timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
                DispatchQueue.main.async { refresh() }
            }
        }
        .onDisappear { timer?.invalidate(); timer = nil }
    }

    private func refresh() {
        sample = SystemMonitor.shared.memorySample()
    }
}

// MARK: - 内存带宽

struct MemoryBandwidthView: View {
    @State private var running = false
    @State private var result: MemoryBandwidthResult?

    var body: some View {
        ToolPage(title: "内存带宽", subtitle: "连续拷贝与写入实测 · 对应 AIDA64 缓存与内存测试") {
            HStack(spacing: 10) {
                Button(running ? "测试中…" : "开始测试") { run() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(running)
                Text("分配 256 MB 缓冲区，分别做 memcpy 与 memset").font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
            }

            if running {
                ProgressView().frame(maxWidth: .infinity, minHeight: 100)
            } else if let result {
                HStack(spacing: 10) {
                    StatTile(title: "拷贝带宽", value: String(format: "%.1f", result.copyGBps), unit: "GB/s", tint: .green)
                    StatTile(title: "写入带宽", value: String(format: "%.1f", result.writeGBps), unit: "GB/s", tint: .blue)
                }
            } else {
                NoticeBar(text: "点击开始测试。结果受 CPU 缓存、并发负载影响，属于短时参考值。")
            }
        }
    }

    private func run() {
        running = true
        Task {
            let outcome = await MemoryBenchmark.run()
            await MainActor.run {
                result = outcome
                running = false
            }
        }
    }
}

// MARK: - 进程排行

struct ProcessListView: View {
    @State private var rows: [ProcessRow] = []
    @State private var sortByMemory = false
    @State private var loading = false

    var body: some View {
        ToolPage(title: "进程排行", subtitle: "按 CPU / 内存排序，快速找出偷跑资源的进程",
                 trailing: AnyView(
                    Button("刷新") { Task { await refresh() } }
                        .buttonStyle(SecondaryButtonStyle())
                 )) {
            HStack(spacing: 8) {
                Picker("排序", selection: $sortByMemory) {
                    Text("CPU 占用").tag(false)
                    Text("内存占用").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 200)
                if loading { ProgressView().controlSize(.small) }
                Spacer()
                Text("共 \(rows.count) 条").font(.system(size: 11)).foregroundStyle(.secondary)
            }

            InfoCard {
                HStack {
                    Text("PID").frame(width: 60, alignment: .leading)
                    Text("CPU%").frame(width: 56, alignment: .trailing)
                    Text("MEM%").frame(width: 56, alignment: .trailing)
                    Text("进程").frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(.secondary)

                if rows.isEmpty {
                    Text(loading ? "读取中…" : "无数据").font(.system(size: 12)).foregroundStyle(.secondary)
                } else {
                    ForEach(sortedRows) { row in
                        HStack {
                            Text("\(row.pid)")
                                .frame(width: 60, alignment: .leading)
                            Text(String(format: "%.1f", row.cpu))
                                .frame(width: 56, alignment: .trailing)
                                .foregroundStyle(row.cpu > 30 ? .red : .primary)
                            Text(String(format: "%.1f", row.memory))
                                .frame(width: 56, alignment: .trailing)
                                .foregroundStyle(.secondary)
                            Text(row.name)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .font(.system(size: 11, design: .monospaced))
                        .padding(.vertical, 1)
                    }
                }
            }
        }
        .task { await refresh() }
    }

    private var sortedRows: [ProcessRow] {
        sortByMemory ? rows.sorted { $0.memory > $1.memory } : rows.sorted { $0.cpu > $1.cpu }
    }

    private func refresh() async {
        loading = true
        rows = await ProcessService.list()
        loading = false
    }
}
