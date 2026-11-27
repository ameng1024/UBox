# UBox — Mac 硬件工具箱

一个面向 Mac 用户的硬件检测工具箱：12 个分类、34 个检测/测试工具，左侧分类、右侧卡片，
单击看说明、双击进工具窗口。所有检测能力由 macOS 系统接口原生实现，不依赖任何第三方二进制。

![主界面](docs/screenshots/01-主界面.png)

## 产品形态

延续 Windows 上「绿色工具箱」的交互习惯：一个入口 + 一份分类目录 + 中文说明，解压即用。
区别在于箱内不是一堆第三方 exe，而是原生页面——因为 Windows 上的 CPU-Z、GPU-Z、AIDA64、
CrystalDiskMark、FurMark 这些工具在 macOS 上要么没有、要么不可用。

| 常见 Windows 检测工具 | UBox 的做法 |
|---|---|
| AIDA64 硬件摘要 | `sysctl` + IOKit + `system_profiler -json` |
| HWiNFO 温度 | IOHID 读 Apple Silicon 传感器（PMU tdie / NAND / 电池），免 root |
| CPU-Z / wPrime | 自研质数基准（单核 / 多核），带历史最佳 |
| GPU-Z / FurMark | Metal 设备详情 + compute 基准 + 满载烤机 |
| CrystalDiskMark | 临时文件顺序 / 4K 随机读写测速，自动清理 |
| 坏点 / 漏光 / 灰阶 / 色彩测试 | 全屏纯色与灰阶色块，隐藏标题栏铺满 |
| 键盘 / 鼠标测试 | NSEvent 监听 + ANSI 键位高亮 + 轨迹画板 |
| 任务管理器 / 启动项管理 | `ps` 进程排行 / `launchctl` + LaunchAgents |
| tools 目录放 exe | 外部 Tools 目录放 `.app`，自动扫描启动 |

完整的能力映射表、调研结论和「明确不做」清单见 [docs/调研与设计.md](docs/调研与设计.md)。

## 运行

- 直接双击 `dist/UBox.app`（已用公司 Developer ID 签名，公证资格待 Apple 开通）。
- 或 Xcode 打开 `UBox.xcodeproj` 直接 Run。bundle id `cn.iameng.ubox`，
  deployment target macOS 27.0，Debug / Release 均已验证可编译运行。

## 分类与工具

硬件信息（5）· CPU（5）· 内存（2）· 显卡（3）· 磁盘（3）· 屏幕（5）· 外设（3）·
电池（2）· 网络（2）· 烤机（3）· 系统（3）· 其他（2），共 34 个工具。

## 工程结构

```
UBox/
├── UBoxApp.swift     两个 WindowGroup（主窗口 + 工具窗），关闭窗口状态恢复
├── ContentView.swift 分类侧栏 + 卡片网格 + 底部状态栏 + 搜索
├── ToolCatalog.swift 工具目录（加工具只需补一条 + 路由一个 case）
├── DesignSystem.swift 卡片 / 信息行 / 统计块 / 提示条
├── Services/         sysctl、IOHID、system_profiler、Metal、ps、launchctl 等封装
├── Views/            30+ 个工具页
└── Assets.xcassets   应用图标（10 个尺寸）
```

## 验证

`xcodebuild test -only-testing:UBoxTests` 9/9 通过；主要页面均通过真实启动 + 窗口截图目视。
实测样张（MacBook Air M4 / 16GB / macOS 27.2.1）：CPU 单核 0.56s、多核 0.19s；
磁盘 256MB 顺序读 4829 MB/s、顺序写 1664 MB/s。

## 签名与分发

- 证书：`Developer ID Application: Hangzhou Aurora New Vision Technology Co., Ltd. (49W9K989BJ)`，已带 hardened runtime 与 secure timestamp。
- 公证：`notarytool` 提交后被 Apple 以 `statusCode 7000 / Team is not yet configured for notarization` 拦截，需 Developer Program Support 给团队开通；开通后跑 `./scripts/notarize.sh` 即可 staple 并验证。
- 外部工具目录、历史最佳等数据随沙箱容器走，旧版（`cn.iameng.tuba.*`）的数据不会迁移到 UBox，首次启动是干净状态。

## 已知边界

功耗与全核频率需 `powermetrics`（root），风扇转速需 SMC 私有接口，内置 SSD 无 SMART 明细，
BIOS / SPD 颗粒 / XMP / DDU / DirectX 修复属于 Windows 专属——这些都不做。
