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
    static var setupCode = 8000
    static var preReply: [String: Any]? = ["code": 7000]
    static var latePreReply: (([String: Any]) -> Void)?
    static func setup(with config: JVAuthConfig) { setupCalls += 1; config.authBlock?(["code": setupCode]) }
    static func checkVerifyEnable() -> Bool { true }
    static func preLogin(_ timeout: Int, completion: @escaping ([String: Any]) -> Void) { latePreReply = completion; if let preReply { completion(preReply) } }
    static func customUI(with config: JVUIConfig) {}
    static func getAuthorizationWith(_ controller: UIViewController, hide: Bool, animated: Bool,
                                    timeout: Int, completion: ([String: Any]) -> Void,
                                    actionBlock: (Int, [String: Any]) -> Void) { completion(reply) }
    static func dismissLoginController(animated: Bool, completion: () -> Void) { completion() }
    static func clearPreLoginCache() {}
}
