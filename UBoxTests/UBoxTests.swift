//
//  UBoxTests.swift
//  UBoxTests
//
//  核心采集 / 基准能力的最小验证：确认各项系统接口在本机能读到数据。
//

import Testing
import Foundation
@testable import UBox

struct UBoxTests {

    @Test func 硬件快照包含关键字段() async throws {
        let snapshot = await HardwareCollector.collect()
        #expect(!snapshot.chip.isEmpty, "应能读到芯片型号")
        #expect(snapshot.memoryBytes > 0, "应能读到内存容量")
        #expect(snapshot.totalCores > 0, "应能读到核心数")
        #expect(!snapshot.osVersion.isEmpty, "应能读到系统版本")
        #expect(!snapshot.volumes.isEmpty, "应能读到至少一个卷")
    }

    @Test func 传感器能读到CPU温度() async throws {
        let summary = SensorService.shared.summary()
        #expect(summary.readings.count > 10, "应能枚举到温度传感器")
        #expect(summary.cpu != nil, "应能读到 CPU die 温度")
        if let cpu = summary.cpu {
            #expect(cpu > 5 && cpu < 120, "温度应在合理区间")
        }
    }

    @Test func CPU基准可完成并返回耗时() async throws {
        let result = await CPUBenchmark.run(limit: 200_000, threads: 4)
        #expect(result.singleSeconds > 0)
        #expect(result.multiSeconds > 0)
        #expect(result.singleScore > 0)
        #expect(result.limit == 200_000)
    }

    @Test func 内存带宽可测出数值() async throws {
        let result = await MemoryBenchmark.run(sizeMB: 64)
        #expect(result.copyGBps > 1, "拷贝带宽应大于 1 GB/s")
        #expect(result.writeGBps > 1, "写入带宽应大于 1 GB/s")
    }

    @Test func 磁盘测速可完成且清理临时文件() async throws {
        let result = await DiskBenchmark.run(sizeMB: 64) { _, _ in }
        #expect(result.sequentialWriteMBs > 0)
        #expect(result.sequentialReadMBs > 0)
        #expect(result.randomReadMBs > 0)

        let leftover = FileManager.default.temporaryDirectory
            .appendingPathComponent("UBoxDiskTest.bin")
        #expect(!FileManager.default.fileExists(atPath: leftover.path), "测试文件应被清理")
    }

    @Test func Metal设备可用() async throws {
        let info = GPUTool.deviceInfo()
        #expect(info.available, "应能拿到 Metal 设备")
        #expect(!info.name.isEmpty)
    }

    @Test func GPU跑分可完成() async throws {
        let result = await GPUTool.benchmark(loops: 20)
        #expect(result.seconds > 0)
        #expect(result.gflops > 0)
    }

    @Test func 电池与网络读取不崩() async throws {
        let battery = await BatteryService.read()
        #expect(battery.present, "笔记应有电池")

        let snapshot = await HardwareCollector.collect()
        let overview = await NetworkService.overview(snapshot: snapshot)
        #expect(!overview.interfaces.isEmpty || !overview.dns.isEmpty, "应能读到网络信息")
    }

    @Test func 外部工具目录可创建() async throws {
        ExternalToolsStore.ensureDirectory()
        #expect(FileManager.default.fileExists(atPath: ExternalToolsStore.directory.path))
        _ = ExternalToolsStore.scan()
    }
}
