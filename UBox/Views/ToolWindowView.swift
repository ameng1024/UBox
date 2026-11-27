//
//  ToolWindowView.swift
//  UBox
//
//  工具窗口容器：按 ToolAction 路由到对应功能页。
//

import SwiftUI
import Combine

/// 硬件快照缓存：多个工具窗口共用，5 分钟内复用，避免反复调用 system_profiler。
final class SnapshotStore: ObservableObject {
    static let shared = SnapshotStore()

    @Published private(set) var snapshot: HardwareSnapshot?
    @Published private(set) var isLoading = false

    private var loadedAt: Date?
    private var loading = false

    func load(force: Bool = false) async {
        if !force, let loadedAt, Date().timeIntervalSince(loadedAt) < 300 { return }
        if loading { return }
        loading = true
        isLoading = true
        let result = await HardwareCollector.collect()
        snapshot = result
        loadedAt = Date()
        loading = false
        isLoading = false
    }
}

struct ToolWindowView: View {
    let tool: ToolItem

    var body: some View {
        Group {
            switch tool.action {
            case .hardwareOverview:   HardwareOverviewView()
            case .systemInfo:         SystemInfoView()
            case .sensorMonitor:      SensorMonitorView()
            case .hardwareReport:     HardwareReportView()
            case .cpuInfo:            CPUInfoView()
            case .cpuBenchmark:       CPUBenchmarkView()
            case .cpuStress:          CPUStressView()
            case .processList:        ProcessListView()
            case .memoryInfo:         MemoryInfoView()
            case .memoryBandwidth:    MemoryBandwidthView()
            case .gpuInfo:            GPUInfoView()
            case .gpuBenchmark:       GPUBenchmarkView()
            case .gpuStress:          GPUStressView()
            case .dualStress:         DualStressView()
            case .diskOverview:       DiskOverviewView()
            case .diskSpeed:          DiskSpeedView()
            case .storageSpace:       StorageSpaceView()
            case .screenDeadPixel:    ScreenTestView(mode: .deadPixel)
            case .screenBacklight:    ScreenTestView(mode: .backlight)
            case .screenGray:         ScreenTestView(mode: .gray)
            case .screenColor:        ScreenTestView(mode: .color)
            case .screenInfo:         ScreenInfoView()
            case .keyboardTest:       KeyboardTestView()
            case .mouseTest:          MouseTestView()
            case .usbDevices:         USBDevicesView()
            case .batteryHealth:      BatteryHealthView()
            case .powerInfo:          PowerInfoView()
            case .networkOverview:    NetworkOverviewView()
            case .networkTest:        NetworkTestView()
            case .launchItems:        LoginItemsView()
            case .appList:            AppListView()
            case .externalTools:      ExternalToolsView()
            case .about:              AboutView()
            case .openURL(let text):
                VStack(spacing: 12) {
                    Image(systemName: "safari").font(.system(size: 30)).foregroundStyle(.secondary)
                    Text("该工具在浏览器中打开").foregroundStyle(.secondary)
                    Button("打开 \(text)") {
                        if let url = URL(string: text) { NSWorkspace.shared.open(url) }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                .frame(width: 420, height: 200)
            }
        }
        .frame(minWidth: 760, idealWidth: 840, minHeight: 520, idealHeight: 640)
        .navigationTitle(tool.name)
    }
}
