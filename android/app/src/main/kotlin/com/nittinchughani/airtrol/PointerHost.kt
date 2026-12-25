package com.nittinchughani.airtrol

import android.annotation.SuppressLint
import android.annotation.TargetApi
import android.app.Activity
import android.bluetooth.*
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

// Only the user-selected, already bonded Bluetooth host receives input.
@TargetApi(28)
@SuppressLint("MissingPermission")
class PointerHost(private val activity: Activity, messenger: BinaryMessenger) : BluetoothProfile.ServiceListener {
    private val channel = MethodChannel(messenger, "airtrol/pointer")
    private val adapter = activity.getSystemService(BluetoothManager::class.java)?.adapter
    private var service: BluetoothHidDevice? = null
    private var target: BluetoothDevice? = null
    private var waiting: MethodChannel.Result? = null
    private var active = false
    private var registered = false
    private var opening = false
    private fun allowed() = Build.VERSION.SDK_INT < 31 ||
        activity.checkSelfPermission("android.permission.BLUETOOTH_CONNECT") == PackageManager.PERMISSION_GRANTED

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "devices" -> {
                        active = true
                        if (waiting != null) result.error("busy", "Waiting for Bluetooth.", null)
                        else {
                            waiting = result
                            if (allowed()) permission()
                            else activity.requestPermissions(arrayOf("android.permission.BLUETOOTH_CONNECT"), 461)
                        }
                    }
                    "connect" -> {
                        val d = adapter?.bondedDevices?.firstOrNull { it.address == call.arguments }
                        if (d == null || !active) result.error("bond", "Pair this device in Bluetooth settings first.", null)
                        else {
                            target = d
                            if (registered) connect()
                            else if (service != null) register()
                            else if (!opening) {
                                opening = adapter?.getProfileProxy(activity, this, BluetoothProfile.HID_DEVICE) == true
                                if (!opening) state(false)
                            }
                            result.success(null)
                        }
                    }
                    "input" -> {
                        val a = call.arguments as List<*>
                        val id = a.first() as Int
                        val report = a.drop(1).map { (it as Int).toByte() }.toByteArray()
                        val d = target
                        val ok = d != null && registered && active && activity.hasWindowFocus() &&
                            ((id == 1 && report.size == 4) || (id == 2 && report.size == 8)) &&
                            service?.sendReport(d,id,report) == true
                        result.success(ok)
                    }
                    "close" -> { close(); result.success(null) }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) { waiting = null; result.error("bluetooth","Check Bluetooth access.",null) }
        }
    }
    fun permission() {
        val result = waiting ?: return
        waiting = null
        try {
            if (!allowed() || adapter?.isEnabled != true) result.error("off","Turn on Bluetooth and allow nearby devices.",null)
            else result.success(adapter.bondedDevices.map { mapOf("id" to it.address, "name" to (it.name ?: "Paired device")) })
        } catch (_: Exception) { result.error("access","Bluetooth unavailable.",null) }
    }
    private fun state(ok: Boolean) { if (active) channel.invokeMethod("state",ok) }
    private fun connect() {
        val d = target ?: return
        try {
            if (service?.getConnectionState(d) == BluetoothProfile.STATE_CONNECTED) state(true)
            else if (service?.connect(d) != true) state(false)
        } catch (_: Exception) { state(false) }
    }
    private val callback = object: BluetoothHidDevice.Callback() {
        override fun onAppStatusChanged(pluggedDevice: BluetoothDevice?, isRegistered: Boolean) {
            registered = isRegistered && active
            if (registered) connect() else state(false)
        }
        override fun onConnectionStateChanged(device: BluetoothDevice, status: Int) {
            if (device != target) return
            if (status == BluetoothProfile.STATE_CONNECTED) state(true)
            if (status == BluetoothProfile.STATE_DISCONNECTED) state(false)
        }
    }
    private fun register() {
        // Standard relative mouse with wheel and boot-style US keyboard, report IDs 1 and 2.
        val descriptor = ("05010902A10185010901A10005091901290315002501950375018102950175058103" +
            "05010930093109381581257F750895038106C0C0" +
            "05010906A1018502050719E029E71500250175019508810295017508810395067508150025650507190029658100C0")
            .chunked(2).map { it.toInt(16).toByte() }.toByteArray()
        val sdp = BluetoothHidDeviceAppSdpSettings("AirTrol", "Trackpad and keyboard", "AirTrol",
            BluetoothHidDevice.SUBCLASS1_COMBO, descriptor)
        try {
            if (service?.registerApp(sdp,null,null,activity.mainExecutor,callback) != true) state(false)
        } catch (_: Exception) { state(false) }
    }
    override fun onServiceConnected(profile: Int, proxy: BluetoothProfile) {
        opening = false
        service = proxy as BluetoothHidDevice
        if (active && target != null) register() else close()
    }
    override fun onServiceDisconnected(profile: Int) {
        service = null; opening = false; registered = false; state(false)
    }
    fun close() {
        active = false
        waiting?.success(emptyList<String>()); waiting = null
        try {
            target?.let { service?.disconnect(it) }
            service?.unregisterApp()
            service?.let { adapter?.closeProfileProxy(BluetoothProfile.HID_DEVICE,it) }
        } catch (_: Exception) { }
        registered = false; service = null; target = null
    }
}
