//
//  ContentView.swift
//  UBox
//
//  主界面：左侧 12 分类 + 右侧工具卡片网格，交互对齐原版「单击看说明、双击启动」。
//

import SwiftUI
import AppKit

struct ContentView: View {
    @State private var selectedCategory: ToolCategory = .hardware
    @State private var selectedTool: ToolItem?
    @State private var query = ""

    @Environment(\.openWindow) private var openWindow

    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var visibleTools: [ToolItem] {
        isSearching ? ToolCatalog.search(query) : ToolCatalog.tools(in: selectedCategory)
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(spacing: 0) {
                header
                Divider()
                grid
                Divider()
                statusBar
            }
        }
        .frame(minWidth: 940, minHeight: 620)
        .background(Color(nsColor: .windowBackgroundColor))
        .task {
            // 调试 / 自动化入口：UBOX_OPEN_TOOL=tool.id 启动时直接打开对应工具窗口
            if let list = ProcessInfo.processInfo.environment["UBOX_OPEN_TOOL"] {
                for toolID in list.split(separator: ",").map(String.init) {
                    if let tool = ToolCatalog.tool(id: toolID) {
                        launch(tool)
                        try? await Task.sleep(nanoseconds: 450_000_000)
                    }
                }
            }
        }
    }

    // MARK: 侧栏

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                ToolIconView(icon: "square.grid.2x2.fill", tint: DS.accent, size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("UBox").font(.system(size: 14, weight: .bold))
                    Text("Mac 原生版").font(.system(size: 10)).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 16)
            .padding(.bottom, 12)

            ScrollView {
                VStack(spacing: 2) {
                    ForEach(ToolCategory.allCases) { category in
                        let isOn = category == selectedCategory && !isSearching
                        Button {
                            selectedCategory = category
                            query = ""
                            selectedTool = ToolCatalog.tools(in: category).first
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: category.icon)
                                    .font(.system(size: 12))
                                    .frame(width: 17)
                                    .foregroundStyle(isOn ? DS.accent : .secondary)
                                Text(category.title)
                                    .font(.system(size: 12, weight: isOn ? .semibold : .regular))
                                Spacer()
                                Text("\(ToolCatalog.tools(in: category).count)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(isOn ? DS.accent.opacity(0.10) : .clear)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(isOn ? DS.accent : .primary)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 12)
            }

            Divider()
            VStack(alignment: .leading, spacing: 3) {
                Text("版本 \(AppInfo.version)").font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
                Text("免费使用 · 禁止售卖").font(.system(size: 9)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .frame(width: 188)
        .background(Color.primary.opacity(0.03))
    }

    // MARK: 顶部

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(isSearching ? "搜索结果" : selectedCategory.title)
                    .font(.system(size: 17, weight: .bold))
                Text(isSearching ? "共 \(visibleTools.count) 个匹配工具" : selectedCategory.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                TextField("搜索工具…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .frame(width: 150)
                if isSearching {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
            )
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
    }

    // MARK: 工具网格

    private var grid: some View {
        ScrollView {
            if visibleTools.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.system(size: 26)).foregroundStyle(.tertiary)
                    Text("没有匹配的工具").font(.system(size: 13)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 320)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 122, maximum: 168), spacing: 12)], spacing: 12) {
                    ForEach(visibleTools) { tool in
                        ToolCard(tool: tool,
                                 isSelected: selectedTool?.id == tool.id,
                                 onSelect: { selectedTool = tool },
                                 onLaunch: { launch(tool) })
                    }
                }
                .padding(18)
            }
        }
    }

    // MARK: 状态栏

    private var statusBar: some View {
        HStack(spacing: 8) {
            Image(systemName: selectedTool == nil ? "hand.point.up.left" : "info.circle.fill")
                .font(.system(size: 11))
                .foregroundStyle(selectedTool == nil ? .secondary : DS.accent)
            Text(selectedTool?.detail ?? "提示：单击选择工具查看说明，双击直接启动工具。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 12)
            Text("\(AppInfo.version) · macOS \(AppInfo.osVersion)")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .frame(minHeight: 34)
        .background(Color.primary.opacity(0.02))
    }

    // MARK: 启动

    private func launch(_ tool: ToolItem) {
        selectedTool = tool
        if let section = ToolCatalog.sections.first(where: { $0.tools.contains { $0.id == tool.id } }),
           section.category != selectedCategory, !isSearching {
            selectedCategory = section.category
        }
        switch tool.action {
        case .openURL(let text):
            if let url = URL(string: text) {
                NSWorkspace.shared.open(url)
            }
        default:
            openWindow(id: "tool", value: tool.id)
        }
    }
}

struct AppInfo {
    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1"
    }
    static var osVersion: String {
        ProcessInfo.processInfo.operatingSystemVersionString
            .replacingOccurrences(of: "Version ", with: "")
            .replacingOccurrences(of: " (Build ", with: " (")
    }
}

#Preview {
    ContentView()
}
