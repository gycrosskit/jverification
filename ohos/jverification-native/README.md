# 极光一键认证原生组件

本轮 HAR `1.0.7` 将最低兼容版本调整为 HarmonyOS `6.0.0(20)`，target 保留 `6.0.2(22)`；Maven 和 iOS Native 保持 `1.0.6`。

本轮构建将 `@kuikly-open/render` 固定为既有基线 `2.29.1`，避免安装时因范围解析升级 Renderer；厂商 SDK 与公开 API 不变。

> 当前渠道版本和候选状态见[README](../../README.md#渠道版本)。

2026-10-08 当前源码与三端边界见[功能与平台差异](../../docs/功能与平台差异.md)；本包只承担上文所述原生能力，以下版本和渠道记录按各自日期阅读。

提供 GycJVerificationService 与 GycJVerificationModule，宿主接线参阅仓库根 README。

```sh
ohpm install @gycrosskit/jverification-native@1.0.7
```

### 一期诊断源码候选（未发布）

`GycVerificationReply.diagnostic` 可选返回实际 `INITIALIZE/PRE_LOGIN/LOGIN_AUTH`、`SDK/GY` 和真实 SDK 主码。Kuikly Module 原样沿终态回执交付，业务状态及 token 规则不变。SDK `2005` 保持 `FAILED`，本地等待超时为 `TIMEOUT + GY`。锁定 `@jg/verify 1.2.2` 的第三参数 `operatorMsg` 未约定结构，诊断不解析其中运营商或子码；`carrier/carrierCode` 未知时省略，不记录原文。当前渠道不自动包含候选字段，见[统一功能合同](../../docs/功能与平台差异.md#一期业务诊断源码候选)。
