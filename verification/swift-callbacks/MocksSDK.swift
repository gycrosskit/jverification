import Foundation
import UIKit

public final class JVUIConfig {}
final class JVAuthConfig {
    var appKey = ""
    var isProduction = false
    var timeout = 0
    var authBlock: (([String: Any]) -> Void)?
}
enum JVERIFICATIONService {
    static var reply: [String: Any] = [:]
    static var setupCalls = 0
    static var setupCode: Int? = 8000
    static var setupReply: (([String: Any]) -> Void)?
    static var customUICalls = 0
    static var loginCalls = 0
    static var preReply: [String: Any]? = ["code": 7000]
    static var latePreReply: (([String: Any]) -> Void)?
    static func setup(with config: JVAuthConfig) {
        setupCalls += 1
        setupReply = config.authBlock
        if let setupCode { setupReply?(["code": setupCode]) }
    }
    static func checkVerifyEnable() -> Bool { true }
    static func preLogin(_ timeout: Int, completion: @escaping ([String: Any]) -> Void) { latePreReply = completion; if let preReply { completion(preReply) } }
    static func customUI(with config: JVUIConfig) { customUICalls += 1 }
    static func getAuthorizationWith(_ controller: UIViewController, hide: Bool, animated: Bool,
                                    timeout: Int, completion: ([String: Any]) -> Void,
                                    actionBlock: (Int, [String: Any]) -> Void) { loginCalls += 1; completion(reply) }
    static func dismissLoginController(animated: Bool, completion: () -> Void) { completion() }
    static func clearPreLoginCache() {}
}
