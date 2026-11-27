//
//  Shell.swift
//  UBox
//
//  命令行封装：所有系统数据读取统一走这里，避免散落的 Process 代码。
//

import Foundation

enum Shell {

    /// 同步执行一条 shell 命令，返回标准输出（失败时返回空串）。
    static func runSync(_ command: String, timeout: TimeInterval = 30) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-c", command]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
        } catch {
            return ""
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    /// 异步执行，不阻塞主线程。
    static func run(_ command: String, timeout: TimeInterval = 30) async -> String {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: runSync(command, timeout: timeout))
            }
        }
    }
}

/// 从命令行文本里按正则取第一个捕获组。
func firstMatch(_ pattern: String, in text: String) -> String? {
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
    let range = NSRange(text.startIndex..<text.endIndex, in: text)
    guard let match = regex.firstMatch(in: text, range: range), match.numberOfRanges > 1,
          let r = Range(match.range(at: 1), in: text) else { return nil }
    return String(text[r])
}

/// 从命令行文本里取指定 key 的数值（兼容 `"Key" = 12` 与 `"Key"=12`）。
func matchInt(_ key: String, in text: String) -> Int? {
    firstMatch("\"\(key)\"\\s*=\\s*(-?\\d+)", in: text).flatMap(Int.init)
}
