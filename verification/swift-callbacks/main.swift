import Foundation
import UIKit

let presenter = UIViewController()
let client = JVerificationNativeClient(appKey: "key", production: false,
    presenter: { presenter }, uiConfig: { JVUIConfig() })
func drain() { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
var denied = false
client.authenticate(consentGranted: false) { denied = $0.code == -10 }
precondition(denied && JVERIFICATIONService.setupCalls == 0)

var interrupted: JVerificationNativeClient!
interrupted = JVerificationNativeClient(appKey: "key", production: false,
    presenter: { presenter }, uiConfig: { JVUIConfig() },
    configureBeforeInit: { interrupted.revokeConsent() })
var interruptedCodes: [Int] = []
interrupted.initialize(consentGranted: true) { interruptedCodes.append($0.code) }
precondition(interruptedCodes == [6002] && JVERIFICATIONService.setupCalls == 0,
    "Revoking consent in configureBeforeInit must prevent setup")
interrupted.close()

JVERIFICATIONService.setupCode = nil
let first = JVerificationNativeClient(appKey: "key", production: false,
    presenter: { presenter }, uiConfig: { JVUIConfig() })
var setupCodes: [Int] = []
first.initialize(consentGranted: true) { setupCodes.append($0.code) }
first.cancel()
let canceledReply = JVERIFICATIONService.setupReply
RunLoop.main.run(until: Date().addingTimeInterval(10.1))
first.initialize(consentGranted: true) { setupCodes.append($0.code) }
precondition(JVERIFICATIONService.setupCalls == 2 && setupCodes == [6002],
    "An abandoned SDK setup must expire even if its caller canceled the timer")
canceledReply?(["code": 8000])
let staleReply = JVERIFICATIONService.setupReply
RunLoop.main.run(until: Date().addingTimeInterval(10.1))
precondition(setupCodes == [6002, -14] && staleReply != nil)
first.close()
var initFailure: JVerificationReply?
client.prepare(consentGranted: true) { initFailure = $0 }
staleReply?(["code": 8000])
drain()
precondition(JVERIFICATIONService.setupCalls == 3 && setupCodes == [6002, -14] && initFailure == nil,
    "A late setup result must not complete the next owner's retry")
JVERIFICATIONService.setupReply?(["code": 2005])
drain()
precondition(initFailure?.code == 2005 && initFailure?.diagnostic?.stage == .initialize)
precondition(initFailure?.diagnostic?.codeSource == .sdk && initFailure?.diagnostic?.vendorCode == 2005)
JVERIFICATIONService.setupCode = 8000
JVERIFICATIONService.reply = ["code": 6000, "loginToken": "direct-token", "operator": "CM"]
var authenticated = false
client.authenticate(consentGranted: true) { authenticated = $0.token == "direct-token" }
drain()
precondition(authenticated && JVERIFICATIONService.setupCalls == 4,
    "Direct authenticate must initialize before authorization without a host wrapper")
client.revokeConsent()
authenticated = false
client.authenticate(consentGranted: true) { authenticated = $0.token == "direct-token" }
drain()
precondition(authenticated && JVERIFICATIONService.setupCalls == 4,
    "Explicit consent must allow retry without another SDK setup")
JVERIFICATIONService.preReply = ["code": 7000, "operator": "CT"]
client.prepare(consentGranted: true) {
    precondition($0.diagnostic?.stage == .preLogin && $0.diagnostic?.codeSource == .sdk)
    precondition($0.diagnostic?.vendorCode == 7000 && $0.diagnostic?.carrier == "CT")
}
drain()
JVERIFICATIONService.reply = ["code": 2005, "content": "raw secret", "operator": "raw-carrier"]
client.authenticate(consentGranted: true) {
    precondition($0.code == 2005 && $0.token == nil)
    precondition($0.diagnostic?.stage == .loginAuth && $0.diagnostic?.codeSource == .sdk)
    precondition($0.diagnostic?.vendorCode == 2005 && $0.diagnostic?.carrier == nil && $0.diagnostic?.carrierCode == nil)
    precondition(!$0.description.contains("secret"))
}
drain()
JVERIFICATIONService.preReply = nil
var timeout: JVerificationReply?
client.preLogin { timeout = $0 }
RunLoop.main.run(until: Date().addingTimeInterval(10.1))
precondition(timeout?.code == -14 && timeout?.diagnostic?.stage == .preLogin)
precondition(timeout?.diagnostic?.codeSource == .gy && timeout?.diagnostic?.vendorCode == nil)
JVERIFICATIONService.latePreReply?(["code": 7000]); drain()
precondition(timeout?.code == -14, "Late SDK result must not replace GY timeout")
for token in ["", " \t\n", "\u{00a0}\u{2003}", " token "] {
    JVERIFICATIONService.reply = ["code": 6000, "loginToken": token]
    var received = false
    JVERIFICATIONService.reply["operator"] = "CM"
    client.authenticate(consentGranted: true) {
        received = true
        precondition($0.diagnostic?.carrier == "CM" && $0.diagnostic?.stage == .loginAuth)
        precondition($0.token == (token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : token))
        precondition(!$0.description.contains("token"))
    }
    drain()
    precondition(received)
}
JVERIFICATIONService.reply = ["code": 6001, "loginToken": "secret"]
client.authenticate(consentGranted: true) { precondition($0.token == nil) }
drain()
JVERIFICATIONService.reply = ["code": 6000, "loginToken": "late-token"]
var canceledResults: [Int] = []
client.authenticate(consentGranted: true) { canceledResults.append($0.code) }
var busyCode: Int?
client.authenticate(consentGranted: true) { busyCode = $0.code }
precondition(busyCode == -11)
client.cancel()
drain()
precondition(canceledResults == [6002], "Cancellation must finish once and reject the queued token")
client.close()
var closedCode: Int?
client.authenticate(consentGranted: true) { closedCode = $0.code }
precondition(closedCode == -12)

for cancelInPresenter in [true, false] {
    interrupted = JVerificationNativeClient(appKey: "key", production: false,
        presenter: {
            if cancelInPresenter { interrupted.close() }
            return presenter
        }, uiConfig: {
            if !cancelInPresenter { interrupted.revokeConsent() }
            return JVUIConfig()
        })
    let uiCalls = JVERIFICATIONService.customUICalls
    let loginCalls = JVERIFICATIONService.loginCalls
    interruptedCodes = []
    interrupted.authenticate(consentGranted: true) { interruptedCodes.append($0.code) }
    drain()
    precondition(interruptedCodes == [6002] && JVERIFICATIONService.customUICalls == uiCalls &&
        JVERIFICATIONService.loginCalls == loginCalls, "Interrupted requests must not configure or open SDK UI")
    interrupted.close()
}
print("Swift authentication initialization, consent retry, BUSY, cancel, late token, close and token policy passed")
