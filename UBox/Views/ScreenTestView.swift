//
//  ScreenTestView.swift
//  UBox
//
//  屏幕坏点 / 漏光 / 灰阶 / 色彩测试，全屏纯色方案与原版一致。
//

import SwiftUI
import AppKit

enum ScreenTestMode {
    case deadPixel
    case backlight
    case gray
    case color

    var title: String {
        switch self {
        case .deadPixel: return "坏点检测"
        case .backlight: return "漏光检测"
        case .gray: return "灰阶测试"
        case .color: return "色彩测试"
        }
    }

    var subtitle: String {
        switch self {
        case .deadPixel: return "点击或空格切换颜色，Esc 退出，F 全屏"
        case .backlight: return "关灯后观察四边漏光，点击或空格切换为白色收尾"
        case .gray: return "观察灰阶是否平滑、暗部是否并阶"
        case .color: return "观察是否偏色、色带与可视角度"
        }
    }
}

struct ScreenTestView: View {
    let mode: ScreenTestMode

    @State private var colorIndex = 0
    @State private var showHint = true
    @State private var monitor: Any?
    @State private var hintTask: Task<Void, Never>?

    private let deadPixelColors: [(Color, String)] = [
        (.white, "白色 · 检查暗点"),
        (.red, "红色 · 检查彩点"),
        (.green, "绿色 · 检查彩点"),
        (.blue, "蓝色 · 检查彩点"),
        (.black, "黑色 · 检查亮点")
    ]

    var body: some View {
        ZStack {
            background
            if showHint {
                hint
            }
        }
        .frame(minWidth: 620, minHeight: 420)
        .ignoresSafeArea()
        .onAppear {
            installMonitor()
            configureWindow()
            scheduleHintHide(after: 3)
        }
        .onDisappear {
            removeMonitor()
            hintTask?.cancel()
        }
    }

    // MARK: 内容

    @ViewBuilder
    private var background: some View {
        switch mode {
        case .deadPixel:
            deadPixelColors[colorIndex].0
        case .backlight:
            colorIndex % 2 == 0 ? Color.black : Color.white
        case .gray:
            grayContent
        case .color:
            colorContent
        }
    }

    private var grayContent: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(0..<32, id: \.self) { index in
                    Color(white: Double(index) / 31.0)
                }
            }
            .frame(maxHeight: .infinity)

            LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                .frame(height: 120)

            HStack(spacing: 0) {
                ForEach(0..<11, id: \.self) { index in
                    VStack(spacing: 4) {
                        Color(white: Double(index) / 10.0)
                            .frame(height: 90)
                        Text("\(index * 10)%")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(index >= 5 ? .black : .white)
                    }
                }
            }
        }
        .background(Color.black)
    }

    private var colorContent: some View {
        GeometryReader { geo in
            let band = geo.size.height * 0.14
            let tile = geo.size.height * 0.10
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { index in
                        colorBlock(index: index)
                    }
                }
                .frame(height: max(geo.size.height - band - tile, 120))

                HStack(spacing: 0) {
                    LinearGradient(colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red],
                                   startPoint: .leading, endPoint: .trailing)
                }
                .frame(height: band)

                HStack(spacing: 0) {
                    LinearGradient(colors: [.white, .red], startPoint: .leading, endPoint: .trailing)
                    LinearGradient(colors: [.white, .green], startPoint: .leading, endPoint: .trailing)
                    LinearGradient(colors: [.white, .blue], startPoint: .leading, endPoint: .trailing)
                    LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                }
                .frame(height: tile)
            }
        }
    }

    private func colorBlock(index: Int) -> some View {
        let colors: [Color] = [.red, .green, .blue, .cyan, .purple, .yellow, .white, .black]
        return colors[index % colors.count]
    }

    // MARK: 提示层

    private var hint: some View {
        VStack(spacing: 8) {
            Text(mode.title).font(.system(size: 17, weight: .bold))
            Text(mode.subtitle).font(.system(size: 12)).foregroundStyle(.secondary)
            if mode == .deadPixel {
                Text(deadPixelColors[colorIndex].1)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DS.accent)
            }
            HStack(spacing: 10) {
                Button("全屏") { toggleFullscreen() }
                    .buttonStyle(SecondaryButtonStyle())
                Button("切换") { advance() }
                    .buttonStyle(SecondaryButtonStyle())
                Button("关闭") { NSApp.keyWindow?.performClose(nil) }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.top, 4)
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.ultraThickMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
        )
    }

    // MARK: 事件

    private func installMonitor() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { event in
            if event.type == .keyDown {
                switch event.keyCode {
                case 53:  // Esc
                    NSApp.keyWindow?.performClose(nil)
                    return nil
                case 49:  // 空格
                    advance()
                    return nil
                case 3:   // F
                    toggleFullscreen()
                    return nil
                default:
                    return event
                }
            }
            advance()
            return nil
        }
    }

    private func removeMonitor() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private func advance() {
        withAnimation(.easeInOut(duration: 0.12)) {
            colorIndex = (colorIndex + 1) % 5
        }
        if !showHint {
            withAnimation(.easeOut(duration: 0.2)) { showHint = true }
            scheduleHintHide(after: 1.5)
        }
    }

    private func scheduleHintHide(after seconds: Double) {
        hintTask?.cancel()
        hintTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.4)) { showHint = false }
            }
        }
    }

    /// 隐藏标题栏，让纯色铺满整个窗口，避免标题栏干扰坏点判断。
    private func configureWindow() {
        DispatchQueue.main.async {
            guard let window = NSApp.keyWindow else { return }
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = true
        }
    }

    private func toggleFullscreen() {
        NSApp.keyWindow?.toggleFullScreen(nil)
    }
}
