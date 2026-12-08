## 1.0.7

- 最低兼容版本调整为 HarmonyOS `6.0.0(20)`，生产 HAR 与独立消费者保持一致；target 保留 `6.0.2(22)`。
- 仅发布新的 HarmonyOS patch；Maven 与 iOS Native 沿用 `1.0.6`，业务实现、公开 API 和厂商 SDK 保持。
- 本轮处于发布准备；SDK、实际包内容、Registry 安装与 API 20 真机行为分别留证。

## 1.0.6

- 原生及 Kuikly 认证回执增加可选 diagnostic，保留实际初始化、预取号、授权阶段和 SDK/GY 码源；SDK 主码与本地等待超时分别交付。
- `@jg/verify 1.2.2` 的 operatorMsg 未约定稳定结构，不解析运营商或子码；不将原文或 Token 写入诊断字段，原生命周期和凭据交付规则保持。
- 受信私 OHPM 发布候选 `@gycrosskit/jverification-native@1.0.6`，来源 Tag `har-1.0.6`；固定 Renderer `2.29.1` 与厂商依赖不变，发布和真实 Registry 消费另行验收。

## 1.0.4

- 与 Maven、iOS Git Pod 统一候选版本 `1.0.4`，只发布到受信私 OHPM；旧 `1.0.3` 制品和记录保留。
- Harmony 生产代码、厂商依赖及 Renderer 基线保持不变；本节为待发布记录。

## 1.0.3

- 与 Maven、iOS Git Pod 的本轮源码版本统一为 `1.0.3`，仅发布到受信私 OHPM；当前仍为待发布候选。
- Harmony 生产代码、厂商依赖及固定 Renderer `2.29.1` 不变，保留所有历史 Tag 和制品。

## 1.0.2 （HAR 候选）

- 补齐包内当前版本更新记录，修复 OHPM 提交时缺少当前版本 CHANGELOG 的拒绝。
- 延续上一版组件能力及宿主可选的 Kuikly Renderer 范围；API、厂商依赖与生命周期行为不变。
- 使用新不可变 HAR 版本，不覆盖旧标签或制品；构建、公开消费、审核与 Registry 安装分别验收，当前尚未发布。

# 更新记录

## 1.0.0（未发布）

- Maven、iOS Pod 与 OHPM 统一版本为 1.0.0；同仓模块使用同版，Kuikly 配套保持 2.29.1。
- 本地源码/产物消费与设备、远程发布验收分别记录；不覆盖旧标签或修改历史发布字节。

## 0.1.0

- 首版同意、初始化、预取号、授权与页面释放。
- SDK 确认授权页真实打开时通知一次 opened，保留后续认证结果；Kuikly 桥持续回调到终结消息。
