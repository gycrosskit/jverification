package io.github.gycrosskit.jverification.kuikly

import com.tencent.kuikly.core.module.CallbackRef
import com.tencent.kuikly.core.module.Module
import com.tencent.kuikly.core.nvi.serialization.json.JSONObject
import io.github.gycrosskit.jverification.VerificationDiagnostic
import io.github.gycrosskit.jverification.VerificationStage
import io.github.gycrosskit.jverification.VerificationCodeSource
import io.github.gycrosskit.jverification.JVerificationDriver
import io.github.gycrosskit.jverification.VerificationResult
import io.github.gycrosskit.jverification.VerificationStatus

/** 与页面同生命周期；宿主销毁页面时关闭 client，再 dispose 模块回调。 */
class JVerificationModule : Module(), JVerificationDriver {
    private val callbacks = mutableListOf<CallbackRef>()
    private var disposed = false
    private var generation = 0L
    override fun moduleName(): String = NAME

    override fun initialize(callback: (VerificationResult) -> Unit) = invoke("initialize", callback)
    override fun preLogin(callback: (VerificationResult) -> Unit) = invoke("preLogin", callback)
    override fun authenticate(opened: () -> Unit, callback: (VerificationResult) -> Unit) = invoke("authenticate", callback, opened)
    override fun cancel() { generation++; send("cancel"); disposeCallbacks() }
    override fun clearPreLoginCache() = send("clearCache")
    override fun close() = dispose()

    private fun invoke(method: String, callback: (VerificationResult) -> Unit, opened: () -> Unit = {}) {
        if (disposed) { callback(VerificationResult(VerificationStatus.CLOSED)); return }
        var reference: CallbackRef? = null
        var completed = false
        var didOpen = false
        val attempt = generation
        reference = toNative(true, method, JSONObject().apply { put("consentGranted", true) }.toString(), { reply ->
            if (disposed || attempt != generation || completed) return@toNative
            if (reply?.optString("event") == "opened") {
                if (method == "authenticate" && !didOpen) { didOpen = true; opened() }
                return@toNative
            }
            completed = true
            reference?.let { callbacks.remove(it); removeCallback(it) }
            if (!disposed) {
                var status = VerificationStatus.entries.firstOrNull { it.name == reply?.optString("status") } ?: VerificationStatus.FAILED
                val token = reply?.optString("token")
                if (status == VerificationStatus.TOKEN && token.isNullOrBlank()) status = VerificationStatus.FAILED
                callback(VerificationResult(status, reply?.optInt("code") ?: -1,
                    token.takeIf { status == VerificationStatus.TOKEN }, reply?.optString("carrier"),
                    diagnostic(reply?.optJSONObject("diagnostic"))))
            }
        }, false).callbackRef
        if (completed) reference?.let(::removeCallback) else reference?.let(callbacks::add)
    }

    private fun diagnostic(value: JSONObject?): VerificationDiagnostic? {
        val stage = VerificationStage.entries.firstOrNull { it.name == value?.optString("stage") } ?: return null
        val source = VerificationCodeSource.entries.firstOrNull { it.name == value?.optString("codeSource") } ?: return null
        return VerificationDiagnostic(stage, source,
            if (source == VerificationCodeSource.SDK) (value?.opt("vendorCode") as? Number)?.toDouble()?.takeIf {
                it.isFinite() && it >= Int.MIN_VALUE && it <= Int.MAX_VALUE && it % 1.0 == 0.0
            }?.toInt() else null,
            value?.optString("carrier"))
    }

    private fun send(method: String) { if (!disposed) toNative(false, method, "{}", null, false) }
    private fun disposeCallbacks() { callbacks.toList().forEach(::removeCallback); callbacks.clear() }
    /** 终止页面桥，发送一次关闭并撤销全部回调；与 close 共用幂等入口。 */
    fun dispose() { if (!disposed) { generation++; send("close"); disposed = true; disposeCallbacks() } }
    companion object {
        /** 与原生模块注册名保持一致。 */
        const val NAME = "GycJVerificationModule"
    }
}
