//
//  UBoxApp.swift
//  UBox
//
//  窗口场景：主窗口 + 每个工具独立的工具窗口。
//

import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldSaveSecureApplicationState(_ app: NSApplication) -> Bool { false }
    func applicationShouldRestoreSecureApplicationState(_ app: NSApplication) -> Bool { false }
}

@main
struct UBoxApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("UBox") {
            ContentView()
        }
        .defaultSize(width: 1020, height: 700)
        .restorationBehavior(.disabled)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        WindowGroup(id: "tool", for: String.self) { $toolID in
            if let toolID = toolID, let tool = ToolCatalog.tool(id: toolID) {
                ToolWindowView(tool: tool)
            } else {
                ContentUnavailableView("工具未找到", systemImage: "questionmark.folder")
            }
        }
        .defaultSize(width: 840, height: 640)
        .restorationBehavior(.disabled)
    }
}
