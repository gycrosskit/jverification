package io.github.gycrosskit.jverification

/** Swift 原生包不依赖宿主 Shared.framework；带诊断的闭包在原生结果边界保留实际阶段。 */
class IosJVerificationDriver(
    private val invokeNative: (String, () -> Unit, (Int, String?, String?, String?, String?, Int?, String?) -> Unit) -> Unit,
    private val cancelNative: () -> Unit,
    private val clearCacheNative: () -> Unit,
    private val closeNative: () -> Unit,
) : JVerificationDriver {
    /** 兼容旧三参闭包；缺少诊断时保留未知，不能按宿主调用名猜测 SDK 实际失败阶段。 */
    constructor(
        initializeNative: ((Int, String?, String?) -> Unit) -> Unit,
        preLoginNative: ((Int, String?, String?) -> Unit) -> Unit,
        authenticateNative: (() -> Unit, (Int, String?, String?) -> Unit) -> Unit,
        cancelNative: () -> Unit,
        clearCacheNative: () -> Unit,
        closeNative: () -> Unit,
    ) : this({ method, opened, callback ->
        val reply: (Int, String?, String?) -> Unit = { code, token, carrier -> callback(code, token, carrier, null, null, null, null) }
        when (method) {
            "initialize" -> initializeNative(reply)
            "preLogin" -> preLoginNative(reply)
            else -> authenticateNative(opened, reply)
        }
    }, cancelNative, clearCacheNative, closeNative)

    override fun initialize(callback: (VerificationResult) -> Unit) = invokeNative("initialize", {}, reply(callback, false))
    override fun preLogin(callback: (VerificationResult) -> Unit) = invokeNative("preLogin", {}, reply(callback, false))
    override fun authenticate(opened: () -> Unit, callback: (VerificationResult) -> Unit) = invokeNative("authenticate", opened, reply(callback, true))
    override fun cancel() = cancelNative()
    override fun clearPreLoginCache() = clearCacheNative()
    override fun close() = closeNative()

    private fun reply(callback: (VerificationResult) -> Unit, login: Boolean): (Int, String?, String?, String?, String?, Int?, String?) -> Unit =
        { code, token, carrier, stageName, sourceName, vendorCode, diagnosticCarrier ->
            val status = when {
                login && code == 6000 && !token.isNullOrBlank() -> VerificationStatus.TOKEN
                !login && code in listOf(0, 8000, 7000) -> VerificationStatus.READY
                code == 6002 -> VerificationStatus.CANCELED
                code == -10 -> VerificationStatus.CONSENT_REQUIRED
                code == -11 -> VerificationStatus.BUSY
                code == -12 -> VerificationStatus.CLOSED
                code == -13 -> VerificationStatus.UNSUPPORTED
                code == -14 -> VerificationStatus.TIMEOUT
                else -> VerificationStatus.FAILED
            }
            val stage = VerificationStage.entries.firstOrNull { it.name == stageName }
            val source = VerificationCodeSource.entries.firstOrNull { it.name == sourceName }
            val diagnostic = if (stage != null && source != null) VerificationDiagnostic(
                stage, source, vendorCode.takeIf { source == VerificationCodeSource.SDK }, diagnosticCarrier,
            ) else null
            callback(VerificationResult(status, code, token.takeIf { status == VerificationStatus.TOKEN }, carrier, diagnostic))
        }
}
