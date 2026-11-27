//
//  DesignSystem.swift
//  UBox
//

import SwiftUI

enum DS {
    static let accent = Color(red: 0.05, green: 0.45, blue: 0.86)
    static let cardRadius: CGFloat = 12
    static let pagePadding: CGFloat = 22
}

/// 工具图标：圆角底 + SF Symbol，配色跟随工具。
struct ToolIconView: View {
    let icon: String
    let tint: Color
    var size: CGFloat = 40

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
            .fill(tint.opacity(0.14))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: icon)
                    .font(.system(size: size * 0.46, weight: .medium))
                    .foregroundStyle(tint)
            )
    }
}

/// 主界面工具卡片：单击选中、双击启动。
struct ToolCard: View {
    let tool: ToolItem
    let isSelected: Bool
    let onSelect: () -> Void
    let onLaunch: () -> Void

    @State private var hovering = false

    var body: some View {
        VStack(spacing: 7) {
            ToolIconView(icon: tool.icon, tint: tool.tint, size: 48)
            Text(tool.name)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
            Text(tool.summary)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.horizontal, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: DS.cardRadius, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.cardRadius, style: .continuous)
                .strokeBorder(isSelected ? DS.accent : Color.primary.opacity(hovering ? 0.16 : 0.08),
                              lineWidth: isSelected ? 2 : 1)
        )
        .shadow(color: .black.opacity(hovering ? 0.10 : 0.03), radius: hovering ? 7 : 2, y: hovering ? 4 : 1)
        .scaleEffect(hovering ? 1.02 : 1)
        .animation(.easeOut(duration: 0.16), value: hovering)
        .onHover { hovering = $0 }
        .onTapGesture(count: 2) { onLaunch() }
        .onTapGesture { onSelect() }
        .accessibilityLabel("\(tool.name)，\(tool.summary)")
        .accessibilityHint("单击查看说明，双击启动工具")
    }
}

/// 工具窗口里的通用页面骨架：标题 + 副标题 + 内容。
struct ToolPage<Content: View>: View {
    let title: String
    let subtitle: String
    var trailing: AnyView? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.system(size: 20, weight: .bold))
                    Text(subtitle).font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                if let trailing { trailing }
            }
            .padding(.horizontal, DS.pagePadding)
            .padding(.top, 20)
            .padding(.bottom, 14)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    content()
                }
                .padding(DS.pagePadding)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

/// 分组卡片。
struct InfoCard<Content: View>: View {
    var title: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: DS.cardRadius, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: DS.cardRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }
}

/// 键值行。
struct InfoRow: View {
    let label: String
    let value: String
    var mono: Bool = true
    var valueColor: Color = .primary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(width: 108, alignment: .leading)
            Text(value.isEmpty ? "—" : value)
                .font(.system(size: 12, weight: .medium, design: mono ? .monospaced : .default))
                .foregroundStyle(valueColor)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// 数字指标块。
struct StatTile: View {
    let title: String
    let value: String
    var unit: String = ""
    var tint: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(tint)
                if !unit.isEmpty {
                    Text(unit).font(.system(size: 11)).foregroundStyle(.secondary)
                }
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

/// 占用进度条。
struct MetricBar: View {
    let label: String
    let value: Double        // 0...1
    var text: String
    var tint: Color = DS.accent

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(label).font(.system(size: 12))
                Spacer()
                Text(text).font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(tint)
                        .frame(width: max(2, geo.size.width * min(max(value, 0), 1)))
                }
            }
            .frame(height: 6)
        }
    }
}

/// 说明 / 提醒条。
struct NoticeBar: View {
    enum Kind { case info, warning, danger
        var icon: String {
            switch self {
            case .info: return "info.circle"
            case .warning: return "exclamationmark.triangle"
            case .danger: return "exclamationmark.octagon"
            }
        }
        var color: Color {
            switch self {
            case .info: return DS.accent
            case .warning: return .orange
            case .danger: return .red
            }
        }
    }
    let text: String
    var kind: Kind = .info

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: kind.icon).foregroundStyle(kind.color)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(kind.color.opacity(0.08))
        )
    }
}

/// 主按钮样式。
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(DS.accent.opacity(configuration.isPressed ? 0.75 : 1))
            )
            .foregroundStyle(.white)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.14 : 0.07))
            )
            .foregroundStyle(.primary)
    }
}

// MARK: - 格式化

enum Fmt {
    static func bytes(_ value: Double) -> String {
        let units = ["B", "KB", "MB", "GB", "TB", "PB"]
        var v = max(value, 0)
        var idx = 0
        while v >= 1000, idx < units.count - 1 {
            v /= 1000
            idx += 1
        }
        return String(format: idx >= 3 ? "%.2f %@" : "%.0f %@", v, units[idx])
    }

    static func gb(_ bytes: UInt64) -> String {
        String(format: "%.1f GB", Double(bytes) / 1_000_000_000)
    }

    /// 内存容量按 GiB 显示（16 GB 内存显示为 16，而不是 17.2）
    static func memory(_ bytes: UInt64) -> String {
        let gib = Double(bytes) / 1_073_741_824
        return gib >= 1 ? String(format: "%.0f GB", gib) : String(format: "%.0f MB", Double(bytes) / 1_048_576)
    }

    static func speed(_ bytesPerSecond: Double) -> String {
        bytes(bytesPerSecond) + "/s"
    }

    static func temperature(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}
