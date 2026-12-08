# GY CrossKit JVerification

## HarmonyOS API 20 候选：HAR 1.0.7

本轮仅调整 HarmonyOS：`compatibleSdkVersion` 为 `6.0.0(20)`，`targetSdkVersion` 保留 `6.0.2(22)`；私有 OHPM 候选为 `@gycrosskit/jverification-native@1.0.7`，来源 Tag `har-1.0.7`。Maven 与 iOS Native 沿用 `1.0.6`，不重发其他渠道。源码配置、SDK 编译、Registry 发布、独立消费及 API 20 设备行为分别验收；当前尚未完成本轮发布与设备验收。


新版 Maven 发布由 Jenkins 生成同版本归档、`source-receipt.json` 和 `SHA256SUMS`。JitPack 核对标签来源、归档尺寸和摘要后安装同一份制品。历史发布按原版本 Tag 复验。

Kuikly 由宿主统一选择版本；组件构建基线、允许范围及消费验证边界见[功能与平台差异](docs/功能与平台差异.md#kuikly-版本与宿主选择)。

## 渠道版本

> 当前渠道组合：Maven `1.0.6`、iOS Git Pod `native-1.0.6`、Harmony 私 OHPM 候选 `@gycrosskit/jverification-native@1.0.7`（来源 Tag `har-1.0.7`）。三端原生与公共层均新增可选认证诊断，需发布对应渠道后接入。保留旧 Tag、制品与 journal，不覆盖历史版本。当前尚未完成本版本发布和远程消费。

本轮交付实际初始化、预取号及授权阶段、SDK/GY 码源和可确认的 SDK 主码；业务状态、凭据与生命周期语义保持。厂商 SDK 和 Kuikly 基线不变，App 接线及真机验收另行完成。

本地编译和打包调用项目入口，不上传或创建 Tag；正式发布统一使用新版 `component-ci/release`。日常 CI 不串联测试或独立消费者，宿主接入单独验收。

## 一期业务诊断源码候选（未发布）

本次诊断实现以 `dev@de66bb0` 为基线，已合入 `dev@68c8b59`；`1.0.6` 为发布候选，新增可选 `VerificationResult.diagnostic`，沿三端 Kuikly 回执交付实际 `INITIALIZE` / `PRE_LOGIN` / `LOGIN_AUTH` 阶段、`SDK` / `GY` 码源和可确认的 SDK 主码。SDK `2005` 保留原业务分类，GY 等待超时仍为 `TIMEOUT`，可在诊断字段中区分。运营商只投影白名单，未证实的运营商子码保持未知；不传 SDK 原文或 token 到诊断信息。

候选版本声明已更新到 `1.0.6`，发布、独立远程消费、App 和真机验收仍分别留证。字段、旧版兼容及验证范围见[功能合同](docs/功能与平台差异.md#一期业务诊断源码候选)；App 按[诊断接入](docs/接入指南.md#一期业务诊断接入源码候选)接到现有日志。

## 当前功能与平台边界

core/client及三端driver/service提供隐私门控、初始化、预取号与Token授权；不提供业务页面 UI，jverification-kuikly源码提供Android/iOS/OHOS发送端与Native receiver，授权页为厂商SDK/宿主配置。

三端功能矩阵、具体 OS/SDK 差异、宿主职责和验证边界见[功能与平台差异](docs/功能与平台差异.md)。旧 `0.1.x` 记录仅证明其注明版本与范围，不代表当前源码。

当前测试覆盖、执行时点和未验收项集中见[验证范围](docs/功能与平台差异.md#验证范围)，复现命令见[开发与验证](docs/开发与验证.md)。

2026-10-08 历史源码基线 tag **0.1.4**：Swift `authenticate(true)` 与 common/OHOS 同样自动初始化，撤销同意后可重新同意授权；复用已有 setup/waiter/busy/cancel 流程。该不可变预发行版本已发布，本轮不重复发布；真实厂商 headers 编译和回调合同通过，真实运营商设备业务仍未验收。HAR 源码未变，配套仍为 0.1.0。

封装 Android、iOS 和 HarmonyOS 极光一键认证的初始化、预取号、授权 Token 与释放。用户同意、AppKey、应用登记、授权页样式及 Token 后端换票由宿主负责；组件不创建账号、不保存 Token、不返回厂商 SDK content。

旧版本结果见[0.1.3 历史验收](verification/结果.md#013-历史验收)和[0.1.2 历史验收](verification/结果.md#012-本轮测试与远程验收)。

## 平台与产物

| 产物 | 平台 / 要求 |
| --- | --- |
| `jverification-core` | Android API 24+ / iOS 15+；共用协程 client、Android driver、iOS 闭包 driver |
| `jverification-kuikly` | OHOS Kotlin Module；Kuikly `2.29.1-2.0.21-ohos` |
| `GycJVerificationNative` | iOS 15+ / Swift 5.9；独立 CocoaPods Git 源，供 Swift 或 KMP driver 使用 |
| `@gycrosskit/jverification-native` | HarmonyOS API 20 兼容 HAR；原生服务及 Kuikly Renderer Module |

KMP 工具链基线为 OpenHarmony Kotlin `2.2.21-1.0.0` / JDK 21 / Gradle 8.11.1 / AGP 8.10.1。Core 的 OHOS / JVM 变体仅提供公共能力，实际 SDK 驱动由 HAR / Kuikly 或宿主实现提供。

厂商版本：Android JVerification `3.4.8` / JCore `5.5.6`，iOS JVerification `3.4.7` / JCore `5.5.1`，HarmonyOS `@jg/verify@1.2.2`。

## 架构与调用流程

KMP client 管理同意、并发与等待；原生适配控制 SDK owner 和授权页，宿主处理 UI 与后端换票。

```mermaid
flowchart TB
    Host["宿主<br/>同意 / UI / 后端换票"] --> Client["jverification-core<br/>JVerificationClient"]
    Client --> Android["AndroidJVerificationDriver<br/>Main<br/>极光 Android SDK"]
    Client --> IOS["IosJVerificationDriver<br/>宿主闭包接线"]
    IOS --> Swift["JVerificationNativeClient<br/>Main<br/>极光 iOS SDK"]
    Client --> Kuikly["JVerificationModule<br/>宿主页面 dispatcher"]
    Kuikly --> ArkTS["GycJVerificationModule<br/>GycJVerificationService<br/>极光鸿蒙 SDK"]
```

下面展示 `authenticate(true)` 的正常与取消路径；`prepare` 初始化后只预取号，不打开授权页。

```mermaid
sequenceDiagram
    participant H as 宿主
    participant C as Client
    participant D as Driver
    participant SDK as SDK
    H->>C: authenticate(...)
    C->>C: 校验状态
    C->>D: initialize(callback)
    D->>SDK: owner 门控后初始化
    SDK-->>D: READY
    D-->>C: READY
    C->>C: await 后复核请求
    C->>D: authenticate(...)
    D->>SDK: 拉授权页
    SDK-->>D: 授权页 opened 事件
    D-->>C: opened
    C-->>H: opened（一次）
    alt 当前请求返回 Token
        SDK-->>D: Token 回调
        D-->>C: VerificationResult
        C->>C: 返回前复核请求
        C-->>H: 当前请求结果
    else 取消、撤销同意、超时或 close
        C->>D: cancel()
        D->>SDK: 关闭 owner 授权页
        Note over C,D: 撤销另清缓存；旧回调失效
        Note over D,SDK: 底层初始化未必停止
    end
```

```mermaid
classDiagram
    class JVerificationClient {
        +prepare(consentGranted) VerificationResult
        +authenticate(consentGranted, opened) VerificationResult
        +revokeConsent()
        +close()
    }
    class JVerificationDriver {
        <<interface>>
        +initialize(callback)
        +preLogin(callback)
        +authenticate(opened, callback)
        +cancel()
        +close()
    }
    class VerificationResult {
        +VerificationStatus status
        +Int vendorCode
        +String token
    }
    class JVerificationModule
    JVerificationClient --> JVerificationDriver
    JVerificationClient ..> VerificationResult
    JVerificationModule ..|> JVerificationDriver
```

源码：[client、driver 契约与结果](jverification-core/src/commonMain/kotlin/io/github/gycrosskit/jverification/JVerificationClient.kt)、[Android driver](jverification-core/src/androidMain/kotlin/io/github/gycrosskit/jverification/AndroidJVerificationDriver.kt)、[iOS 闭包 driver](jverification-core/src/iosMain/kotlin/io/github/gycrosskit/jverification/IosJVerificationDriver.kt)、[Swift 原生 client](iosApp/Sources/GycJVerificationNative/JVerificationClient.swift)、[Kotlin Kuikly 模块](jverification-kuikly/src/commonMain/kotlin/io/github/gycrosskit/jverification/kuikly/JVerificationModule.kt)、[ArkTS service](ohos/jverification-native/src/main/ets/GycJVerificationService.ets)、[ArkTS 模块](ohos/jverification-native/src/main/ets/GycJVerificationModule.ets)。

Android/iOS 使用 Main，Kuikly client 注入宿主页面 dispatcher；SDK 回调会回到 client dispatcher 结算。各原生适配限制同一进程的 SDK owner，client 和桥均检查请求 generation；`close` 的清理使用 `NonCancellable`，页面销毁仍需关闭 client 和 dispose 模块。组件不保存 Token，也不把取消描述为卸载 SDK；授权、取消和运营商设备验收边界见下文。

## 安装

项目 `settings.gradle.kts` 依赖仓库：

```kotlin
dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
        maven { url = uri("https://jitpack.io") }
        maven { url = uri("https://maven.eazytec-cloud.com/nexus/repository/maven-public/") }
        maven { url = uri("https://mirrors.tencent.com/nexus/repository/maven-tencent/") }
    }
}
```

共享模块 `build.gradle.kts`（`1.0.6` 为本轮候选，发布及远程验收完成后再接入）：

```kotlin
kotlin {
    sourceSets {
        commonMain.dependencies {
            implementation("com.github.gycrosskit.jverification:jverification-core:1.0.6")
        }
    }
}
```

原生宿主按平台安装：

```ruby
# iOS Podfile：未上传 CocoaPods Specs，使用 Git 源。
pod 'GycJVerificationNative',
    :git => 'https://github.com/gycrosskit/jverification.git',
    :tag => 'native-1.0.6'
```

```sh
ohpm install @gycrosskit/jverification-native@1.0.7
```

上面的 Maven、Git Pod 与私 OHPM `1.0.6` 示例均为待发布候选；各渠道正式发布并完成独立远程消费前，不把源码声明当作可用制品。插件仓库、iOS 闭包接线与 Kuikly 双侧注册见[接入指南](docs/接入指南.md)。

## 快速使用

Android 在 `androidMain` 创建 driver；构造不会启动 SDK：

```kotlin
import io.github.gycrosskit.jverification.AndroidJVerificationDriver
import io.github.gycrosskit.jverification.JVerificationClient

val client = JVerificationClient(AndroidJVerificationDriver(
    activity = activity,
    appKey = hostAppKey,
    uiConfig = { hostJVerifyUIConfig() },
    configureBeforeInit = { hostConfigureSdkCollection() },
))
```

`activity`、AppKey、授权页和采集配置由宿主提供。在宿主协程中调用：

```kotlin
import io.github.gycrosskit.jverification.VerificationStatus

// 可选预取号，不打开授权页。
client.prepare(consentGranted = hostConsent)
val result = client.authenticate(consentGranted = hostConsent, opened = { hostHideLoading() })
when (result.status) {
    VerificationStatus.TOKEN -> result.token?.let { hostExchangeToken(it) }
    VerificationStatus.CANCELED -> Unit
    else -> hostShowAlternativeLogin(result.status, result.vendorCode)
}
// 撤销同意时：client.revokeConsent()
// 页面结束使用时：client.close()
```

`hostConsent`、loading 和换票均为宿主逻辑。`opened` 只在 SDK 授权页真实打开事件后通知一次，通知不会结束认证；Token、取消、失败才是终结结果。拉页失败、预取号和取消后的迟到事件不会触发通知。

未同意时不初始化 SDK；一进程只配置一个 AppKey，并保持一个活动 SDK owner。关闭、超时或撤销同意使旧回调失效；撤销不能卸载厂商 SDK 或撤回已发送数据。Token 仅交后端换票，宿主不要记录它。

Kotlin client、Swift 原生 client 和 OHOS service 的 `authenticate(true)` 均先初始化再授权；预取号可选，原生与 Kuikly 宿主沿用同一入口和结果合同。

## 文档与支持

- [接入指南](docs/接入指南.md)：三端初始化、同意、opened、超时、清理及 Kuikly。
- [开发与验证](docs/开发与验证.md)、[历史验证记录](verification/结果.md)：SDK mock、编译和独立消费边界。
- [GitHub Releases](https://github.com/gycrosskit/jverification/releases)：版本及发布归档。
- [GitHub Issues](https://github.com/gycrosskit/jverification/issues)：提供平台、组件/SDK 版本、阶段、脱敏错误码与最小复现。

已有记录覆盖远程 Maven / OHPM 产物消费、iOS Simulator Framework 链接、Swift SDK 编译和行为替身测试。真实 SIM/运营商认证、授权页、采集策略与后端换票仍需宿主验收。

自有源码使用 [Apache-2.0](LICENSE)。极光 SDK 通过 Maven、CocoaPods、OHPM 依赖引入，遵循厂商许可；仓库不复制 SDK 二进制。

## 0.1.2 本轮测试与远程验收

历史结果已收拢至[验证记录](verification/结果.md#012-本轮测试与远程验收)。

## 自动回归

源码回归使用 `component-ci/verify`，见[统一远程验证（Jenkins）](https://github.com/gycrosskit/.github/blob/main/docs/统一远程验证.md)，按已推送源码 ref/SHA 选择对应组件；平台命令与参数以受信 Jenkins recipe 为准。实际执行范围、测试数量、结果与耗时以绑定源码/CI SHA 的构建回执为准，轻量检查或跳过不算平台测试通过。

新版本按[发布流程](https://github.com/gycrosskit/.github/blob/main/docs/发布流程.md)执行 `component-ci/release`。按渠道绑定准确的源码 SHA、版本和必要的 Tag，在同一次 Run 冻结候选并核对远端制品，保留发布和消费回执。

HAR 构建、ohpm Registry 安装、完整原生 SDK 集成及真机业务验收须分别留证，不能由 Maven/KLIB 或其他平台的成功结果代算；本轮覆盖范围以实际 Jenkins 回执为准。

阶段、缓存、有限网络重试、失败记录与证据边界见[共用 CI 规则](https://github.com/gycrosskit/.github/blob/main/docs/持续集成门禁.md)；本库实际平台命令以 Jenkins 的固定版本 recipe 为准。源码通过、远程消费、HAR/ohpm 与设备验收分别记录。

公网核验同步组织 `templates/check-public-maven.py`：使用冻结归档给出的完整 publications 清单，核对 JitPack tag/commit、每个公开 POM/Module、全部声明变体字节大小和四类哈希、内部精确版本及 `available-at`；MD5/SHA-1 sidecar 必须匹配。SHA-256/SHA-512 sidecar 的 HTTP 404 单独输出为渠道缺失，不计为校验通过。

历史 `0.1.3` 基线的 JVM JAR 实测 class major 65，需要 Java 21；该基线当时只远程消费 Android/iOS/OHOS，不能把源码 `jvmTest` 成功解释为 JVM 制品支持 Java 17。其他版本以其精确制品与消费结果为准。
