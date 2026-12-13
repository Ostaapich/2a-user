package com.twoalogistic.user

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Point
import android.graphics.Rect
import android.graphics.drawable.GradientDrawable
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.view.Display
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import androidx.annotation.RequiresApi
import androidx.core.widget.TextViewCompat
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.Text
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.TextRecognizer
import com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
import java.nio.ByteBuffer
import kotlin.math.hypot
import kotlin.math.roundToInt
import kotlin.math.sqrt

@RequiresApi(Build.VERSION_CODES.O)
class ScreenTranslationService : Service() {
    private val main = Handler(Looper.getMainLooper())
    private lateinit var windows: WindowManager
    private lateinit var windowContext: Context
    private lateinit var words: ScreenTranslationWords
    private var projection: MediaProjection? = null
    private var display: VirtualDisplay? = null
    private var reader: ImageReader? = null
    private var recognizer: TextRecognizer? = null
    private var client: ScreenTranslationClient? = null
    private var controls: LinearLayout? = null
    private var translateButton: TextView? = null
    private var overlay: View? = null
    private var messageOverlay: TextView? = null
    private var sourceSize: Point? = null
    private var sourceVisible = true
    private var busy = false
    private var generation = 0

    private val projectionCallback = object : MediaProjection.Callback() {
        override fun onStop() {
            endSession()
        }

        override fun onCapturedContentResize(width: Int, height: Int) {
            if (width <= 0 || height <= 0) return
            val next = Point(width, height)
            if (sourceSize == next) return
            sourceSize = next
            dismissTranslation()
            if (reader != null) {
                releaseReader()
                requestImage(generation)
            }
        }

        override fun onCapturedContentVisibilityChanged(isVisible: Boolean) {
            sourceVisible = isVisible
            if (!isVisible) {
                invalidateCapture()
                dismissTranslation()
            }
            updateControlsVisibility()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == STOP_ACTION) {
            endSession()
            return START_NOT_STICKY
        }
        if (projection != null) return START_NOT_STICKY
        val launch = pending.also { pending = null }
        if (launch == null) {
            stopSelf(startId)
            return START_NOT_STICKY
        }
        words = ScreenTranslationWords(launch.config.chineseUi)
        try {
            val notification = notification()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION,
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            running = true
            windowContext = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val screen = checkNotNull(
                    getSystemService(DisplayManager::class.java).getDisplay(Display.DEFAULT_DISPLAY),
                )
                createDisplayContext(screen)
                    .createWindowContext(WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY, null)
            } else {
                this
            }
            windows = windowContext.getSystemService(WindowManager::class.java)
            val manager = getSystemService(MediaProjectionManager::class.java)
            val capture = checkNotNull(manager.getMediaProjection(Activity.RESULT_OK, launch.grant))
            projection = capture
            capture.registerCallback(projectionCallback, main)
            val size = scaledSize(screenSize())
            display = checkNotNull(capture.createVirtualDisplay(
                "2A screen translation",
                size.x,
                size.y,
                resources.displayMetrics.densityDpi,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                null,
                null,
                main,
            ))
            client = ScreenTranslationClient(launch.config)
            recognizer = TextRecognition.getClient(ChineseTextRecognizerOptions.Builder().build())
            addControls(launch.config.accent)
            updateControlsVisibility()
        } catch (_: Exception) {
            notifyUser(words.captureFailed)
            endSession()
        }
        return START_NOT_STICKY
    }

    private fun notification(): Notification {
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, words.title, NotificationManager.IMPORTANCE_LOW),
        )
        val stop = PendingIntent.getService(
            this, 0,
            Intent(this, ScreenTranslationService::class.java).setAction(STOP_ACTION),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(words.title)
            .setContentText(words.notification)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(Notification.Action.Builder(null, words.stop, stop).build())
            .build()
    }

    private fun addControls(accent: Int) {
        val layout = LinearLayout(windowContext)
        val params = overlayParams(dp(96), dp(48)).apply {
            x = (screenSize().x - width).coerceAtLeast(0)
            y = dp(176)
        }
        val translate = control("译", words.translate, accent)
        val stop = control("×", words.stop, 0xFF382822.toInt())
        layout.addView(translate, LinearLayout.LayoutParams(dp(48), dp(48)))
        layout.addView(stop, LinearLayout.LayoutParams(dp(48), dp(48)))
        translate.setOnClickListener { captureFrame() }
        stop.setOnClickListener { endSession() }
        var startX = 0f
        var startY = 0f
        var fromX = 0
        var fromY = 0
        var moved = false
        val touchSlop = ViewConfiguration.get(windowContext).scaledTouchSlop
        translate.setOnTouchListener { view, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    startX = event.rawX
                    startY = event.rawY
                    fromX = params.x
                    fromY = params.y
                    moved = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val x = event.rawX - startX
                    val y = event.rawY - startY
                    if (moved || hypot(x, y) > touchSlop) {
                        moved = true
                        val screen = screenSize()
                        params.x = (fromX + x.roundToInt()).coerceIn(0, (screen.x - dp(96)).coerceAtLeast(0))
                        params.y = (fromY + y.roundToInt()).coerceIn(0, (screen.y - dp(88)).coerceAtLeast(0))
                        windows.updateViewLayout(layout, params)
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved) view.performClick()
                    true
                }
                MotionEvent.ACTION_CANCEL -> true
                else -> false
            }
        }
        windows.addView(layout, params)
        controls = layout
        translateButton = translate
    }

    private fun control(symbol: String, label: String, color: Int) = TextView(windowContext).apply {
        text = symbol
        contentDescription = label
        gravity = Gravity.CENTER
        textSize = 22f
        setTextColor(Color.WHITE)
        includeFontPadding = false
        if (symbol == "×") typeface = translationTypeface(windowContext, "Bold")
        background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(color)
            setStroke(dp(1), Color.WHITE)
        }
        elevation = dp(3).toFloat()
        isFocusable = true
    }

    private fun captureFrame() {
        if (overlay != null) {
            dismissTranslation()
            return
        }
        if (busy || !sourceVisible || projection == null) return
        dismissMessage()
        val current = ++generation
        busy = true
        // Hide the controls before attaching a fresh surface. OCR sees only
        // this capture, and no frames are produced between button presses.
        controls?.visibility = View.INVISIBLE
        main.postDelayed({ requestImage(current) }, 120L)
        main.postDelayed({
            if (current == generation && reader != null) {
                invalidateCapture()
                notifyUser(words.captureFailed)
            }
        }, 2750L)
    }

    private fun requestImage(current: Int) {
        val target = display ?: return
        if (current != generation || !busy || !sourceVisible) return
        try {
            val size = scaledSize(sourceSize ?: screenSize())
            val destination = ImageReader.newInstance(size.x, size.y, PixelFormat.RGBA_8888, 2)
            reader = destination
            destination.setOnImageAvailableListener({ incoming ->
                if (incoming !== reader || current != generation) return@setOnImageAvailableListener
                val frame = try {
                    incoming.acquireLatestImage()?.use(::bitmap)
                } catch (_: Exception) {
                    invalidateCapture()
                    notifyUser(words.captureFailed)
                    return@setOnImageAvailableListener
                } ?: return@setOnImageAvailableListener
                releaseReader()
                updateControlsVisibility()
                recognize(current, frame)
            }, main)
            target.resize(size.x, size.y, resources.displayMetrics.densityDpi)
            target.surface = destination.surface
        } catch (_: Exception) {
            invalidateCapture()
            notifyUser(words.captureFailed)
        }
    }

    private fun bitmap(image: Image): Bitmap {
        val plane = image.planes.single()
        val byteWidth = image.width * 4
        require(plane.pixelStride == 4 && plane.rowStride >= byteWidth)
        val source = plane.buffer
        val pixels = if (plane.rowStride == byteWidth) source else {
            val packed = ByteArray(byteWidth * image.height)
            for (row in 0 until image.height) {
                source.position(row * plane.rowStride)
                source.get(packed, row * byteWidth, byteWidth)
            }
            ByteBuffer.wrap(packed)
        }
        return Bitmap.createBitmap(image.width, image.height, Bitmap.Config.ARGB_8888).apply {
            copyPixelsFromBuffer(pixels)
        }
    }

    private fun recognize(current: Int, frame: Bitmap) {
        val scanner = recognizer ?: return
        try {
            scanner.process(InputImage.fromBitmap(frame, 0)).addOnCompleteListener { task ->
                if (current != generation) return@addOnCompleteListener
                if (!task.isSuccessful) {
                    invalidateCapture()
                    notifyUser(words.failed)
                    return@addOnCompleteListener
                }
                val blocks = collectText(task.result, frame.width, frame.height)
                if (blocks == null) {
                    invalidateCapture()
                    notifyUser(words.tooMuchText)
                    return@addOnCompleteListener
                }
                if (blocks.isEmpty()) {
                    invalidateCapture()
                    notifyUser(words.noText)
                    return@addOnCompleteListener
                }
                val obstacles = task.result.textBlocks.mapNotNull { it.boundingBox }
                client?.translate(blocks) { result ->
                    main.post {
                        if (current == generation) completeTranslation(frame, obstacles, result)
                    }
                }
            }
        } catch (_: Exception) {
            invalidateCapture()
            notifyUser(words.failed)
        }
    }

    private fun collectText(recognized: Text, width: Int, height: Int): List<ScreenTextBlock>? {
        val found = mutableListOf<ScreenTextBlock>()
        var remaining = 6000
        for (block in recognized.textBlocks) {
            val value = block.text.trim()
            val bounds = Rect(block.boundingBox ?: continue)
            if (value.codePoints().noneMatch { Character.UnicodeScript.of(it) == Character.UnicodeScript.HAN } ||
                !bounds.intersect(0, 0, width, height)
            ) continue
            val count = value.codePointCount(0, value.length)
            if (found.size >= 50 || count > minOf(1000, remaining)) return null
            found.add(ScreenTextBlock("b${found.size + 1}", value, bounds))
            remaining -= count
        }
        return found
    }

    private fun completeTranslation(
        frame: Bitmap,
        obstacles: List<Rect>,
        result: Result<List<ScreenTextBlock>>,
    ) {
        busy = false
        updateControlsVisibility()
        val translated = result.getOrElse { error ->
            when ((error as? ScreenTranslationFailure)?.code) {
                "UNAUTHORIZED" -> {
                    notifyUser(words.signIn, inSession = false)
                    endSession()
                }
                "ACCESS_EXPIRED" -> {
                    notifyUser(words.expired, inSession = false)
                    endSession()
                }
                "RATE_LIMITED" -> notifyUser(words.limited)
                "TIMEOUT" -> notifyUser(words.timeout)
                else -> notifyUser(words.failed)
            }
            return
        }
        if (translated.isEmpty()) {
            notifyUser(words.failed)
            return
        }
        try {
            val view = ScreenTranslationOverlay(windowContext, frame, translated, obstacles) { unplaced ->
                showTextOverlay(unplaced, translated)
            }.apply {
                contentDescription = words.hide
                isFocusable = true
                setOnClickListener { dismissTranslation() }
            }
            val size = WindowManager.LayoutParams.MATCH_PARENT
            windows.addView(view, overlayParams(size, size))
            overlay = view
        } catch (_: Exception) {
            notifyUser(words.failed)
        }
    }

    private fun showTextOverlay(unplaced: ScreenTranslationOverlay, blocks: List<ScreenTextBlock>) {
        if (overlay !== unplaced) return
        dismissTranslation()
        try {
            val close = control("×", words.hide, 0xFF382822.toInt()).apply {
                setOnClickListener { dismissTranslation() }
            }
            val view = screenTranslationTextOverlay(windowContext, words, blocks, close)
            val size = WindowManager.LayoutParams.MATCH_PARENT
            windows.addView(view, overlayParams(size, size))
            overlay = view
        } catch (_: Exception) {
            notifyUser(words.failed)
        }
    }

    private fun overlayParams(width: Int, height: Int) = WindowManager.LayoutParams(
        width,
        height,
        WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
            WindowManager.LayoutParams.FLAG_SECURE,
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP or Gravity.LEFT
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        invalidateCapture()
        dismissTranslation()
        dismissMessage()
        // The projection's size callback supplies the new bounds for an app window.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) sourceSize = null
        val view = controls ?: return
        val params = view.layoutParams as WindowManager.LayoutParams
        val size = screenSize()
        params.x = params.x.coerceIn(0, (size.x - dp(96)).coerceAtLeast(0))
        params.y = params.y.coerceIn(0, (size.y - dp(88)).coerceAtLeast(0))
        windows.updateViewLayout(view, params)
    }

    @Suppress("DEPRECATION")
    private fun screenSize(): Point = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        windows.maximumWindowMetrics.bounds.let { Point(it.width(), it.height()) }
    } else {
        Point().also { windows.defaultDisplay.getRealSize(it) }
    }

    private fun scaledSize(size: Point): Point {
        val scale = minOf(1.0, sqrt(2_400_000.0 / (size.x.toDouble() * size.y)))
        return Point(
            (size.x * scale).roundToInt().coerceAtLeast(1),
            (size.y * scale).roundToInt().coerceAtLeast(1),
        )
    }

    private fun dp(value: Int) = (value * resources.displayMetrics.density).roundToInt()

    private fun releaseReader() {
        val previous = reader ?: return
        reader = null
        runCatching { display?.surface = null }
        previous.close()
    }

    private fun invalidateCapture() {
        generation++
        busy = false
        releaseReader()
        updateControlsVisibility()
    }

    private fun updateControlsVisibility() {
        controls?.visibility = if (sourceVisible) View.VISIBLE else View.INVISIBLE
        translateButton?.apply {
            alpha = if (busy) 0.65f else 1f
            contentDescription = if (busy) words.working else words.translate
        }
    }

    private fun dismissTranslation() {
        overlay?.let { runCatching { windows.removeViewImmediate(it) } }
        overlay = null
    }

    private fun notifyUser(message: String, inSession: Boolean = true) {
        dismissMessage()
        if (inSession && controls != null && ::windows.isInitialized) {
            val label = TextView(windowContext).apply {
                text = message
                typeface = translationTypeface(windowContext, "Bold")
                textSize = 15f
                setTextColor(Color.WHITE)
                includeFontPadding = false
                gravity = Gravity.CENTER
                minimumHeight = dp(64)
                setPadding(dp(16), dp(12), dp(16), dp(12))
                TextViewCompat.setLineHeight(this, dp(20))
                accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
                background = GradientDrawable().apply {
                    cornerRadius = dp(14).toFloat()
                    setColor(0xFF382822.toInt())
                }
            }
            val params = overlayParams(
                minOf(dp(360), (screenSize().x - dp(32)).coerceAtLeast(1)),
                WindowManager.LayoutParams.WRAP_CONTENT,
            ).apply {
                gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
                y = dp(32)
                flags = flags or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
            }
            if (runCatching { windows.addView(label, params) }.isSuccess) {
                messageOverlay = label
                main.postDelayed({ if (messageOverlay === label) dismissMessage() }, 3500L)
                return
            }
        }
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show()
    }

    private fun dismissMessage() {
        val view = messageOverlay ?: return
        messageOverlay = null
        runCatching { windows.removeViewImmediate(view) }
    }

    private fun endSession() {
        releaseSession()
        stopSelf()
    }

    private fun releaseSession() {
        invalidateCapture()
        dismissTranslation()
        dismissMessage()
        controls?.let { runCatching { windows.removeViewImmediate(it) } }
        controls = null
        translateButton = null
        display?.release()
        display = null
        val capture = projection.also { projection = null }
        capture?.unregisterCallback(projectionCallback)
        capture?.stop()
        recognizer?.close()
        recognizer = null
        client?.close()
        client = null
        if (running) {
            running = false
            stopForeground(STOP_FOREGROUND_REMOVE)
        }
    }

    override fun onDestroy() {
        releaseSession()
        main.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    private data class Launch(val grant: Intent, val config: ScreenTranslationConfig)

    companion object {
        private const val NOTIFICATION_ID = 27103
        private const val CHANNEL_ID = "screen_translation"
        private const val STOP_ACTION = "com.twoalogistic.user.STOP_SCREEN_TRANSLATION"
        private var pending: Launch? = null
        private var running = false

        internal val isRunning: Boolean get() = running || pending != null

        internal fun launch(context: Context, grant: Intent, config: ScreenTranslationConfig) {
            check(!isRunning)
            pending = Launch(grant, config)
            try {
                context.startForegroundService(Intent(context, ScreenTranslationService::class.java))
            } catch (error: Exception) {
                pending = null
                throw error
            }
        }

        internal fun stop(context: Context) {
            pending = null
            context.stopService(Intent(context, ScreenTranslationService::class.java))
        }
    }
}
