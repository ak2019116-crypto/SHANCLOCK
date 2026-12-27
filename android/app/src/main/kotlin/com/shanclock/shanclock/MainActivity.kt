package com.shanclock.shanclock

import android.content.Context
import android.hardware.*
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val types = mapOf(
        "proximity" to Sensor.TYPE_PROXIMITY,
        "light" to Sensor.TYPE_LIGHT,
        "accelerometer" to Sensor.TYPE_ACCELEROMETER,
        "gyroscope" to Sensor.TYPE_GYROSCOPE,
        "magnetometer" to Sensor.TYPE_MAGNETIC_FIELD,
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 27) setShowWhenLocked(true)
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        FaceWatcher(this).attach(engine.dartExecutor.binaryMessenger)
        val manager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        val messenger = engine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "shanclock/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "sensors" -> result.success(types.mapValues { manager.getDefaultSensor(it.value) != null })
                "battery" -> {
                    val b = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                    val level = b.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                    result.success(if (level in 0..100) level else null)
                }
                else -> result.notImplemented()
            }
        }

        types.forEach { (name, type) ->
            EventChannel(messenger, "shanclock/$name").setStreamHandler(object : EventChannel.StreamHandler {
                private var listener: SensorEventListener? = null

                override fun onListen(args: Any?, sink: EventChannel.EventSink) {
                    val sensor = manager.getDefaultSensor(type) ?: return
                    listener = object : SensorEventListener {
                        override fun onSensorChanged(e: SensorEvent) {
                            sink.success(mapOf(
                                "values" to e.values.map { it.toDouble() },
                                "near" to (type == Sensor.TYPE_PROXIMITY && e.values[0] < sensor.maximumRange),
                            ))
                        }
                        override fun onAccuracyChanged(s: Sensor?, accuracy: Int) {}
                    }
                    manager.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_NORMAL)
                }

                override fun onCancel(args: Any?) {
                    listener?.let { manager.unregisterListener(it) }
                    listener = null
                }
            })
        }
    }
}
