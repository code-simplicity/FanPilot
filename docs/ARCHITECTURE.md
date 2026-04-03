# FanPilot Architecture

## 总览

FanPilot 采用双进程结构：

- `FanPilotApp`：负责菜单栏 UI、设置管理、状态展示
- `FanPilotDaemon`：负责传感器采样、控扇策略、XPC 服务

## 模块关系

- `CoreKit`：最底层领域模型，不依赖其他业务模块
- `SupportKit`：配置存储、日志、mock 数据，依赖 `CoreKit`
- `HardwareKit`：硬件抽象与运行时，依赖 `CoreKit`、`SupportKit`
- `IPCBridge`：XPC 协议与客户端，依赖 `CoreKit`
- `DesignSystem`：SwiftUI 设计系统，依赖 `CoreKit`

## 数据流

1. App 启动后优先读取本地配置。
2. App 尝试通过 `FanPilotServiceClient` 连接 daemon。
3. daemon 聚合 `powermetrics + ioreg + private bridge` 的采样结果。
4. `CoolingPolicy` 产出控扇决策。
5. `AppleSiliconFanController` 先以 `dry-run` 应用决策。
6. App 渲染最新快照；若 XPC 不可用则回退到 mock。

## 扩展点

- 增加新机型：扩展 `HardwareProfile`
- 增加新传感器：新增 `SensorProvider`
- 接入真实写扇：实现 `PrivateSMCProvider` 与 `AppleSiliconFanController`
- 增加历史图表：在 App 中追加持久化快照层
