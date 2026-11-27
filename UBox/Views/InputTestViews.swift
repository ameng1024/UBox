//
//  InputTestViews.swift
//  UBox
//
//  键盘测试、鼠标测试、屏幕信息。
//

import SwiftUI
import AppKit

// MARK: - 键盘测试

private struct KeySpec: Identifiable {
    let id: UInt16
    let label: String
    var width: CGFloat = 1
}

struct KeyboardTestView: View {
    @State private var pressed: Set<UInt16> = []
    @State private var visited: Set<UInt16> = []
    @State private var lastKey = "—"
    @State private var monitor: Any?

    private let rows: [[KeySpec]] = [
        [KeySpec(id: 53, label: "esc", width: 1.4),
         KeySpec(id: 122, label: "F1"), KeySpec(id: 120, label: "F2"), KeySpec(id: 99, label: "F3"),
         KeySpec(id: 118, label: "F4"), KeySpec(id: 96, label: "F5"), KeySpec(id: 97, label: "F6"),
         KeySpec(id: 98, label: "F7"), KeySpec(id: 100, label: "F8"), KeySpec(id: 101, label: "F9"),
         KeySpec(id: 109, label: "F10"), KeySpec(id: 103, label: "F11"), KeySpec(id: 111, label: "F12")],
        [KeySpec(id: 50, label: "`"), KeySpec(id: 18, label: "1"), KeySpec(id: 19, label: "2"),
         KeySpec(id: 20, label: "3"), KeySpec(id: 21, label: "4"), KeySpec(id: 23, label: "5"),
         KeySpec(id: 22, label: "6"), KeySpec(id: 26, label: "7"), KeySpec(id: 28, label: "8"),
         KeySpec(id: 25, label: "9"), KeySpec(id: 29, label: "0"), KeySpec(id: 27, label: "-"),
         KeySpec(id: 24, label: "="), KeySpec(id: 51, label: "delete", width: 1.6)],
        [KeySpec(id: 48, label: "tab", width: 1.6), KeySpec(id: 12, label: "q"), KeySpec(id: 13, label: "w"),
         KeySpec(id: 14, label: "e"), KeySpec(id: 15, label: "r"), KeySpec(id: 17, label: "t"),
         KeySpec(id: 16, label: "y"), KeySpec(id: 32, label: "u"), KeySpec(id: 34, label: "i"),
         KeySpec(id: 31, label: "o"), KeySpec(id: 35, label: "p"), KeySpec(id: 33, label: "["),
         KeySpec(id: 30, label: "]"), KeySpec(id: 42, label: "\\", width: 1.2)],
        [KeySpec(id: 57, label: "caps", width: 1.9), KeySpec(id: 0, label: "a"), KeySpec(id: 1, label: "s"),
         KeySpec(id: 2, label: "d"), KeySpec(id: 3, label: "f"), KeySpec(id: 5, label: "g"),
         KeySpec(id: 4, label: "h"), KeySpec(id: 38, label: "j"), KeySpec(id: 40, label: "k"),
         KeySpec(id: 37, label: "l"), KeySpec(id: 41, label: ";"), KeySpec(id: 39, label: "'"),
         KeySpec(id: 36, label: "return", width: 1.9)],
        [KeySpec(id: 56, label: "shift", width: 2.4), KeySpec(id: 6, label: "z"), KeySpec(id: 7, label: "x"),
         KeySpec(id: 8, label: "c"), KeySpec(id: 9, label: "v"), KeySpec(id: 11, label: "b"),
         KeySpec(id: 45, label: "n"), KeySpec(id: 46, label: "m"), KeySpec(id: 43, label: ","),
         KeySpec(id: 47, label: "."), KeySpec(id: 44, label: "/"),
         KeySpec(id: 60, label: "shift", width: 2.4)],
        [KeySpec(id: 63, label: "fn", width: 1.2), KeySpec(id: 59, label: "ctrl", width: 1.3),
         KeySpec(id: 58, label: "opt", width: 1.3), KeySpec(id: 55, label: "cmd", width: 1.5),
         KeySpec(id: 49, label: "space", width: 4.2), KeySpec(id: 54, label: "cmd", width: 1.5),
         KeySpec(id: 61, label: "opt", width: 1.3), KeySpec(id: 123, label: "←"),
         KeySpec(id: 126, label: "↑"), KeySpec(id: 125, label: "↓"), KeySpec(id: 124, label: "→")]
    ]

    private var totalKeys: Int { rows.reduce(0) { $0 + $1.count } }

    var body: some View {
        ToolPage(title: "键盘测试",
                 subtitle: "逐键高亮，检查失灵、串键与卡键",
                 trailing: AnyView(
                    Button("重置") {
                        pressed.removeAll()
                        visited.removeAll()
                        lastKey = "—"
                    }
                    .buttonStyle(SecondaryButtonStyle())
                 )) {
            HStack(spacing: 10) {
                StatTile(title: "已测试", value: "\(visited.count)", unit: "/ \(totalKeys)", tint: .green)
                StatTile(title: "覆盖率", value: String(format: "%.0f", Double(visited.count) / Double(totalKeys) * 100),
                         unit: "%", tint: .blue)
                StatTile(title: "最后按键", value: lastKey, tint: .purple)
            }

            InfoCard {
                VStack(spacing: 4) {
                    ForEach(0..<rows.count, id: \.self) { rowIndex in
                        HStack(spacing: 3) {
                            ForEach(rows[rowIndex]) { key in
                                keyView(key, unitWidth: 34)
                            }
                        }
                    }
                }
                .frame(maxWidth: 700, alignment: .center)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 6)
            }

            NoticeBar(text: "按下过的键会保留浅色标记，方便逐个确认整块键盘都触发过。Fn（地球键）、部分功能键可能被系统接管，属于正常现象。")
        }
        .onAppear {
            NSApp.keyWindow?.makeFirstResponder(nil)
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { event in
                handle(event)
                return nil
            }
        }
        .onDisappear {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }
    }

    private func keyView(_ key: KeySpec, unitWidth: CGFloat) -> some View {
        let isPressed = pressed.contains(key.id)
        let isVisited = visited.contains(key.id)
        return RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(isPressed ? DS.accent : (isVisited ? DS.accent.opacity(0.16) : Color.primary.opacity(0.05)))
            .frame(width: unitWidth * key.width + (key.width - 1) * 3, height: 34)
            .overlay(
                Text(key.label)
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundStyle(isPressed ? .white : (isVisited ? DS.accent : .secondary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(Color.primary.opacity(isPressed ? 0 : 0.08), lineWidth: 1)
            )
    }

    private func handle(_ event: NSEvent) {
        if event.type == .keyDown {
            pressed.insert(event.keyCode)
            visited.insert(event.keyCode)
            lastKey = displayName(for: event)
        } else {
            pressed.remove(event.keyCode)
        }
    }

    private func displayName(for event: NSEvent) -> String {
        if let characters = event.charactersIgnoringModifiers, !characters.isEmpty,
           let scalar = characters.unicodeScalars.first, scalar.value < 128,
           scalar.value >= 32 {
            return characters.uppercased()
        }
        // 特殊键按 keyCode 反查布局
        for row in rows {
            if let key = row.first(where: { $0.id == event.keyCode }) { return key.label }
        }
        return "keyCode \(event.keyCode)"
    }
}

// MARK: - 鼠标测试

struct MouseTestView: View {
    @State private var leftClicks = 0
    @State private var rightClicks = 0
    @State private var doubleClicks = 0
    @State private var scrollDelta = 0.0
    @State private var position = CGPoint.zero
    @State private var pathPoints: [CGPoint] = []
    @State private var monitor: Any?

    var body: some View {
        ToolPage(title: "鼠标测试",
                 subtitle: "点击、双击、滚轮与指针轨迹",
                 trailing: AnyView(
                    Button("清空") {
                        leftClicks = 0
                        rightClicks = 0
                        doubleClicks = 0
                        scrollDelta = 0
                        pathPoints = []
                    }
                    .buttonStyle(SecondaryButtonStyle())
                 )) {
            HStack(spacing: 10) {
                StatTile(title: "左键", value: "\(leftClicks)", unit: "次", tint: .blue)
                StatTile(title: "右键", value: "\(rightClicks)", unit: "次", tint: .orange)
                StatTile(title: "双击", value: "\(doubleClicks)", unit: "次", tint: .purple)
                StatTile(title: "滚轮累计", value: String(format: "%.0f", scrollDelta), tint: .green)
            }

            InfoCard(title: "指针轨迹") {
                Canvas { context, size in
                    guard !pathPoints.isEmpty else { return }
                    var path = Path()
                    path.addLines(pathPoints.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) })
                    context.stroke(path, with: .color(DS.accent.opacity(0.55)), lineWidth: 1.2)
                }
                .frame(height: 220)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(0.03))
                )
                .overlay(
                    Text("在此区域内移动鼠标")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .opacity(pathPoints.isEmpty ? 1 : 0)
                )
            }

            InfoCard(title: "事件") {
                InfoRow(label: "指针位置", value: String(format: "x %.0f, y %.0f", position.x, position.y))
                InfoRow(label: "轨迹点数", value: "\(pathPoints.count)")
            }

            NoticeBar(text: "双击计数基于系统判定的事件 clickCount=2，可用于排查双击失效（例如出现连点但双击不触发）。")
        }
        .onAppear {
            NSApp.keyWindow?.acceptsMouseMovedEvents = true
            monitor = NSEvent.addLocalMonitorForEvents(
                matching: [.mouseMoved, .leftMouseDown, .leftMouseUp, .rightMouseDown,
                           .leftMouseDragged, .rightMouseDragged, .scrollWheel]
            ) { event in
                handle(event)
                return event
            }
        }
        .onDisappear {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }
    }

    private func handle(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            leftClicks += 1
            if event.clickCount == 2 { doubleClicks += 1 }
        case .rightMouseDown:
            rightClicks += 1
        case .scrollWheel:
            scrollDelta += event.scrollingDeltaY
        case .mouseMoved, .leftMouseDragged, .rightMouseDragged:
            if let window = event.window {
                let point = event.locationInWindow
                let size = window.contentView?.bounds.size ?? .zero
                guard size.width > 0, size.height > 0 else { return }
                position = point
                let normalized = CGPoint(x: point.x / size.width,
                                         y: 1 - point.y / size.height)
                if normalized.x >= 0, normalized.x <= 1, normalized.y >= 0, normalized.y <= 1 {
                    pathPoints.append(normalized)
                    if pathPoints.count > 900 { pathPoints.removeFirst(300) }
                }
            }
        default:
            break
        }
    }
}

// MARK: - 屏幕信息

struct ScreenInfoView: View {
    var body: some View {
        ToolPage(title: "屏幕信息", subtitle: "每块显示器的分辨率、缩放与刷新率") {
            ForEach(Array(NSScreen.screens.enumerated()), id: \.offset) { index, screen in
                let backing = screen.convertRectToBacking(screen.frame)
                InfoCard {
                    HStack(spacing: 10) {
                        ToolIconView(icon: "display", tint: .blue, size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(screen.localizedName).font(.system(size: 13, weight: .semibold))
                            Text(index == 0 ? "主显示器" : "扩展显示器")
                                .font(.system(size: 10)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(Int(backing.width)) × \(Int(backing.height))")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                    }
                    InfoRow(label: "逻辑分辨率", value: "\(Int(screen.frame.width)) × \(Int(screen.frame.height)) pt")
                    InfoRow(label: "物理像素", value: "\(Int(backing.width)) × \(Int(backing.height)) px")
                    InfoRow(label: "缩放倍率", value: String(format: "%.2f×", screen.backingScaleFactor))
                    InfoRow(label: "最大刷新率", value: "\(screen.maximumFramesPerSecond) Hz")
                    InfoRow(label: "色彩空间", value: screen.colorSpace?.localizedName ?? "—")
                }
            }

            NoticeBar(text: "ProMotion 机型的实际刷新率会随内容在 24–120Hz 间变化，这里显示的是系统上报的上限。")
        }
    }
}
