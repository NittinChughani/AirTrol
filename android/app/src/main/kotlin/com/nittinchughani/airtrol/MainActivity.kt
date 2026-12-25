package com.nittinchughani.airtrol

import android.hardware.ConsumerIrManager
import android.content.Intent
import android.os.Build
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var quick: MethodChannel? = null
    private var ready = false
    private var pad: PointerHost? = null
    override fun onDestroy() {
        if (Build.VERSION.SDK_INT >= 28) pad?.close()
        super.onDestroy()
    }
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (Build.VERSION.SDK_INT >= 28 && requestCode == 461) pad?.permission()
    }
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (ready) intent.getStringExtra("remote")?.let { quick?.invokeMethod("open", it) }
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val manager = getSystemService(CONSUMER_IR_SERVICE) as? ConsumerIrManager
        val messenger = engine.dartExecutor.binaryMessenger
        if (Build.VERSION.SDK_INT >= 28) pad = PointerHost(this, messenger)
        quick = MethodChannel(messenger, "airtrol/quick")
        quick?.setMethodCallHandler { call, result ->
            when (call.method) {
                "initial" -> {
                    ready = true
                    result.success(intent.getStringExtra("remote"))
                    intent.removeExtra("remote")
                }
                "publish" -> {
                    val entries = (call.arguments as? List<*>)?.filterIsInstance<Map<*, *>>() ?: emptyList()
                    val favorites = entries.mapNotNull {
                        val id = it["id"] as? String ?: return@mapNotNull null
                        val name = it["name"] as? String ?: return@mapNotNull null
                        id to name
                    }
                    RemoteWidget.refresh(this, favorites.firstOrNull())
                    if (Build.VERSION.SDK_INT >= 25) {
                        try {
                            val shortcuts = getSystemService(ShortcutManager::class.java)
                            shortcuts?.dynamicShortcuts = favorites.take(4).map { (id, name) ->
                                ShortcutInfo.Builder(this, id).setShortLabel(name)
                                    .setIcon(Icon.createWithResource(this, R.mipmap.ic_launcher))
                                    .setIntent(Intent(this, MainActivity::class.java).setAction(Intent.ACTION_VIEW)
                                        .putExtra("remote", id)).build()
                            }
                        } catch (_: RuntimeException) { /* Launcher disabled or rate limited. */ }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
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
                            times.size !in 3..2047 || times.any { it !in 1..150000 } || times.sum() >= 1500000) {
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
