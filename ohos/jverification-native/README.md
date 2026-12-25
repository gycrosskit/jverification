# 极光一键认证原生组件

鸿蒙 HAR `1.0.8` 为待发布候选。拒绝同意后，Kuikly 桥会丢弃尚未送达的旧认证结果。销毁页面时，即使厂商授权页或缓存清理失败，组件也会结束本地等待并释放 SDK 所有权。

最低兼容 HarmonyOS `6.0.0(20)`，target 为 `6.0.2(22)`。继续使用 `@kuikly-open/render 2.29.1` 和 `@jg/verify 1.2.2`，公开 API 不变。

提供 GycJVerificationService 与 GycJVerificationModule，宿主接线参阅仓库根 README。

```sh
ohpm install @gycrosskit/jverification-native@1.0.8
```

### 认证诊断

`GycVerificationReply.diagnostic` 可选返回实际 `INITIALIZE/PRE_LOGIN/LOGIN_AUTH`、`SDK/GY` 和真实 SDK 主码。Kuikly Module 原样沿终态回执交付，业务状态及 token 规则不变。SDK `2005` 保持 `FAILED`，本地等待超时为 `TIMEOUT + GY`。锁定 `@jg/verify 1.2.2` 的第三参数 `operatorMsg` 未约定结构，诊断不解析其中运营商或子码；`carrier/carrierCode` 未知时省略，不记录原文。
