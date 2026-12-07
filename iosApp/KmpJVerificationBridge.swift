// 消费示例；将 JVerificationConsumer 改为宿主导出的 framework 名称。
import JVerificationConsumer
import GycJVerificationNative

func makeJVerificationDriver(_ native: JVerificationNativeClient) -> IosJVerificationDriver {
    IosJVerificationDriver(
        invokeNative: { method, opened, callback in
            let complete: JVerificationNativeClient.Completion = { result in
                let diagnostic = result.diagnostic
                _ = callback(KotlinInt(int: Int32(result.code)), result.token, result.carrier,
                    diagnostic?.stage.rawValue, diagnostic?.codeSource.rawValue,
                    diagnostic?.vendorCode.map { KotlinInt(int: Int32($0)) }, diagnostic?.carrier)
            }
            switch method {
            case "initialize": native.initialize(consentGranted: true, completion: complete)
            case "preLogin": native.preLogin(completion: complete)
            default: native.authenticate(consentGranted: true, opened: { _ = opened() }, completion: complete)
            }
        },
        cancelNative: { native.cancel() },
        clearCacheNative: { native.revokeConsent() },
        closeNative: { native.close() }
    )
}
