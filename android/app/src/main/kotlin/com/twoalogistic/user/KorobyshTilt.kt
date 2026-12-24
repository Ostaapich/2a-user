package com.twoalogistic.user

import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import kotlin.math.abs
import kotlin.math.sin

/** Relative screen tilt for the home window, independent of the warehouse WebView. */
internal class KorobyshTilt(
    private val activity: FlutterActivity,
    messenger: BinaryMessenger
) : EventChannel.StreamHandler, SensorEventListener, DefaultLifecycleObserver {
    private val channel = EventChannel(messenger, "com.twoalogistic.user/korobysh_tilt")
    private var sink: EventChannel.EventSink? = null
    private var manager: SensorManager? = null
    private val matrix = FloatArray(9)
    private val normal = FloatArray(3)
    private var rotation = -1
    private var lastTime = 0L
    private var lastX = 0.0
    private var lastY = 0.0
    private val fullTilt = sin(Math.PI / 10) // 18 degrees

    init {
        channel.setStreamHandler(this)
        activity.lifecycle.addObserver(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
        start()
    }

    override fun onCancel(arguments: Any?) {
        sink = null
        stop()
    }

    override fun onResume(owner: LifecycleOwner) = start()
    override fun onPause(owner: LifecycleOwner) = stop()

    fun dispose() {
        onCancel(null)
        activity.lifecycle.removeObserver(this)
        channel.setStreamHandler(null)
    }

    private fun start() {
        val events = sink ?: return
        if (manager != null || activity.lifecycle.currentState != Lifecycle.State.RESUMED) return
        val sensors = activity.getSystemService(SensorManager::class.java)
        val sensor = sensors?.getDefaultSensor(Sensor.TYPE_GAME_ROTATION_VECTOR)
            ?: sensors?.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        if (sensors == null || sensor == null || !sensors.registerListener(this, sensor, 33_333)) {
            sink = null
            events.endOfStream()
            return
        }
        manager = sensors
    }

    private fun stop() {
        manager?.unregisterListener(this)
        manager = null
        rotation = -1
        lastTime = 0L
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    override fun onSensorChanged(event: SensorEvent) {
        val events = sink ?: return
        if (manager == null || event.timestamp - lastTime < 30_000_000L) return
        val display = activity.window.decorView.display ?: return
        lastTime = event.timestamp
        SensorManager.getRotationMatrixFromVector(matrix, event.values)
        if (matrix.any { !it.isFinite() }) return
        val orientation = display.rotation
        if (rotation != orientation) {
            rotation = orientation
            // Android maps device to world. Store the original screen normal in world space.
            normal[0] = matrix[2]
            normal[1] = matrix[5]
            normal[2] = matrix[8]
            lastX = 0.0
            lastY = 0.0
            events.success(listOf(lastX, lastY))
            return
        }
        // Project back onto the current screen axes. This also works when held upright.
        fun project(i: Int) = ((normal[0] * matrix[i] + normal[1] * matrix[i + 3] +
            normal[2] * matrix[i + 6]) / fullTilt).coerceIn(-1.0, 1.0)
        val u = project(0)
        val v = project(1)
        val (x, y) = when (rotation) {
            Surface.ROTATION_90 -> v to u
            Surface.ROTATION_180 -> u to -v
            Surface.ROTATION_270 -> -v to -u
            else -> -u to v
        }
        if (abs(x - lastX) < 0.005 && abs(y - lastY) < 0.005) return
        lastX = x
        lastY = y
        events.success(listOf(x, y))
    }
}
