const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const ts = require(process.env.TYPESCRIPT_PATH || '/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/ets/build-tools/ets-loader/node_modules/typescript');
const source = fs.readFileSync(path.join(__dirname, '../ohos/jverification-native/src/main/ets/GycJVerificationService.ets'), 'utf8');
const exportsObject = {}, timers = new Map(), checks = [], logins = [];
let preCode = 7000, holdPre = false, preCallback;
let configured = 0, initCallback, initialized = false, initCalls = 0, preCalls = 0, dismissed = 0, cleared = 0, timerID = 0;
const sdk = {
  init(_, key, callback) { initCalls++; initCallback = callback; },
  isInitSuccess() { return initialized; },
  checkVerifyEnable() { return new Promise(resolve => checks.push(resolve)); },
  prelogin(callback) { preCalls++; preCallback = callback; if (!holdPre) callback(preCode); },
  setCustomUIWithConfig() { configured++; },
  loginAuth(settings, callback) { logins.push({ callback, event: settings.authPageEventListener }); },
  dismissLoginAuthActivity() { dismissed++; },
  clearPreLoginCache() { cleared++; },
};
vm.runInNewContext(ts.transpileModule(source, { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }).outputText, {
  exports: exportsObject,
  require(name) { if (name === '@jg/verify') return { JVerificationInterface: sdk, JVerificationLoginSettings: class {} }; throw Error(name); },
  setTimeout(fn) { timers.set(++timerID, fn); return timerID; },
  clearTimeout(id) { timers.delete(id); }, Promise, Error,
});
const settle = async () => { for (let i = 0; i < 20; i++) await Promise.resolve(); };
const Service = exportsObject.GycJVerificationService;
const make = () => new Service({}, 'host-key', () => ({}), {}, () => ({}));
(async () => {
  const revokedInit = new Service({}, 'unused-key', () => ({}), {}, () => ({}), () => revokedInit.revokeConsent());
  assert.equal((await revokedInit.initialize(true)).status, 'CANCELED');
  assert.equal(initCalls, 0);
  revokedInit.close();
  const failedInit = make();
  const initFailure = failedInit.prepare(true); initCallback(2005);
  const initDiagnostic = await initFailure;
  assert.equal(initDiagnostic.status, 'FAILED');
  assert.equal(initDiagnostic.diagnostic.stage, 'INITIALIZE');
  assert.equal(initDiagnostic.diagnostic.codeSource, 'SDK');
  assert.equal(initDiagnostic.diagnostic.vendorCode, 2005);
  assert.equal(preCalls, 0); failedInit.close();
  const first = make(), other = make();
  assert.equal((await first.prepare(false)).status, 'CONSENT_REQUIRED');
  assert.equal((await first.preLogin()).status, 'CONSENT_REQUIRED');
  assert.equal(initCalls, 1);
  const initializing = first.prepare(true);
  assert.equal((await other.initialize(true)).status, 'BUSY');
  other.close();
  first.revokeConsent();
  assert.equal((await initializing).status, 'CANCELED');
  initialized = true; initCallback(8000); await settle();
  assert.equal(preCalls, 0);
  first.close();
  for (const source of ['uiConfig', 'uiContext']) {
    const page = new Service({}, 'host-key', () => {
      if (source === 'uiContext') page.close();
      return {};
    }, {}, () => {
      if (source === 'uiConfig') page.revokeConsent();
      return {};
    });
    const result = page.authenticate(true);
    await settle(); checks.shift()(true); await settle();
    assert.equal((await result).status, 'CANCELED');
    assert.equal(logins.length, 0, source);
    assert.equal(configured, 0, source);
    page.close();
  }
  const service = make();
  const preload = service.prepare(true); await settle();
  service.revokeConsent(); checks.shift()(true); await settle();
  assert.equal((await preload).status, 'CANCELED');
  assert.equal(preCalls, 0);
  const canceledGap = service.authenticate(true);
  queueMicrotask(() => service.cancel());
  assert.equal((await canceledGap).status, 'CANCELED');
  assert.equal(checks.length, 0);
  const revokedGap = service.authenticate(true);
  queueMicrotask(() => service.revokeConsent());
  assert.equal((await revokedGap).status, 'CANCELED');
  assert.equal(checks.length, 0);
  const ready = service.prepare(true); await settle(); checks.shift()(true);
  const prepared = await ready;
  assert.equal(prepared.status, 'READY');
  assert.equal(prepared.diagnostic.stage, 'PRE_LOGIN');
  assert.equal(prepared.diagnostic.codeSource, 'SDK');
  preCode = 2005;
  const preFailure = service.prepare(true); await settle(); checks.shift()(true);
  const preFailed = await preFailure;
  assert.equal(preFailed.diagnostic.vendorCode, 2005);
  assert.equal(preFailed.diagnostic.stage, 'PRE_LOGIN');
  preCode = 7000;
  holdPre = true;
  const preTimeout = service.prepare(true); await settle(); checks.shift()(true); await settle();
  [...timers.values()][0]();
  const preTimedOut = await preTimeout;
  assert.equal(preTimedOut.status, 'TIMEOUT');
  assert.equal(preTimedOut.diagnostic.stage, 'PRE_LOGIN');
  assert.equal(preTimedOut.diagnostic.codeSource, 'GY');
  assert.equal(preTimedOut.diagnostic.vendorCode, undefined);
  preCallback(7000); holdPre = false; await settle();
  assert.equal(logins.length, 0);
  let lateOpened = 0;
  const auth = service.authenticate(true, () => lateOpened++); await settle(); checks.shift()(true); await settle();
  const stale = logins.shift();
  service.revokeConsent();
  assert.equal((await auth).status, 'CANCELED');
  stale.event(2); stale.callback(6000, 'secret-token', 'carrier'); await settle();
  assert.equal(dismissed, 1);
  assert.equal(lateOpened, 0);
  for (const code of [6000, 6002, 6001, 2005]) {
    const events = [];
    const result = service.authenticate(true, () => events.push('opened'));
    await settle(); checks.shift()(true); await settle();
    const login = logins.shift();
    assert.deepEqual(events, []);
    login.event(3); login.event(2); login.event(2);
    assert.deepEqual(events, ['opened']);
    let completed = false; result.then(() => completed = true); await settle();
    assert.equal(completed, false);
    login.callback(code, 'secret-token', code === 6000 ? 'CM' : 'raw-carrier');
    const reply = await result;
    assert.equal(reply.diagnostic.stage, 'LOGIN_AUTH');
    assert.equal(reply.diagnostic.codeSource, 'SDK');
    assert.equal(reply.diagnostic.vendorCode, code);
    assert.equal(reply.diagnostic.carrier, undefined);
    assert.equal(reply.diagnostic.carrierCode, undefined);
    assert.equal(JSON.stringify(reply.diagnostic).includes('secret'), false);
    events.push(reply.status); login.event(2);
    assert.deepEqual(events, ['opened', code === 6000 ? 'TOKEN' : code === 6002 ? 'CANCELED' : 'FAILED']);
  }
  const failedEvents = [];
  const failure = service.authenticate(true, () => failedEvents.push('opened'));
  await settle(); checks.shift()(true); await settle();
  const failedLogin = logins.shift();
  failedLogin.callback(6001, '', 'carrier');
  assert.equal((await failure).status, 'FAILED'); failedLogin.event(2);
  assert.deepEqual(failedEvents, []);
  const closedPage = service.authenticate(true, () => failedEvents.push('opened'));
  await settle(); checks.shift()(true); await settle();
  const closedLogin = logins.shift();
  closedLogin.event(1); closedLogin.event(2); closedLogin.callback(6002, '', '');
  assert.equal((await closedPage).status, 'CANCELED');
  assert.deepEqual(failedEvents, []);
  const timeout = service.authenticate(true, () => failedEvents.push('opened')); await settle(); checks.shift()(true); await settle();
  [...timers.values()][0]();
  const timedOut = await timeout;
  assert.equal(timedOut.status, 'TIMEOUT');
  assert.equal(timedOut.diagnostic.stage, 'LOGIN_AUTH');
  assert.equal(timedOut.diagnostic.codeSource, 'GY');
  assert.equal(timedOut.diagnostic.vendorCode, undefined);
  logins.shift().event(2);
  assert.deepEqual(failedEvents, []);
  const closing = service.authenticate(true, () => failedEvents.push('opened'));
  await settle(); checks.shift()(true); await settle();
  const closeLogin = logins.shift();
  service.close();
  assert.equal((await closing).status, 'CANCELED'); closeLogin.event(2);
  assert.deepEqual(failedEvents, []);
  assert.equal((await service.prepare(true)).status, 'CLOSED');
  assert.equal(timers.size, 0);
  assert.ok(cleared > 0);
  // 页面销毁时 UIContext 或 SDK 清理可能失败，不能挂住原请求或阻塞下一页。
  const broken = make();
  let interrupted;
  broken.authenticate(true).then(reply => { interrupted = reply.status; });
  await settle(); checks.shift()(true); await settle();
  const late = logins.shift();
  const { dismissLoginAuthActivity, clearPreLoginCache } = sdk;
  sdk.dismissLoginAuthActivity = () => { throw Error('page gone'); };
  sdk.clearPreLoginCache = () => { throw Error('cache unavailable'); };
  broken.close();
  Object.assign(sdk, { dismissLoginAuthActivity, clearPreLoginCache });
  late.callback(6000, 'test', '');
  await settle();
  assert.equal(interrupted, 'CANCELED');
  assert.equal(timers.size, 0);
  const replacement = make();
  assert.equal((await replacement.initialize(true)).status, 'READY');
  replacement.close();
  const moduleSource = fs.readFileSync(path.join(__dirname, '../ohos/jverification-native/src/main/ets/GycJVerificationModule.ets'), 'utf8');
  const moduleExports = {};
  vm.runInNewContext(ts.transpileModule(moduleSource, { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }).outputText, {
    exports: moduleExports,
    require(name) {
      if (name === '@kuikly-open/render') return { KuiklyRenderBaseModule: class { onDestroy() {} } };
      if (name === './GycJVerificationService') return exportsObject;
      throw Error(name);
    }, Promise, JSON,
  });
  const bridge = new moduleExports.GycJVerificationModule(make());
  const messages = [];
  bridge.call('authenticate', '{"consentGranted":true}', reply => messages.push(reply.event || reply.status));
  await settle(); checks.shift()(true); await settle();
  const bridgeLogin = logins.shift();
  bridgeLogin.event(2); bridgeLogin.event(2);
  assert.deepEqual(messages, ['opened']);
  bridgeLogin.callback(6000, 'secret-token', 'carrier'); await settle();
  assert.deepEqual(messages, ['opened', 'TOKEN']);
  bridgeLogin.event(2); assert.deepEqual(messages, ['opened', 'TOKEN']);
  bridge.call('authenticate', '{"consentGranted":true}', reply => messages.push(reply.event || reply.status));
  await settle(); checks.shift()(true); await settle();
  const detached = logins.shift();
  bridge.call('cancel', '{}', null); detached.event(2); detached.callback(6000, 'secret-token', 'carrier');
  await settle(); assert.deepEqual(messages, ['opened', 'TOKEN']);
  bridge.call('authenticate', '{"consentGranted":true}', reply => messages.push(reply.event || reply.status));
  await settle(); checks.shift()(true); await settle();
  const destroyed = logins.shift(); bridge.onDestroy(); destroyed.event(2);
  destroyed.callback(6000, 'secret-token', 'carrier'); await settle();
  assert.deepEqual(messages, ['opened', 'TOKEN']);
  assert.equal(timers.size, 0);
  // 原生已完成、桥尚未交付时撤销同意，不能把旧 Token 送回页面。
  for (const method of ['initialize', 'authenticate']) {
    const native = make();
    const page = new moduleExports.GycJVerificationModule(native);
    const received = [];
    const authenticate = native.authenticate.bind(native);
    native.authenticate = (...args) => authenticate(...args).then(reply => {
      if (reply.status === 'TOKEN') {
        page.call(method, '{"consentGranted":false}', value => received.push(value.status));
      }
      return reply;
    });
    page.call('authenticate', '{"consentGranted":true}', value => received.push(value.status));
    await settle(); checks.shift()(true); await settle();
    logins.shift().callback(6000, 'test', '');
    await settle();
    assert.deepEqual(received, ['CONSENT_REQUIRED']);
    page.onDestroy();
  }
  // 参数解析失败不应触发 SDK；明确 false/非 Boolean 的同意均不能开始认证。
  const malformed = new moduleExports.GycJVerificationModule(make());
  const malformedReplies = [];
  const loginCount = logins.length;
  malformed.call('authenticate', '{bad', reply => malformedReplies.push(reply.status));
  malformed.call('authenticate', '{"consentGranted":1}', reply => malformedReplies.push(reply.status));
  await settle();
  assert.ok(malformedReplies.includes('FAILED'));
  assert.ok(malformedReplies.includes('CONSENT_REQUIRED'));
  assert.equal(logins.length, loginCount);
  assert.equal(checks.length, 0);
  malformed.onDestroy();
  assert.equal(timers.size, 0);
  console.log('OHOS consent, owner, opened once, final-result order, failed launch, late events, timeout and close passed');
})().catch(error => { console.error(error); process.exitCode = 1; });
