package com.shanclock.shanclock

import android.Manifest
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.lifecycle.ProcessCameraProvider
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executor
import java.util.concurrent.Executors
import kotlin.math.abs

class FaceWatcher(private val activity: FlutterActivity) : EventChannel.StreamHandler {
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val detector = FaceDetection.getClient()
    private var provider: ProcessCameraProvider? = null
    private var sink: EventChannel.EventSink? = null

    fun attach(messenger: BinaryMessenger) {
        EventChannel(messenger, "shanclock/face").setStreamHandler(this)
        MethodChannel(messenger, "shanclock/screen").setMethodCallHandler { call, result ->
            brightness(if (call.arguments == true) 0.01f else -1f)
            result.success(null)
        }
    }

    private fun brightness(value: Float) {
        val params = activity.window.attributes
        params.screenBrightness = value
        activity.window.attributes = params
    }

    override fun onListen(args: Any?, events: EventChannel.EventSink) {
        if (activity.checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            activity.requestPermissions(arrayOf(Manifest.permission.CAMERA), 7)
            events.error("permission", "Camera permission needed", null)
            return
        }
        sink = events
        activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        val future = ProcessCameraProvider.getInstance(activity)
        future.addListener({
            if (sink != events) return@addListener
            val analysis = ImageAnalysis.Builder().build()
            var last = 0L
            analysis.setAnalyzer(worker) { image ->
                val now = System.currentTimeMillis()
                if (now - last < 300) {
                    image.close()
                } else {
                    last = now
                    val input = InputImage.fromBitmap(image.toBitmap(), image.imageInfo.rotationDegrees)
                    detector.process(input)
                        .addOnSuccessListener { faces ->
                            if (sink == events) {
                                events.success(faces.any { abs(it.headEulerAngleY) < 25 })
                            }
                        }
                        .addOnCompleteListener { image.close() }
                }
            }
            try {
                provider = future.get()
                provider?.unbindAll()
                provider?.bindToLifecycle(activity, CameraSelector.DEFAULT_FRONT_CAMERA, analysis)
            } catch (e: Exception) {
                events.error("camera", e.message, null)
            }
        }, Executor { main.post(it) })
    }

    override fun onCancel(args: Any?) {
        sink = null
        provider?.unbindAll()
        activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        brightness(-1f)
    }
}
