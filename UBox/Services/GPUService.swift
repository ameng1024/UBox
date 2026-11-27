//
//  GPUService.swift
//  UBox
//
//  Metal 设备信息、GPU 基准与烤机，对应 GPU-Z / 3DMark / FurMark。
//

import Foundation
import Metal

struct GPUDeviceInfo {
    var name = ""
    var isUnifiedMemory = false
    var recommendedWorkingSet: UInt64 = 0
    var maxThreadsPerThreadgroup = 0
    var registryID: UInt64 = 0
    var available: Bool = false
}

struct GPUBenchResult {
    var seconds: Double = 0
    var gflops: Double = 0
    var iterations: Int = 0
}

enum GPUTool {

    private static let shaderSource = """
    #include <metal_stdlib>
    using namespace metal;

    kernel void tube_stress(device float4 *out [[buffer(0)]],
                            constant int &loops [[buffer(1)]],
                            uint gid [[thread_position_in_grid]]) {
        float4 v = float4(float(gid) * 0.001f, float(gid) * 0.002f, 1.0f, 0.5f);
        for (int i = 0; i < loops; ++i) {
            v = v * 1.0000001f + float4(1.0f);
            v = sqrt(v + 1.0f);
        }
        out[gid] = v;
    }
    """

    static func deviceInfo() -> GPUDeviceInfo {
        guard let device = MTLCreateSystemDefaultDevice() else { return GPUDeviceInfo() }
        return GPUDeviceInfo(
            name: device.name,
            isUnifiedMemory: device.hasUnifiedMemory,
            recommendedWorkingSet: device.recommendedMaxWorkingSetSize,
            maxThreadsPerThreadgroup: device.maxThreadsPerThreadgroup.width,
            registryID: device.registryID,
            available: true
        )
    }

    // MARK: 私有工具

    private static func makePipeline(_ device: MTLDevice) -> MTLComputePipelineState? {
        guard let library = try? device.makeLibrary(source: shaderSource, options: nil),
              let function = library.makeFunction(name: "tube_stress") else { return nil }
        return try? device.makeComputePipelineState(function: function)
    }

    private static let elements = 1 << 20   // 1M 个 float4 = 16MB

    private static func encode(pipeline: MTLComputePipelineState,
                               buffer: MTLBuffer,
                               queue: MTLCommandQueue,
                               loops: Int) -> MTLCommandBuffer? {
        guard let commandBuffer = queue.makeCommandBuffer(),
              let encoder = commandBuffer.makeComputeCommandEncoder() else { return nil }
        encoder.setComputePipelineState(pipeline)
        encoder.setBuffer(buffer, offset: 0, index: 0)
        var loopsValue = Int32(loops)
        encoder.setBytes(&loopsValue, length: MemoryLayout<Int32>.size, index: 1)
        let threads = MTLSize(width: elements, height: 1, depth: 1)
        let threadgroup = MTLSize(width: min(pipeline.maxTotalThreadsPerThreadgroup, 256), height: 1, depth: 1)
        encoder.dispatchThreads(threads, threadsPerThreadgroup: threadgroup)
        encoder.endEncoding()
        return commandBuffer
    }

    // MARK: 基准

    static func benchmark(loops: Int = 120) async -> GPUBenchResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                guard let device = MTLCreateSystemDefaultDevice(),
                      let pipeline = makePipeline(device),
                      let queue = device.makeCommandQueue(),
                      let buffer = device.makeBuffer(length: elements * 16, options: .storageModePrivate),
                      let commandBuffer = encode(pipeline: pipeline, buffer: buffer, queue: queue, loops: loops)
                else {
                    continuation.resume(returning: GPUBenchResult())
                    return
                }

                let start = DispatchTime.now().uptimeNanoseconds
                commandBuffer.commit()
                commandBuffer.waitUntilCompleted()
                let seconds = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e9

                // 每次循环每分量约 4 次浮点运算（乘、加、加、开方），float4 = 4 个分量
                let flops = Double(elements) * Double(loops) * 16
                let gflops = seconds > 0 ? flops / seconds / 1e9 : 0
                continuation.resume(returning: GPUBenchResult(seconds: seconds, gflops: gflops, iterations: loops))
            }
        }
    }

    // MARK: 烤机

    /// 持续提交 compute 任务，把 GPU 拉满 duration 秒。可被 Task 取消。
    /// - Parameter onTick: (已完成轮次, 已运行秒数)，主线程回调
    static func burn(duration: TimeInterval, onTick: @escaping (Int, Double) -> Void) async {
        guard let device = MTLCreateSystemDefaultDevice(),
              let pipeline = makePipeline(device),
              let queue = device.makeCommandQueue(),
              let buffer = device.makeBuffer(length: elements * 16, options: .storageModePrivate)
        else { return }

        let start = DispatchTime.now().uptimeNanoseconds
        var iterations = 0
        while !Task.isCancelled {
            let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e9
            if elapsed >= duration { break }
            guard let commandBuffer = encode(pipeline: pipeline, buffer: buffer, queue: queue, loops: 60) else { break }
            commandBuffer.commit()
            commandBuffer.waitUntilCompleted()
            iterations += 1
            await MainActor.run { onTick(iterations, elapsed) }
        }
    }
}
