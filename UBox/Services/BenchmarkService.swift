//
//  BenchmarkService.swift
//  UBox
//
//  CPU 基准 / 内存带宽 / 磁盘测速，对应 Windows 版的 wPrime、AIDA64 缓存测试、CrystalDiskMark。
//

import Foundation
import Darwin

// MARK: - 质数计算（CPU 基准与烤机共用）

enum PrimeWorker {

    /// 统计 1...limit 内素数个数；可用于单核基准，也可被多线程分块调用。
    @inline(never)
    static func countPrimes(from lower: Int, to upper: Int) -> Int {
        guard lower <= upper else { return 0 }
        var count = 0
        var n = max(lower, 2)
        while n <= upper {
            if isPrime(n) { count += 1 }
            n += 1
        }
        return count
    }

    @inline(never)
    private static func isPrime(_ value: Int) -> Bool {
        if value < 2 { return false }
        if value < 4 { return true }
        if value % 2 == 0 { return false }
        var divisor = 3
        while divisor * divisor <= value {
            if value % divisor == 0 { return false }
            divisor += 2
        }
        return true
    }
}

struct CPUBenchMarkResult {
    var singleSeconds: Double = 0
    var multiSeconds: Double = 0
    var limit: Int = 0
    var threads: Int = 0
    var singleScore: Double { singleSeconds > 0 ? Double(limit) / singleSeconds / 1_000_000 : 0 }
    var multiScore: Double { multiSeconds > 0 ? Double(limit) / multiSeconds / 1_000_000 : 0 }
    var acceleration: Double { multiSeconds > 0 ? singleSeconds / multiSeconds : 0 }
}

enum CPUBenchmark {

    /// 单核 + 多核质数计算，结果单位：百万个数/秒。
    static func run(limit: Int = 3_000_000,
                    threads: Int = ProcessInfo.processInfo.activeProcessorCount) async -> CPUBenchMarkResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var result = CPUBenchMarkResult(limit: limit, threads: threads)

                let singleStart = DispatchTime.now().uptimeNanoseconds
                _ = PrimeWorker.countPrimes(from: 2, to: limit)
                result.singleSeconds = Double(DispatchTime.now().uptimeNanoseconds - singleStart) / 1e9

                let chunk = (limit - 2) / threads + 1
                let multiStart = DispatchTime.now().uptimeNanoseconds
                DispatchQueue.concurrentPerform(iterations: threads) { index in
                    let lower = 2 + index * chunk
                    let upper = min(limit, lower + chunk - 1)
                    _ = PrimeWorker.countPrimes(from: lower, to: upper)
                }
                result.multiSeconds = Double(DispatchTime.now().uptimeNanoseconds - multiStart) / 1e9

                continuation.resume(returning: result)
            }
        }
    }
}

// MARK: - 内存带宽

struct MemoryBandwidthResult {
    var copyGBps: Double = 0
    var writeGBps: Double = 0
    var sizeBytes: Int = 0
}

enum MemoryBenchmark {

    static func run(sizeMB: Int = 256) async -> MemoryBandwidthResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let bytes = sizeMB * 1_000_000
                guard let a = malloc(bytes), let b = malloc(bytes) else {
                    continuation.resume(returning: MemoryBandwidthResult())
                    return
                }
                defer { free(a); free(b) }

                memset(a, 0x5A, bytes)
                memset(b, 0x3C, bytes)

                var result = MemoryBandwidthResult(sizeBytes: bytes)

                let copyStart = DispatchTime.now().uptimeNanoseconds
                memcpy(a, b, bytes)
                let copySeconds = Double(DispatchTime.now().uptimeNanoseconds - copyStart) / 1e9
                result.copyGBps = copySeconds > 0 ? Double(bytes) / copySeconds / 1e9 : 0

                let writeStart = DispatchTime.now().uptimeNanoseconds
                memset(a, 0xA5, bytes)
                let writeSeconds = Double(DispatchTime.now().uptimeNanoseconds - writeStart) / 1e9
                result.writeGBps = writeSeconds > 0 ? Double(bytes) / writeSeconds / 1e9 : 0

                continuation.resume(returning: result)
            }
        }
    }
}

// MARK: - 磁盘测速

struct DiskSpeedResult {
    var sequentialWriteMBs: Double = 0
    var sequentialReadMBs: Double = 0
    var randomWriteMBs: Double = 0
    var randomReadMBs: Double = 0
    var sequentialBytes: Int = 0
    var randomOps: Int = 0
    var location: String = ""
}

enum DiskBenchmark {

    /// 顺序 + 4K 随机读写。会向临时目录写入测试文件，测完删除。
    /// - Parameters:
    ///   - sizeMB: 顺序测试文件大小（默认 512MB）
    ///   - progress: 进度回调（阶段, 0...1），主线程回调
    static func run(sizeMB: Int = 512,
                    progress: @escaping (String, Double) -> Void) async -> DiskSpeedResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let fm = FileManager.default
                let directory = fm.temporaryDirectory
                let path = directory.appendingPathComponent("UBoxDiskTest.bin").path
                fm.createFile(atPath: path, contents: nil)
                guard let file = FileHandle(forWritingAtPath: path) else {
                    continuation.resume(returning: DiskSpeedResult())
                    return
                }

                var result = DiskSpeedResult(location: directory.path)
                let totalBytes = sizeMB * 1_000_000
                let blockSize = 1_000_000

                guard let buffer = malloc(blockSize) else {
                    continuation.resume(returning: result)
                    return
                }
                defer { free(buffer) }
                memset(buffer, 0x7E, blockSize)

                // 顺序写
                let writeStart = DispatchTime.now().uptimeNanoseconds
                var written = 0
                while written < totalBytes {
                    let chunk: Int = min(blockSize, totalBytes - written)
                    file.write(Data(bytes: buffer, count: chunk))
                    written += chunk
                    let fraction = Double(written) / Double(totalBytes) * 0.25
                    DispatchQueue.main.async { progress("顺序写入", fraction) }
                }
                let writeSeconds = Double(DispatchTime.now().uptimeNanoseconds - writeStart) / 1e9
                result.sequentialBytes = totalBytes
                result.sequentialWriteMBs = writeSeconds > 0 ? Double(totalBytes) / writeSeconds / 1_000_000 : 0
                file.synchronizeFile()
                try? file.close()

                // 顺序读（绕过页缓存）
                guard let reader = FileHandle(forUpdatingAtPath: path) else {
                    try? fm.removeItem(atPath: path)
                    continuation.resume(returning: result)
                    return
                }
                _ = fcntl(reader.fileDescriptor, F_NOCACHE, 1)
                let readStart = DispatchTime.now().uptimeNanoseconds
                var readTotal = 0
                while readTotal < totalBytes {
                    let data = reader.readData(ofLength: blockSize)
                    if data.isEmpty { break }
                    readTotal += data.count
                    let fraction = 0.25 + Double(readTotal) / Double(totalBytes) * 0.25
                    DispatchQueue.main.async { progress("顺序读取", fraction) }
                }
                let readSeconds = Double(DispatchTime.now().uptimeNanoseconds - readStart) / 1e9
                result.sequentialReadMBs = readSeconds > 0 ? Double(readTotal) / readSeconds / 1_000_000 : 0

                // 4K 随机
                let randomOps = 2_000
                let randomBlock = 4096
                guard let smallBuffer = malloc(randomBlock) else {
                    try? reader.close()
                    try? fm.removeItem(atPath: path)
                    continuation.resume(returning: result)
                    return
                }
                defer { free(smallBuffer) }
                memset(smallBuffer, 0x11, randomBlock)
                let fileSize = max(totalBytes, randomBlock * randomOps)

                let randomWriteStart = DispatchTime.now().uptimeNanoseconds
                for i in 0..<randomOps {
                    let offset = Int(arc4random_uniform(UInt32(max(fileSize - randomBlock, 1))))
                    reader.seek(toFileOffset: UInt64(offset))
                    reader.write(Data(bytes: smallBuffer, count: randomBlock))
                    if i % 200 == 0 {
                        DispatchQueue.main.async { progress("4K 随机写入", 0.5 + Double(i) / Double(randomOps) * 0.25) }
                    }
                }
                let randomWriteSeconds = Double(DispatchTime.now().uptimeNanoseconds - randomWriteStart) / 1e9
                result.randomWriteMBs = randomWriteSeconds > 0
                    ? Double(randomOps * randomBlock) / randomWriteSeconds / 1_000_000 : 0
                result.randomOps = randomOps

                let randomReadStart = DispatchTime.now().uptimeNanoseconds
                for i in 0..<randomOps {
                    let offset = Int(arc4random_uniform(UInt32(max(fileSize - randomBlock, 1))))
                    reader.seek(toFileOffset: UInt64(offset))
                    _ = reader.readData(ofLength: randomBlock)
                    if i % 200 == 0 {
                        DispatchQueue.main.async { progress("4K 随机读取", 0.75 + Double(i) / Double(randomOps) * 0.25) }
                    }
                }
                let randomReadSeconds = Double(DispatchTime.now().uptimeNanoseconds - randomReadStart) / 1e9
                result.randomReadMBs = randomReadSeconds > 0
                    ? Double(randomOps * randomBlock) / randomReadSeconds / 1_000_000 : 0

                try? reader.close()
                try? fm.removeItem(atPath: path)
                DispatchQueue.main.async { progress("完成", 1.0) }
                continuation.resume(returning: result)
            }
        }
    }
}

// MARK: - CPU 烤机

/// 多线程满载压测。holding 期间持续做浮点/整数运算，不占用额外内存。
final class CPUStressor {
    private let queue = DispatchQueue(label: "cn.iameng.tuba.stress", attributes: .concurrent)
    private var cancelled = false
    private let lock = NSLock()

    func start(threads: Int = ProcessInfo.processInfo.activeProcessorCount) {
        lock.lock()
        cancelled = false
        lock.unlock()

        for _ in 0..<threads {
            queue.async { [weak self] in
                guard let self else { return }
                var value = 1.000001
                var index: Int64 = 0
                while true {
                    self.lock.lock()
                    let stop = self.cancelled
                    self.lock.unlock()
                    if stop { return }
                    // 混合浮点与整数运算，制造稳定负载
                    for _ in 0..<20_000 {
                        value = value * 1.0000001 + 0.0000001
                        if value > 2 { value = 1.000001 }
                        index &+= 1
                        index = index % 1_000_003
                    }
                }
            }
        }
    }

    func stop() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }
}
