//
//  GPUViews.swift
//  UBox
//
//  GPU 详情、GPU 跑分、GPU 烤机、双烤。
//

import SwiftUI

// MARK: - GPU 详情

struct GPUInfoView: View {
    @ObservedObject private var store = SnapshotStore.shared
    @State private var info = GPUDeviceInfo()

    var body: some View {
        ToolPage(title: "GPU 详情", subtitle: "Metal 设备规格与已连接显示器") {
            HStack(spacing: 10) {
                StatTile(title: "GPU", value: info.name.isEmpty ? "—" : info.name, tint: .blue)
                StatTile(title: "统一内存", value: info.isUnifiedMemory ? "是" : "否", tint: .mint)
                StatTile(title: "推荐工作集", value: Fmt.bytes(Double(info.recommendedWorkingSet)), tint: .indigo)
                StatTile(title: "线程组上限", value: "\(info.maxThreadsPerThreadgroup)", unit: "线程", tint: .purple)
            }

            InfoCard(title: "设备") {
                InfoRow(label: "名称", value: info.name)
                InfoRow(label: "Metal", value: store.snapshot?.metalSupport ?? "—")
                InfoRow(label: "设备 ID", value: info.registryID > 0 ? "\(info.registryID)" : "—")
                InfoRow(label: "可用", value: info.available ? "是" : "否")
            }

            if let snapshot = store.snapshot {
                InfoCard(title: "显示器") {
                    ForEach(snapshot.displays) { display in
                        InfoRow(label: display.name,
                                value: "\(display.resolution) · \(display.pixels) \(display.isBuiltIn ? "内建" : "外接")")
                    }
                }
            }

            NoticeBar(text: "Apple Silicon 的 GPU 与 CPU 共用统一内存，没有独立显存容量概念。核心数可在「系统信息 → 关于本机」查看。")
        }
        .task {
            info = GPUTool.deviceInfo()
            await store.load()
        }
    }
}

// MARK: - GPU 跑分

struct GPUBenchmarkView: View {
    @State private var running = false
    @State private var result: GPUBenchResult?
    @State private var best: Double = UserDefaults.standard.double(forKey: "bench.gpu.best")

    var body: some View {
        ToolPage(title: "GPU 跑分",
                 subtitle: "Metal compute 浮点吞吐 · 对应 3DMark / Cinebench GPU") {
            HStack(spacing: 10) {
                Button(running ? "测试中…" : "开始跑分") { run() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(running)
                Text("1M 个 float4 线程 × 120 次浮点循环，取 GPU 提交到完成的时间")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
            }

            if running {
                ProgressView().frame(maxWidth: .infinity, minHeight: 100)
            } else if let result {
                HStack(spacing: 10) {
                    StatTile(title: "估算算力", value: String(format: "%.1f", result.gflops), unit: "GFLOPS", tint: .green)
                    StatTile(title: "耗时", value: String(format: "%.2f", result.seconds), unit: "s", tint: .blue)
                    StatTile(title: "历史最佳", value: best > 0 ? String(format: "%.1f", best) : "—", unit: "GFLOPS", tint: .orange)
                }
                NoticeBar(text: "GFLOPS 为按内核指令数估算的参考值，用于本机前后对比，不等同于厂商峰值算力。")
            } else {
                NoticeBar(text: "点击开始跑分，测试会占用 GPU 约 1 秒。")
            }
        }
    }

    private func run() {
        running = true
        Task {
            let outcome = await GPUTool.benchmark()
            await MainActor.run {
                result = outcome
                running = false
                if outcome.gflops > best {
                    best = outcome.gflops
                    UserDefaults.standard.set(best, forKey: "bench.gpu.best")
                }
            }
        }
    }
}

// MARK: - GPU 烤机

struct GPUStressView: View {
    @State private var running = false
    @State private var duration: TimeInterval = 60
    @State private var elapsed: TimeInterval = 0
    @State private var iterations = 0
    @State private var temperature: Double?
    @State private var task: Task<Void, Never>?

    var body: some View {
        ToolPage(title: "GPU 烤机",
                 subtitle: "持续提交 Metal compute 任务把 GPU 拉满 · 对应 FurMark") {
            HStack(spacing: 10) {
                if running {
                    Button("停止") { stop() }.buttonStyle(PrimaryButtonStyle())
                } else {
                    Button("开始烤机") { start() }.buttonStyle(PrimaryButtonStyle())
                    Picker("时长", selection: $duration) {
                        Text("30 秒").tag(TimeInterval(30))
                        Text("60 秒").tag(TimeInterval(60))
                        Text("120 秒").tag(TimeInterval(120))
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 240)
                }
                Spacer()
            }

            HStack(spacing: 10) {
                StatTile(title: "已运行", value: String(format: "%.0f", elapsed), unit: "s", tint: .blue)
                StatTile(title: "提交轮次", value: "\(iterations)", tint: .purple)
                StatTile(title: "GPU / CPU 温度", value: temperature.map { Fmt.temperature($0) } ?? "—", unit: "℃", tint: .red)
            }

            InfoCard(title: "进度") {
                MetricBar(label: "烤机进度", value: duration > 0 ? min(elapsed / duration, 1) : 0,
                          text: "\(Int(elapsed)) / \(Int(duration)) s", tint: .orange)
            }

            NoticeBar(text: "GPU 满载会让整机温度明显上升。MacBook 无风扇机型温度升高后会自动降频，属正常散热策略。",
                      kind: .warning)
        }
        .onDisappear { stop() }
    }

    private func start() {
        running = true
        elapsed = 0
        iterations = 0
        task = Task {
            await GPUTool.burn(duration: duration) { count, seconds in
                iterations = count
                elapsed = seconds
                temperature = SensorService.shared.summary().cpu
            }
            await MainActor.run {
                running = false
            }
        }
    }

    private func stop() {
        task?.cancel()
        task = nil
        running = false
    }
}

// MARK: - 双烤

struct DualStressView: View {
    @State private var stressor = CPUStressor()
    @State private var running = false
    @State private var elapsed: TimeInterval = 0
    @State private var gpuRounds = 0
    @State private var temperature: Double?
    @State private var timer: Timer?
    @State private var gpuTask: Task<Void, Never>?

    var body: some View {
        ToolPage(title: "双烤整机",
                 subtitle: "CPU + GPU 同时满载，模拟最恶劣工况") {
            HStack(spacing: 10) {
                Button(running ? "停止双烤" : "开始双烤") { running ? stop() : start() }
                    .buttonStyle(PrimaryButtonStyle())
                Text("CPU \(ProcessInfo.processInfo.activeProcessorCount) 线程 + GPU compute 同时压满")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
            }

            HStack(spacing: 10) {
                StatTile(title: "已运行", value: String(format: "%.0f", elapsed), unit: "s", tint: .blue)
                StatTile(title: "GPU 轮次", value: "\(gpuRounds)", tint: .purple)
                StatTile(title: "CPU 温度", value: temperature.map { Fmt.temperature($0) } ?? "—", unit: "℃", tint: .red)
            }

            NoticeBar(text: "双烤负载最重，建议只跑 1–3 分钟观察温度墙与降频表现。若机器出现卡死、黑屏，请立即停止。",
                      kind: .danger)
        }
        .onDisappear { stop() }
    }

    private func start() {
        running = true
        elapsed = 0
        gpuRounds = 0
        stressor = CPUStressor()
        stressor.start()
        gpuTask = Task {
            await GPUTool.burn(duration: 3600) { count, _ in
                gpuRounds = count
            }
        }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            elapsed += 1
            temperature = SensorService.shared.summary().cpu
            if elapsed >= 180 { stop() }
        }
    }

    private func stop() {
        stressor.stop()
        gpuTask?.cancel()
        gpuTask = nil
        timer?.invalidate()
        timer = nil
        running = false
    }
}
