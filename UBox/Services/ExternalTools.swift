//
//  ExternalTools.swift
//  UBox
//
//  外部工具目录：沿用原版「把工具放进 tools 目录即可使用」的机制，Mac 上对应 .app。
//

import Foundation
import AppKit

struct ExternalTool: Identifiable, Hashable {
    var id: String { path }
    var name: String
    var version: String
    var path: String
    var icon: NSImage?
}

enum ExternalToolsStore {

    private static let directoryKey = "ExternalToolsDirectory"

    /// 默认目录：~/Library/Application Support/UBox/Tools
    static var directory: URL {
        if let custom = UserDefaults.standard.string(forKey: directoryKey), !custom.isEmpty {
            return URL(fileURLWithPath: custom)
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory())
        return base.appendingPathComponent("UBox/Tools")
    }

    static func ensureDirectory() {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    static func setDirectory(_ url: URL) {
        UserDefaults.standard.set(url.path, forKey: directoryKey)
    }

    /// 扫描目录内的 .app（含一层子目录）。
    static func scan() -> [ExternalTool] {
        ensureDirectory()
        let fm = FileManager.default
        var results: [ExternalTool] = []

        func collect(in root: URL, depth: Int) {
            guard depth <= 1, let items = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return }
            for item in items {
                if item.pathExtension.lowercased() == "app" {
                    results.append(makeTool(at: item))
                } else if (try? item.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
                    collect(in: item, depth: depth + 1)
                }
            }
        }

        collect(in: directory, depth: 0)
        return results.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private static func makeTool(at url: URL) -> ExternalTool {
        let plistPath = url.appendingPathComponent("Contents/Info.plist").path
        var name = url.deletingPathExtension().lastPathComponent
        var version = ""
        if let data = FileManager.default.contents(atPath: plistPath),
           let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
            name = dict["CFBundleDisplayName"] as? String ?? dict["CFBundleName"] as? String ?? name
            version = dict["CFBundleShortVersionString"] as? String ?? ""
        }
        return ExternalTool(name: name, version: version, path: url.path, icon: NSWorkspace.shared.icon(forFile: url.path))
    }

    static func launch(_ tool: ExternalTool) {
        NSWorkspace.shared.open(URL(fileURLWithPath: tool.path))
    }

    static func revealDirectory() {
        NSWorkspace.shared.open(directory)
    }
}
