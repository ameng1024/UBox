//
//  ToolCatalog.swift
//  UBox
//
//  工具目录：对标 Windows 版硬编码在 MainWindow.xaml.cs 里的 GetXxxTools() 清单。
//

import SwiftUI

// MARK: - 分类

enum ToolCategory: String, CaseIterable, Identifiable, Hashable {
    case hardware, cpu, memory, gpu, disk, screen, peripheral, battery, network, stress, system, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hardware:  return "硬件信息"
        case .cpu:       return "CPU 工具"
        case .memory:    return "内存工具"
        case .gpu:       return "显卡工具"
        case .disk:      return "磁盘工具"
        case .screen:    return "屏幕工具"
        case .peripheral: return "外设工具"
        case .battery:   return "电池工具"
        case .network:   return "网络工具"
        case .stress:    return "烤机工具"
        case .system:    return "系统工具"
        case .other:     return "其他工具"
        }
    }

    var icon: String {
        switch self {
        case .hardware:  return "desktopcomputer"
        case .cpu:       return "cpu"
        case .memory:    return "memorychip"
        case .gpu:       return "rectangle.3.group"
        case .disk:      return "externaldrive"
        case .screen:    return "display"
        case .peripheral: return "keyboard"
        case .battery:   return "battery.100percent"
        case .network:   return "network"
        case .stress:    return "flame"
        case .system:    return "gearshape.2"
        case .other:     return "shippingbox"
        }
    }

    /// 该分类一句话介绍，显示在分类标题下方。
    var subtitle: String {
        switch self {
        case .hardware:  return "整机概览与规格核对"
        case .cpu:       return "识别、跑分与压力测试"
        case .memory:    return "容量、占用与带宽"
        case .gpu:       return "规格、跑分与烤机"
        case .disk:      return "健康度、容量与测速"
        case .screen:    return "坏点、漏光与色彩"
        case .peripheral: return "键盘、鼠标与外设"
        case .battery:   return "健康度与电源状态"
        case .network:   return "接口、地址与连通性"
        case .stress:    return "CPU / GPU 满载验证"
        case .system:    return "系统、登录项与应用"
        case .other:     return "外部工具与社区入口"
        }
    }
}

// MARK: - 工具动作

enum ToolAction: Hashable {
    case hardwareOverview
    case systemInfo
    case sensorMonitor
    case hardwareReport
    case cpuInfo
    case cpuBenchmark
    case cpuStress
    case processList
    case memoryInfo
    case memoryBandwidth
    case gpuInfo
    case gpuBenchmark
    case gpuStress
    case diskOverview
    case diskSpeed
    case storageSpace
    case screenDeadPixel
    case screenBacklight
    case screenGray
    case screenColor
    case screenInfo
    case keyboardTest
    case mouseTest
    case usbDevices
    case batteryHealth
    case powerInfo
    case networkOverview
    case networkTest
    case dualStress
    case launchItems
    case appList
    case externalTools
    case about
    case openURL(String)
}

// MARK: - 工具条目

struct ToolItem: Identifiable, Hashable {
    let id: String
    let name: String
    let icon: String
    let tint: Color
    let summary: String
    let detail: String
    let action: ToolAction

    init(id: String, name: String, icon: String, tint: Color, summary: String, detail: String, action: ToolAction) {
        self.id = id
        self.name = name
        self.icon = icon
        self.tint = tint
        self.summary = summary
        self.detail = detail
        self.action = action
    }
}

struct ToolSection: Identifiable {
    let category: ToolCategory
    let tools: [ToolItem]
    var id: String { category.rawValue }
}

// MARK: - 目录

enum ToolCatalog {

    static let sections: [ToolSection] = [
        ToolSection(category: .hardware, tools: hardwareTools),
        ToolSection(category: .cpu, tools: cpuTools),
        ToolSection(category: .memory, tools: memoryTools),
        ToolSection(category: .gpu, tools: gpuTools),
        ToolSection(category: .disk, tools: diskTools),
        ToolSection(category: .screen, tools: screenTools),
        ToolSection(category: .peripheral, tools: peripheralTools),
        ToolSection(category: .battery, tools: batteryTools),
        ToolSection(category: .network, tools: networkTools),
        ToolSection(category: .stress, tools: stressTools),
        ToolSection(category: .system, tools: systemTools),
        ToolSection(category: .other, tools: otherTools)
    ]

    static let allTools: [ToolItem] = sections.flatMap(\.tools)

    static func tools(in category: ToolCategory) -> [ToolItem] {
        sections.first { $0.category == category }?.tools ?? []
    }

    static func tool(id: String) -> ToolItem? {
        allTools.first { $0.id == id }
    }

    static func search(_ query: String) -> [ToolItem] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !keyword.isEmpty else { return [] }
        return allTools.filter {
            $0.name.lowercased().contains(keyword)
            || $0.summary.lowercased().contains(keyword)
            || $0.detail.lowercased().contains(keyword)
        }
    }

    // MARK: 硬件信息

    private static let hardwareTools: [ToolItem] = [
        ToolItem(id: "hardware.overview", name: "硬件概览", icon: "desktopcomputer", tint: .blue,
                 summary: "整机配置一屏看全",
                 detail: "读取 CPU、内存、显卡、磁盘与系统版本，装机验机第一步。数据来自 sysctl、IOKit 与 system_profiler，无需任何权限。",
                 action: .hardwareOverview),
        ToolItem(id: "hardware.system", name: "系统信息", icon: "gearshape", tint: .indigo,
                 summary: "系统版本与内核",
                 detail: "查看 macOS 版本、内核版本、机型标识、启动盘与运行时长，对应 Windows 的「系统属性」。",
                 action: .systemInfo),
        ToolItem(id: "hardware.sensor", name: "传感器监控", icon: "thermometer.medium", tint: .orange,
                 summary: "CPU / SSD / 电池温度",
                 detail: "通过 IOHID 读取 Apple Silicon 传感器，实时展示 CPU 各 die、NAND 闪存与电池温度，对应 HWiNFO / Core Temp 的温度面板。",
                 action: .sensorMonitor),
        ToolItem(id: "hardware.report", name: "硬件报告", icon: "doc.text", tint: .teal,
                 summary: "导出配置清单",
                 detail: "把整机配置整理成 Markdown 报告并保存到本地，发帖求助、二手交易时可直接贴出。",
                 action: .hardwareReport),
        ToolItem(id: "hardware.ladder", name: "硬件天梯图", icon: "chart.bar.xaxis", tint: .purple,
                 summary: "CPU / GPU 性能排位",
                 detail: "打开网页版硬件天梯图，横向对比芯片性能排位。需要联网。",
                 action: .openURL("https://www.tubagongju.cn/tools.html"))
    ]

    // MARK: CPU

    private static let cpuTools: [ToolItem] = [
        ToolItem(id: "cpu.info", name: "CPU 详情", icon: "cpu", tint: .blue,
                 summary: "型号、核心、频率与缓存",
                 detail: "读取芯片型号、性能核 / 能效核数量、逻辑线程、缓存与架构信息，对应 CPU-Z 的处理器信息页。",
                 action: .cpuInfo),
        ToolItem(id: "cpu.benchmark", name: "CPU 跑分", icon: "speedometer", tint: .green,
                 summary: "单核 / 多核计算基准",
                 detail: "用固定工作量的质数计算分别测单核与多核吞吐，结果与历史最高分对比，可替代 wPrime / Fritz Chess。",
                 action: .cpuBenchmark),
        ToolItem(id: "cpu.stress", name: "CPU 烤机", icon: "flame", tint: .red,
                 summary: "多线程满载压测",
                 detail: "启动与逻辑核心数量一致的满载线程做浮点运算，实时显示温度与耗时，对应 Prime95 一键烤机。",
                 action: .cpuStress),
        ToolItem(id: "cpu.process", name: "进程排行", icon: "list.bullet.rectangle", tint: .gray,
                 summary: "按 CPU / 内存排序",
                 detail: "读取系统进程列表，按 CPU 或内存占用排序，快速找出偷跑资源的进程。",
                 action: .processList),
        ToolItem(id: "cpu.ladder", name: "CPU 天梯图", icon: "chart.line.uptrend.xyaxis", tint: .purple,
                 summary: "性能排位速查",
                 detail: "打开网页版 CPU 天梯图，对比不同芯片的性能位置。需要联网。",
                 action: .openURL("https://www.tubagongju.cn/tools.html"))
    ]

    // MARK: 内存

    private static let memoryTools: [ToolItem] = [
        ToolItem(id: "memory.info", name: "内存详情", icon: "memorychip", tint: .mint,
                 summary: "容量、类型与实时占用",
                 detail: "展示统一内存容量、类型、制造厂商，以及活跃 / 联动 / 压缩 / 交换内存的实时压力分布。",
                 action: .memoryInfo),
        ToolItem(id: "memory.bandwidth", name: "内存带宽", icon: "arrow.left.arrow.right", tint: .cyan,
                 summary: "读写速度实测",
                 detail: "分配一块内存做连续读写与拷贝，测出本机内存的实测带宽，对应 AIDA64 的缓存与内存测试。",
                 action: .memoryBandwidth)
    ]

    // MARK: 显卡

    private static let gpuTools: [ToolItem] = [
        ToolItem(id: "gpu.info", name: "GPU 详情", icon: "rectangle.3.group", tint: .blue,
                 summary: "Metal 规格与显示器",
                 detail: "读取 GPU 名称、Metal 支持版本、统一内存与已连接显示器，对应 GPU-Z 的信息页。",
                 action: .gpuInfo),
        ToolItem(id: "gpu.benchmark", name: "GPU 跑分", icon: "speedometer", tint: .green,
                 summary: "Metal 浮点吞吐",
                 detail: "用 Metal compute 内核跑固定工作量的浮点运算，估算 GFLOPS 并与上次结果对比。",
                 action: .gpuBenchmark),
        ToolItem(id: "gpu.stress", name: "GPU 烤机", icon: "flame", tint: .red,
                 summary: "Metal 持续满载",
                 detail: "持续提交高负载 compute 任务把 GPU 拉满，观察温度变化与降频表现，对应 FurMark 甜甜圈。",
                 action: .gpuStress)
    ]

    // MARK: 磁盘

    private static let diskTools: [ToolItem] = [
        ToolItem(id: "disk.overview", name: "磁盘概览", icon: "externaldrive", tint: .indigo,
                 summary: "容量、文件系统与 SMART",
                 detail: "列出所有卷的容量、可用空间、文件系统、挂载点与 SMART 状态，对应 CrystalDiskInfo。",
                 action: .diskOverview),
        ToolItem(id: "disk.speed", name: "磁盘测速", icon: "gauge.with.dots.needle.50percent", tint: .green,
                 summary: "顺序 / 4K 随机读写",
                 detail: "在临时目录写入测试文件，测顺序与 4K 随机读写速度，测完自动删除，不占用你的磁盘。",
                 action: .diskSpeed),
        ToolItem(id: "disk.space", name: "存储空间", icon: "chart.pie", tint: .orange,
                 summary: "各卷使用率",
                 detail: "图形化展示各卷已用 / 可用比例，快速判断哪个盘快满了。",
                 action: .storageSpace)
    ]

    // MARK: 屏幕

    private static let screenTools: [ToolItem] = [
        ToolItem(id: "screen.deadpixel", name: "坏点检测", icon: "circle.lefthalf.filled", tint: .red,
                 summary: "纯色轮播找亮点暗点",
                 detail: "全屏循环白、红、绿、蓝、黑纯色，逐块排查亮点、暗点与彩点。点击屏幕或按空格切换颜色，Esc 退出。",
                 action: .screenDeadPixel),
        ToolItem(id: "screen.backlight", name: "漏光检测", icon: "moon.fill", tint: .black,
                 summary: "黑场漏光检查",
                 detail: "全屏纯黑画面，建议关灯并把亮度拉满，观察屏幕四边漏光与云斑。",
                 action: .screenBacklight),
        ToolItem(id: "screen.gray", name: "灰阶测试", icon: "circle.grid.3x3", tint: .gray,
                 summary: "0–255 灰阶过渡",
                 detail: "展示灰阶渐变与色阶块，检查屏幕灰阶过渡是否断层、暗部是否并阶。",
                 action: .screenGray),
        ToolItem(id: "screen.color", name: "色彩测试", icon: "paintpalette", tint: .pink,
                 summary: "色块与渐变",
                 detail: "展示高饱和色块与 RGB 渐变，检查偏色、色带与可视角度。",
                 action: .screenColor),
        ToolItem(id: "screen.info", name: "屏幕信息", icon: "display", tint: .blue,
                 summary: "分辨率与刷新率",
                 detail: "读取每块显示器的逻辑分辨率、物理像素、缩放倍率与刷新率。",
                 action: .screenInfo)
    ]

    // MARK: 外设

    private static let peripheralTools: [ToolItem] = [
        ToolItem(id: "peripheral.keyboard", name: "键盘测试", icon: "keyboard", tint: .blue,
                 summary: "逐键高亮检测失灵",
                 detail: "在键盘图上按下即高亮，检查按键失灵、串键与卡键。外接键盘同样可用。",
                 action: .keyboardTest),
        ToolItem(id: "peripheral.mouse", name: "鼠标测试", icon: "computermouse", tint: .indigo,
                 summary: "点击、双击与滚轮",
                 detail: "检测左右键、双击间隔、滚轮方向与指针轨迹，排查连点与断连。",
                 action: .mouseTest),
        ToolItem(id: "peripheral.usb", name: "USB 设备", icon: "cable.connector", tint: .teal,
                 summary: "外接设备清单",
                 detail: "列出当前连接的 USB / Thunderbolt 设备名称、厂商与速率。",
                 action: .usbDevices)
    ]

    // MARK: 电池

    private static let batteryTools: [ToolItem] = [
        ToolItem(id: "battery.health", name: "电池健康", icon: "battery.100percent", tint: .green,
                 summary: "循环次数与容量",
                 detail: "读取设计容量、当前最大容量、循环次数与健康度百分比，判断电池是否该换了。",
                 action: .batteryHealth),
        ToolItem(id: "battery.power", name: "电源信息", icon: "powerplug", tint: .orange,
                 summary: "供电与省电设置",
                 detail: "展示当前供电来源、充电状态、剩余时间与全部电源管理参数（pmset）。",
                 action: .powerInfo)
    ]

    // MARK: 网络

    private static let networkTools: [ToolItem] = [
        ToolItem(id: "network.overview", name: "网络概览", icon: "network", tint: .blue,
                 summary: "接口、IP 与网关",
                 detail: "列出所有网络接口、IP 地址、网关与 DNS，对应 Windows 的 ipconfig 全量输出。",
                 action: .networkOverview),
        ToolItem(id: "network.test", name: "连通性测试", icon: "antenna.radiowaves.left.and.right", tint: .green,
                 summary: "DNS 与握手耗时",
                 detail: "对常用节点做 DNS 解析与 TCP 握手计时，判断是 DNS 慢、线路丢包还是完全不通。",
                 action: .networkTest)
    ]

    // MARK: 烤机

    private static let stressTools: [ToolItem] = [
        ToolItem(id: "stress.cpu", name: "单烤 CPU", icon: "flame", tint: .red,
                 summary: "多线程满载",
                 detail: "全核满载做浮点运算，实时显示温度与运行时间，验证散热与稳定性。",
                 action: .cpuStress),
        ToolItem(id: "stress.gpu", name: "单烤 GPU", icon: "flame.fill", tint: .orange,
                 summary: "Metal 满载",
                 detail: "持续提交 compute 任务把 GPU 拉满，观察温度与是否掉帧。",
                 action: .gpuStress),
        ToolItem(id: "stress.dual", name: "双烤整机", icon: "flame.circle", tint: .purple,
                 summary: "CPU + GPU 同时满载",
                 detail: "同时压 CPU 与 GPU，模拟最恶劣工况，考验散热与供电上限，对应 AIDA64 双烤。",
                 action: .dualStress)
    ]

    // MARK: 系统

    private static let systemTools: [ToolItem] = [
        ToolItem(id: "system.info", name: "系统信息", icon: "gearshape", tint: .indigo,
                 summary: "版本、机型与运行时长",
                 detail: "查看 macOS 版本、内核、机型标识、序列号与开机时长。",
                 action: .systemInfo),
        ToolItem(id: "system.launch", name: "登录项", icon: "arrow.clockwise.circle", tint: .orange,
                 summary: "开机自启清单",
                 detail: "列出用户登录项与后台服务，排查开机变慢、后台偷跑的来源。",
                 action: .launchItems),
        ToolItem(id: "system.apps", name: "应用列表", icon: "square.grid.2x2", tint: .teal,
                 summary: "已装应用一览",
                 detail: "扫描 /Applications 中的全部应用，显示名称、版本与占用体积。",
                 action: .appList)
    ]

    // MARK: 其他

    private static let otherTools: [ToolItem] = [
        ToolItem(id: "other.external", name: "外部工具", icon: "shippingbox", tint: .brown,
                 summary: "放进 Tools 目录即用",
                 detail: "把任意 .app 放进 Tools 目录，这里会自动扫描并支持一键启动，沿用原版「绿色免安装」的外挂工具机制。",
                 action: .externalTools),
        ToolItem(id: "other.about", name: "关于本工具", icon: "info.circle", tint: .gray,
                 summary: "版本、致谢与免责声明",
                 detail: "查看版本信息、能力边界与致谢名单。",
                 action: .about)
    ]
}
