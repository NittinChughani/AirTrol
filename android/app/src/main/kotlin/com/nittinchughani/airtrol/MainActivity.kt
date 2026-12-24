package com.nittinchughani.airtrol

import android.hardware.ConsumerIrManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val manager = getSystemService(CONSUMER_IR_SERVICE) as? ConsumerIrManager
        val messenger = engine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "airtrol/infrared",
            io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()).setMethodCallHandler { call, result ->
            try {
                val available = manager?.hasIrEmitter() == true
                when (call.method) {
                    "available" -> result.success(available)
                    "send", "sendProfile" -> {
                        val args = call.arguments as? Map<*, *>
                        val hz = if (call.method == "send") 38000 else args?.get("hz") as? Int ?: 0
                        val supported = hz in 30000..56000 &&
                            manager?.carrierFrequencies?.any { hz in it.minFrequency..it.maxFrequency } == true
                        val pulses = (if (call.method == "send") call.arguments else args?.get("times")) as? List<*>
                        val times = pulses?.mapNotNull { it as? Int }
                        if (!available || !supported || times == null || times.size != pulses.size ||
                            times.size !in 7..2047 || times.any { it !in 1..150000 } || times.sum() >= 1500000) {
                            result.error("IR", "Unsupported transmitter or pattern", null)
                        } else {
                            manager!!.transmit(hz, times.toIntArray())
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (_: RuntimeException) {
                result.error("IR", "Infrared transmission unavailable", null)
            }
        }
    }
}
