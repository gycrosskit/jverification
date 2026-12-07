import Foundation
public struct JVerificationDiagnostic {
    public let bridgeValue: [String: Any]
}
public struct JVerificationReply {
    public let code: Int; public let token: String?; public let carrier: String?
    public let diagnostic: JVerificationDiagnostic?
    init(code: Int, token: String?, carrier: String?, diagnostic: JVerificationDiagnostic? = nil) {
        self.code = code; self.token = token; self.carrier = carrier; self.diagnostic = diagnostic
    }
}
public final class JVerificationNativeClient {
    public typealias Completion = (JVerificationReply) -> Void
    var reply: Completion?; var opened: (() -> Void)?; var closes = 0; var cancels = 0; var revokes = 0; var starts = 0
    public func initialize(consentGranted: Bool, completion: @escaping Completion) { precondition(Thread.isMainThread); starts += 1; reply = completion }
    public func preLogin(completion: @escaping Completion) { precondition(Thread.isMainThread); reply = completion }
    public func authenticate(consentGranted: Bool, opened: @escaping () -> Void, completion: @escaping Completion) { precondition(Thread.isMainThread); starts += 1; self.opened = opened; reply = completion }
    public func cancel() { precondition(Thread.isMainThread); cancels += 1 }
    public func revokeConsent() { revokes += 1; cancel() }
    public func close() { precondition(Thread.isMainThread); closes += 1; revokeConsent() }
}
