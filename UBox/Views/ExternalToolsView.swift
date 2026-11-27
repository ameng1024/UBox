//
//  ExternalToolsView.swift / AboutView.swift
//  UBox
//

import SwiftUI
import AppKit

struct ExternalToolsView: View {
    @State private var tools: [ExternalTool] = []
    @State private var directory = ExternalToolsStore.directory

    var body: some View {
        ToolPage(title: "外部工具",
                 subtitle: "沿用原版「放进 tools 目录即可用」的机制，Mac 上对应 .app") {
            InfoCard(title: "工具目录") {
                HStack(spacing: 8) {
                    Image(systemName: "folder").foregroundStyle(.brown)
                    Text(directory.path)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .lineLimit(2)
                    Spacer()
                    Button("打开目录") { ExternalToolsStore.revealDirectory() }
                        .buttonStyle(SecondaryButtonStyle())
                    Button("选择目录") {
                        let panel = NSOpenPanel()
                        panel.canChooseDirectories = true
                        panel.canChooseFiles = false
                        if panel.runModal() == .OK, let url = panel.url {
                            ExternalToolsStore.setDirectory(url)
                            directory = ExternalToolsStore.directory
                            refresh()
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    Button("刷新") { refresh() }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }

            if tools.isEmpty {
                NoticeBar(text: "目录里还没有 .app。把下载好的工具类 App 拖进上面的目录，点「刷新」即可出现在下方，双击启动。")
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 200), spacing: 12)], spacing: 12) {
                    ForEach(tools) { tool in
                        Button {
                            ExternalToolsStore.launch(tool)
                        } label: {
                            HStack(spacing: 9) {
                                if let icon = tool.icon {
                                    Image(nsImage: icon).resizable().frame(width: 30, height: 30)
                                } else {
                                    Image(systemName: "app.dashed").font(.system(size: 22)).foregroundStyle(.secondary)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tool.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                                    Text(tool.version.isEmpty ? "外部应用" : "v\(tool.version)")
                                        .font(.system(size: 10)).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color(nsColor: .controlBackgroundColor))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            NoticeBar(text: "外部工具从独立进程启动，不受本工具箱限制；请只放入可信来源的应用。首次启动可能被 Gatekeeper 拦截，需在「系统设置 → 隐私与安全性」中放行。")
        }
        .onAppear { refresh() }
    }

    private func refresh() {
        ExternalToolsStore.ensureDirectory()
        tools = ExternalToolsStore.scan()
    }
}

struct AboutView: View {
    var body: some View {
        ToolPage(title: "关于本工具", subtitle: "版本、能力边界与致谢") {
            HStack(spacing: 14) {
                ToolIconView(icon: "square.grid.2x2.fill", tint: DS.accent, size: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text("UBox · Mac 原生版").font(.system(size: 17, weight: .bold))
                    Text("版本 \(AppInfo.version) · 完全免费 · 无广告 · 无捆绑")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
            }

            InfoCard(title: "这是什么") {
                Text("把「一个入口 + 一份分类目录 + 中文说明」的体验带到 macOS。所有检测能力均为原生实现，不依赖任何第三方二进制，解压即用。")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            InfoCard(title: "能力边界") {
                VStack(alignment: .leading, spacing: 6) {
                    boundaryRow("温度与传感器", "通过 IOHID 读取 Apple Silicon 传感器，无需 root；不支持风扇转速（无风扇机型或需 SMC 私有接口）")
                    boundaryRow("CPU 频率 / 功耗", "Apple 不提供公开的实时频率与功耗接口，需 powermetrics（root），本工具不内置提权")
                    boundaryRow("内存 SPD / 颗粒", "Apple Silicon 统一内存无插槽概念，读不到颗粒厂商与 XMP")
                    boundaryRow("SMART 细节", "内置 SSD 仅提供整体 SMART 状态，不支持通电次数与写入量")
                    boundaryRow("Windows 专属工具", "DDU、DirectX 修复、运行库安装等不适用于 macOS，未做移植")
                }
            }

            InfoCard(title: "致谢") {
                Text("温度读取方案参考 macmon / Stats 的公开实现。检测数据全部来自 macOS 系统能力。")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            NoticeBar(text: "本软件完全免费，禁止任何形式的倒卖与捆绑分发。检测结果仅供参考，硬件问题请以官方诊断为准。",
                      kind: .warning)
        }
    }

    private func boundaryRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12, weight: .semibold))
            Text(detail).font(.system(size: 11)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
