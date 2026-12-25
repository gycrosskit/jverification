package io.github.gycrosskit.jverification

import android.app.Activity
import android.os.Handler
import android.os.Looper
import cn.jiguang.verifysdk.api.JVerificationConfig
import cn.jiguang.verifysdk.api.JVerificationInterface as SDK
import cn.jiguang.verifysdk.api.JVerifyUIConfig
import cn.jiguang.verifysdk.api.LoginSettings
import cn.jiguang.verifysdk.api.AuthPageEventListener
import cn.jiguang.verifysdk.api.RequestCallback

/** Activity 和授权页配置由宿主提供；构造函数不初始化 SDK。
 *
 * 在 Main 使用；宿主应在 Activity 结束时关闭 client，实例保持同一 AppKey 的进程 SDK 所有权。
 * @param uiConfig 每次认证使用宿主品牌授权页配置。
 * @param configureBeforeInit SDK 首次初始化前配置隐私采集开关；默认不做额外配置。
 */
class AndroidJVerificationDriver(
    private val activity: Activity,
    private val appKey: String,
    private val uiConfig: () -> JVerifyUIConfig,
    private val configureBeforeInit: () -> Unit = {},
) : JVerificationDriver {
    private val main = Handler(Looper.getMainLooper())
    private var closed = false
    private var generation = 0L
    private var loginActive = false

    init { require(appKey.isNotBlank()) }

    private fun claim(callback: (VerificationResult) -> Unit): Boolean {
        check(Looper.myLooper() == Looper.getMainLooper()) { "Use the main thread" }
        if (closed) { callback(VerificationResult(VerificationStatus.CLOSED)); return false }
        if ((owner != null && owner !== this) || (initializedKey != null && initializedKey != appKey)) {
            callback(VerificationResult(VerificationStatus.BUSY)); return false
        }
        owner = this
        return true
    }

    override fun initialize(callback: (VerificationResult) -> Unit) {
        if (!claim(callback)) return
        val attempt = generation
        val deliver: (VerificationResult) -> Unit = { result ->
            if (!closed && attempt == generation) callback(result)
        }
        if (SDK.isInitSuccess()) { deliver(VerificationResult(VerificationStatus.READY, diagnostic = VerificationDiagnostic(VerificationStage.INITIALIZE, VerificationCodeSource.GY))); return }
        initWaiters += deliver
        if (initializing) return
        initializing = true
        val initId = ++initSequence
        try {
            configureBeforeInit()
            // 宿主配置回调可能同步撤销授权或释放当前页面。
            if (attempt != generation || closed || owner !== this) {
                finishInit(initId, -1, VerificationCodeSource.GY)
                return
            }
            initializedKey = appKey
            val config = JVerificationConfig().apply { setjAppKey(appKey) }
            // 厂商未回调时释放共享初始化状态，旧结果不能完成下一次尝试。
            main.postDelayed({ finishInit(initId, -1, VerificationCodeSource.GY) }, INIT_TIMEOUT)
            SDK.init(activity.applicationContext, INIT_TIMEOUT.toInt(), config, object : RequestCallback<String> {
                override fun onResult(code: Int, result: String?) {
                    main.post { finishInit(initId, code, VerificationCodeSource.SDK) }
                }
            })
        } catch (_: Exception) { finishInit(initId, -1, VerificationCodeSource.GY) }
    }

    override fun preLogin(callback: (VerificationResult) -> Unit) {
        if (!claim(callback)) return
        if (!SDK.checkVerifyEnable(activity)) { callback(VerificationResult(VerificationStatus.UNSUPPORTED)); return }
        val attempt = generation
        SDK.preLogin(activity, 10_000) { code, _, _ -> main.post {
            if (!closed && attempt == generation) callback(VerificationResult(
                if (code == 7000) VerificationStatus.READY else VerificationStatus.FAILED, code, diagnostic = VerificationDiagnostic(VerificationStage.PRE_LOGIN, VerificationCodeSource.SDK, code)))
        } }
    }

    override fun authenticate(opened: () -> Unit, callback: (VerificationResult) -> Unit) {
        if (!claim(callback)) return
        if (activity.isFinishing || activity.isDestroyed || !SDK.checkVerifyEnable(activity)) {
            callback(VerificationResult(VerificationStatus.UNSUPPORTED)); return
        }
        val attempt = generation
        val config = uiConfig()
        if (attempt != generation || closed || owner !== this) return
        if (activity.isFinishing || activity.isDestroyed) {
            callback(VerificationResult(VerificationStatus.UNSUPPORTED))
            return
        }
        SDK.setCustomUIWithConfig(config)
        loginActive = true
        var didOpen = false
        var finished = false
        val settings = LoginSettings().apply {
            setAutoFinish(true)
            setTimeout(15_000)
            setAuthPageEventListener(object : AuthPageEventListener() {
                override fun onEvent(cmd: Int, msg: String?) { main.post {
                    if (!closed && attempt == generation && !finished && loginActive) {
                        if (cmd == 1) loginActive = false
                        if (cmd == 2 && !didOpen) { didOpen = true; opened() }
                    }
                } }
            })
        }
        SDK.loginAuth(activity, settings) { code, content, carrier, _ -> main.post {
            if (!closed && attempt == generation && !finished) {
                finished = true
                loginActive = false
                val status = when {
                    code == 6000 && !content.isNullOrBlank() -> VerificationStatus.TOKEN
                    code == 6002 -> VerificationStatus.CANCELED
                    else -> VerificationStatus.FAILED
                }
                callback(VerificationResult(status, code, content.takeIf { status == VerificationStatus.TOKEN }, carrier,
                    VerificationDiagnostic(VerificationStage.LOGIN_AUTH, VerificationCodeSource.SDK, code, carrier)))
            }
        } }
    }

    override fun cancel() {
        generation++
        if (owner === this) initWaiters.clear()
        try {
            if (owner === this && loginActive) SDK.dismissLoginAuthActivity()
        } catch (_: Exception) {
            // 厂商关闭失败也不能中断取消或销毁。
        } finally {
            loginActive = false
        }
    }

    override fun clearPreLoginCache() {
        if (owner !== this) return
        try {
            SDK.clearPreLoginCache()
        } catch (_: Exception) {
            // Renderer 可在关闭前单独派发清缓存；厂商异常不能中断后续关闭。
        }
    }

    override fun close() {
        closed = true
        try {
            cancel()
        } finally {
            if (owner === this) owner = null
        }
    }

    private companion object {
        var owner: AndroidJVerificationDriver? = null
        var initializedKey: String? = null
        const val INIT_TIMEOUT = 10_000L
        var initSequence = 0L
        var initializing = false
        val initWaiters = mutableListOf<(VerificationResult) -> Unit>()
        fun finishInit(initId: Long, code: Int, source: VerificationCodeSource) {
            if (!initializing || initId != initSequence) return
            initializing = false
            val result = VerificationResult(if (code == 0 || code == 8000) VerificationStatus.READY else VerificationStatus.FAILED, code,
                diagnostic = VerificationDiagnostic(VerificationStage.INITIALIZE, source, code.takeIf { source == VerificationCodeSource.SDK }))
            val waiters = initWaiters.toList()
            initWaiters.clear()
            waiters.forEach { it(result) }
        }
    }
}
