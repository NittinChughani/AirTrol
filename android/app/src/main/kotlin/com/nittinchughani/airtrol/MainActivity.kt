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
                val available = manager?.hasIrEmitter() == true &&
                    manager.carrierFrequencies?.any { 38000 in it.minFrequency..it.maxFrequency } == true
                when (call.method) {
                    "available" -> result.success(available)
                    "send" -> {
                        val pulses = call.arguments as? List<*>
                        val times = pulses?.mapNotNull { it as? Int }
                        if (!available || times == null || times.size != pulses.size ||
                            times.size !in 3..511 || times.any { it !in 1..100000 } || times.sum() > 1000000) {
                            result.error("IR", "Unsupported transmitter or pattern", null)
                        } else {
                            manager!!.transmit(38000, times.toIntArray())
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
