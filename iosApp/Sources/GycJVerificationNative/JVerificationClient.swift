import Foundation
import UIKit

public enum JVerificationStage: String { case initialize = "INITIALIZE", preLogin = "PRE_LOGIN", loginAuth = "LOGIN_AUTH" }
public enum JVerificationCodeSource: String { case sdk = "SDK", gy = "GY" }

/// 受控诊断投影；不承载厂商 content、token 或原始字典。
public struct JVerificationDiagnostic {
    public let stage: JVerificationStage
    public let codeSource: JVerificationCodeSource
    public let vendorCode: Int?
    public let carrier: String?
    /// 当前锁定 SDK 未核实稳定结构化来源，保持 nil。
    public var carrierCode: Int? { nil }
    public init(stage: JVerificationStage, codeSource: JVerificationCodeSource, vendorCode: Int? = nil, carrier: String? = nil) {
        self.stage = stage; self.codeSource = codeSource
        self.vendorCode = codeSource == .sdk ? vendorCode : nil
        self.carrier = ["CM", "CU", "CT"].contains(carrier ?? "") ? carrier : nil
    }
    public var bridgeValue: [String: Any] {
        var value: [String: Any] = ["stage": stage.rawValue, "codeSource": codeSource.rawValue]
        value["vendorCode"] = vendorCode; value["carrier"] = carrier
        return value
    }
}

/// 厂商回执；description 仅保留 code，token 不写日志或持久化。
public struct JVerificationReply: CustomStringConvertible {
    /// 厂商结果码或组件负值：同意 -10、忙 -11、关闭 -12、不支持 -13、超时 -14。
    public let code: Int
    /// 6000 成功时的短期敏感换票凭据；交给宿主后端，其他结果为 nil。
    public let token: String?
    /// 厂商运营商标识，可为空，不代表登录身份。
    public let carrier: String?
    public let diagnostic: JVerificationDiagnostic?
    public init(code: Int, token: String?, carrier: String?, diagnostic: JVerificationDiagnostic? = nil) {
        self.code = code; self.token = token; self.carrier = carrier; self.diagnostic = diagnostic
    }
    /// 脱敏日志说明，不包含 token 或 carrier。
    public var description: String { "JVerificationReply(code=\(code))" }
}

/// 主线程、进程唯一实例。Token 交给宿主后端，不写日志、不持久化。
public final class JVerificationNativeClient {
    /// Main 上的唯一结果回调。
    public typealias Completion = (JVerificationReply) -> Void
    private static weak var owner: JVerificationNativeClient?
    private static var initializedKey: String?
    // 调用方取消会清理自己的计时器，进程级 setup 仍需独立过期，并隔离重试前的迟到回调。
    private static var setupDeadline: DispatchTime?
    private static var initialized = false
    private static var waiters: [UUID: (Int?) -> Void] = [:]
    private let appKey: String
    private let production: Bool
    private let presenter: () -> UIViewController?
    private let uiConfig: () -> JVUIConfig
    private let configureBeforeInit: () -> Void
    private var pending: Completion?
    private var timer: DispatchWorkItem?
    private var generation = 0
    private var consent = false
    private var closed = false
    private var loginActive = false
    private var activeStage: JVerificationStage = .initialize
    private let waiterID = UUID()

    /// Main 使用；宿主提供可见 presenter、品牌 UI 和首次初始化前的采集开关。production 由发布环境决定。
    public init(appKey: String, production: Bool,
                presenter: @escaping () -> UIViewController?,
                uiConfig: @escaping () -> JVUIConfig,
                configureBeforeInit: @escaping () -> Void = {}) {
        precondition(!appKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        self.appKey = appKey
        self.production = production
        self.presenter = presenter
        self.uiConfig = uiConfig
        self.configureBeforeInit = configureBeforeInit
    }

    /// 明确同意后初始化并预取号；不展示授权页。
    public func prepare(consentGranted: Bool, completion: @escaping Completion) {
        initialize(consentGranted: consentGranted) { [weak self] result in
            if result.code == 0 || result.code == 8000 { self?.preLogin(completion: completion) }
            else { completion(result) }
        }
    }

    /// 同意之后初始化 SDK；拒绝同意会取消等待并清除缓存，最长等待 10 秒。
    public func initialize(consentGranted: Bool, completion: @escaping Completion) {
        precondition(Thread.isMainThread)
        if !consentGranted { revokeConsent(); completion(reply(-10)); return }
        consent = true
        guard let attempt = begin(stage: .initialize, timeout: 10, completion: completion) else { return }
        if Self.initialized { finish(reply(8000), attempt: attempt); return }
        Self.waiters[waiterID] = { [weak self] code in
            guard let self = self else { return }
            self.finish(self.reply(code ?? -1, stage: .initialize, source: .sdk, vendorCode: code), attempt: attempt)
        }
        if let deadline = Self.setupDeadline, DispatchTime.now() < deadline { return }
        configureBeforeInit()
        // 宿主闭包可同步撤销同意或换用新实例，确认仍有效后再占用进程级 setup。
        guard isActive(attempt) else { return }
        let setupDeadline = DispatchTime.now() + 10
        Self.setupDeadline = setupDeadline
        Self.initializedKey = appKey
        let config = JVAuthConfig()
        config.appKey = appKey
        config.isProduction = production
        config.timeout = 10_000
        config.authBlock = { result in
            let code = (result["code"] as? NSNumber)?.intValue
            DispatchQueue.main.async {
                guard Self.setupDeadline == setupDeadline else { return }
                Self.setupDeadline = nil
                Self.initialized = code == 0 || code == 8000
                let callbacks = Array(Self.waiters.values)
                Self.waiters.removeAll()
                callbacks.forEach { $0(code) }
            }
        }
        JVERIFICATIONService.setup(with: config)
    }

    /// 同意与初始化已成功时预取号；不展示页面，最长等待 10 秒。
    public func preLogin(completion: @escaping Completion) {
        guard let attempt = begin(stage: .preLogin, timeout: 10, completion: completion) else { return }
        guard consent && Self.initialized && JVERIFICATIONService.checkVerifyEnable() else {
            finish(reply(-13), attempt: attempt); return
        }
        JVERIFICATIONService.preLogin(10_000) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.finish(self.reply((result["code"] as? NSNumber)?.intValue ?? -1, stage: .preLogin, source: .sdk, vendorCode: (result["code"] as? NSNumber)?.intValue, carrier: result["operator"] as? String), attempt: attempt)
            }
        }
    }

    /// Main 同意后自动初始化并授权；初始化最多 10 秒，授权最多 120 秒，opened 不结束等待。
    public func authenticate(consentGranted: Bool, opened: @escaping () -> Void = {}, completion: @escaping Completion) {
        precondition(Thread.isMainThread)
        if !consentGranted { revokeConsent(); completion(reply(-10)); return }
        if !Self.initialized {
            initialize(consentGranted: true) { [weak self] result in
                guard let self else { return }
                if result.code == 0 || result.code == 8000 {
                    self.authenticate(consentGranted: true, opened: opened, completion: completion)
                } else { completion(result) }
            }
            return
        }
        consent = true
        guard let attempt = begin(stage: .loginAuth, timeout: 120, completion: completion) else { return }
        guard consent && Self.initialized && JVERIFICATIONService.checkVerifyEnable(),
              let controller = presenter(), controller.viewIfLoaded?.window != nil else {
            finish(reply(-13), attempt: attempt); return
        }
        guard isActive(attempt) else { return }
        let config = uiConfig()
        guard isActive(attempt) else { return }
        JVERIFICATIONService.customUI(with: config)
        loginActive = true
        var didOpen = false
        JVERIFICATIONService.getAuthorizationWith(controller, hide: true, animated: true,
            timeout: 15_000, completion: { [weak self] result in
                DispatchQueue.main.async {
                    guard let self = self, self.generation == attempt else { return }
                    self.loginActive = false
                    let code = (result["code"] as? NSNumber)?.intValue
                    let token = result["loginToken"] as? String
                    self.finish(JVerificationReply(code: code ?? -1,
                        token: code == 6000 && token?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? token : nil,
                        carrier: result["operator"] as? String,
                        diagnostic: JVerificationDiagnostic(stage: .loginAuth, codeSource: .sdk, vendorCode: code, carrier: result["operator"] as? String)), attempt: attempt)
                }
            }, actionBlock: { [weak self] type, _ in
                DispatchQueue.main.async {
                    guard let self = self, self.isActive(attempt), self.loginActive else { return }
                    if type == 1 { self.loginActive = false }
                    if type == 2 && !didOpen { didOpen = true; opened() }
                }
            })
    }

    /// Main 上终止等待、取消定时器并关闭本实例授权页；迟到 SDK 结果不会再交付。
    public func cancel() {
        precondition(Thread.isMainThread)
        generation += 1
        Self.waiters.removeValue(forKey: waiterID)
        timer?.cancel(); timer = nil
        if Self.owner === self && loginActive {
            JVERIFICATIONService.dismissLoginController(animated: false, completion: {})
        }
        loginActive = false
        let callback = pending; pending = nil
        callback?(reply(6002))
    }

    /// Main 上仅清除本实例拥有的进程 SDK 缓存。
    public func clearPreLoginCache() {
        precondition(Thread.isMainThread)
        if Self.owner === self { JVERIFICATIONService.clearPreLoginCache() }
    }

    /// Main 撤销同意、取消等待并清空预取号缓存。
    public func revokeConsent() { consent = false; cancel(); clearPreLoginCache() }
    /// Main 永久关闭并让出进程所有权；不可重开。
    public func close() {
        precondition(Thread.isMainThread)
        closed = true; revokeConsent()
        if Self.owner === self { Self.owner = nil }
    }

    private func begin(stage: JVerificationStage, timeout: TimeInterval, completion: @escaping Completion) -> Int? {
        precondition(Thread.isMainThread)
        if closed { completion(reply(-12, stage: stage)); return nil }
        if !consent { completion(reply(-10, stage: stage)); return nil }
        if pending != nil || (Self.owner != nil && Self.owner !== self) ||
            (Self.initializedKey != nil && Self.initializedKey != appKey) {
            completion(reply(-11, stage: stage)); return nil
        }
        Self.owner = self
        activeStage = stage
        pending = completion
        generation += 1
        let attempt = generation
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.isActive(attempt) else { return }
            if stage == .initialize { Self.setupDeadline = nil }
            let callback = self.pending; self.pending = nil
            self.cancel()
            callback?(self.reply(-14))
        }
        timer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + timeout, execute: work)
        return attempt
    }

    private func isActive(_ attempt: Int) -> Bool {
        Self.owner === self && !closed && consent && generation == attempt && pending != nil
    }

    private func finish(_ result: JVerificationReply, attempt: Int) {
        guard isActive(attempt) else { return }
        timer?.cancel(); timer = nil
        let callback = pending; pending = nil
        callback?(result)
    }

    private func reply(_ code: Int, stage: JVerificationStage? = nil, source: JVerificationCodeSource = .gy, vendorCode: Int? = nil, carrier: String? = nil) -> JVerificationReply {
        JVerificationReply(code: code, token: nil, carrier: carrier,
            diagnostic: JVerificationDiagnostic(stage: stage ?? activeStage, codeSource: source, vendorCode: vendorCode, carrier: carrier))
    }
}
