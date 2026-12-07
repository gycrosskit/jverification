package io.github.gycrosskit.jverification.kuikly

import com.tencent.kuikly.core.nvi.serialization.json.JSONObject
import io.github.gycrosskit.jverification.*
import kotlin.test.*

class JVerificationModuleTest {
    @Test fun closeAndDisposeShareOneNativeCloseAndDiscardLateCredentials() {
        val module = JVerificationModule()
        var opened = 0
        val statuses = mutableListOf<VerificationStatus>()
        module.authenticate({ opened++ }) { statuses += it.status }
        val late = module.calls.single()
        assertEquals(1, module.liveCallbacks.size)
        module.close()
        module.dispose()
        module.close()
        assertEquals(1, module.calls.count { it.method == "close" })
        assertTrue(module.liveCallbacks.isEmpty())
        late.deliver(JSONObject().apply { put("event", "opened") })
        late.deliver(JSONObject().apply { put("status", "TOKEN"); put("token", "secret") })
        assertEquals(0, opened)
        assertTrue(statuses.isEmpty())
        module.initialize { statuses += it.status }
        assertEquals(listOf(VerificationStatus.CLOSED), statuses)
        assertEquals(2, module.calls.size)
    }

    @Test fun blankTokenFailsAndOpenedEventDoesNotEndAuthentication() {
        val module = JVerificationModule()
        val events = mutableListOf<String>()
        module.authenticate({ events += "opened" }) { events += it.status.name }
        val call = module.calls.single()
        repeat(2) { call.deliver(JSONObject().apply { put("event", "opened") }) }
        assertEquals(listOf("opened"), events)
        assertEquals(1, module.liveCallbacks.size)
        call.deliver(JSONObject().apply { put("status", "TOKEN"); put("token", " ") })
        assertEquals(listOf("opened", "FAILED"), events)
        assertTrue(module.liveCallbacks.isEmpty())
        call.deliver(JSONObject().apply { put("status", "TOKEN"); put("token", "secret") })
        assertEquals(2, events.size)
        module.dispose()
    }
    @Test fun optionalDiagnosticRoundTripAndOldReceiverFallback() {
        val module = JVerificationModule()
        var result: VerificationResult? = null
        module.preLogin { result = it }
        module.calls.last().deliver(JSONObject().apply {
            put("status", "FAILED"); put("code", 2005)
            put("diagnostic", JSONObject().apply {
                put("stage", "INITIALIZE"); put("codeSource", "SDK"); put("vendorCode", 2005)
                put("carrier", "raw-secret"); put("content", "secret"); put("carrierCode", "unverified")
            })
        })
        assertEquals(VerificationStage.INITIALIZE, result?.diagnostic?.stage)
        assertEquals(VerificationCodeSource.SDK, result?.diagnostic?.codeSource)
        assertEquals(2005, result?.diagnostic?.vendorCode)
        assertNull(result?.diagnostic?.carrier)
        assertNull(result?.diagnostic?.carrierCode)
        module.initialize { result = it }
        module.calls.last().deliver(JSONObject().apply { put("status", "READY"); put("code", 8000) })
        assertNull(result?.diagnostic)
        module.dispose()
    }

}
