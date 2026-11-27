package com.twoalogistic.user

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.view.GestureDetector
import android.view.MotionEvent
import android.view.ScaleGestureDetector
import android.view.View
import kotlin.math.min

internal class ScreenTranslationWords(private val chinese: Boolean) {
    private fun text(ru: String, zh: String) = if (chinese) zh else ru

    val title = text("Перевод экрана", "屏幕翻译")
    val start = text("Продолжить", "继续")
    val cancel = text("Отмена", "取消")
    val stop = text("Остановить переводчик", "停止翻译器")
    val translate = text("Перевести экран", "翻译屏幕")
    val hide = text("Скрыть перевод", "关闭翻译")
    val permissions = text(
        "Разрешите показ кнопки поверх других приложений и захват экрана. Кадр обрабатывается на телефоне после нажатия.",
        "请允许在其他应用上方显示按钮并捕获屏幕。点击后在手机上处理画面。",
    )
    val dataDisclosure = text(
        "Распознанный китайский текст передаётся в 2A и Яндекс для перевода на русский.",
        "识别出的中文会发送给 2A 和 Yandex 翻译成俄语。",
    )
    val running = text("Переводчик уже запущен", "翻译器正在运行")
    val notification = text("Откройте нужное приложение и нажмите кнопку перевода.", "打开需要翻译的应用并点击悬浮按钮。")
    val working = text("Переводим экран…", "正在翻译屏幕…")
    val noText = text("Китайский текст не найден или экран защищён.", "未找到中文文字，或此屏幕受保护。")
    val failed = text("Не удалось перевести экран. Попробуйте ещё раз.", "无法翻译屏幕，请重试。")
    val captureFailed = text("Не удалось получить кадр экрана.", "无法获取屏幕画面。")
    val signIn = text("Войдите в аккаунт заново.", "请重新登录账户。")
    val expired = text("Перевод недоступен для этого аккаунта или сеанс истёк.", "此账号无法翻译，或会话已过期。")
    val limited = text("Слишком много запросов. Попробуйте немного позже.", "请求过多，请稍后重试。")
    val partial = text("Переведена часть текста.", "已翻译部分文字。")
    val layoutPartial = text("Отдельные подписи не поместились.", "部分文字无法完整显示。")
}

internal class ScreenTranslationOverlay(
    context: Context,
    private val frame: Bitmap,
    private val blocks: List<ScreenTextBlock>,
    private val obstacles: List<Rect>,
    private val onUnplaced: () -> Unit,
) : View(context) {
    private val imagePaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val background = Paint(Paint.ANTI_ALIAS_FLAG)
    private val density = resources.displayMetrics.density
    private val viewport = RectF()
    private var labels = emptyList<ScreenTranslationLayout.Label>()
    private var reported = false
    private var zoom = 1f
    private var offsetX = 0f
    private var offsetY = 0f
    private var hadMultiplePointers = false

    private val scaleDetector = ScaleGestureDetector(context, object : ScaleGestureDetector.SimpleOnScaleGestureListener() {
        private var previousFocusX = 0f
        private var previousFocusY = 0f

        override fun onScaleBegin(detector: ScaleGestureDetector): Boolean {
            previousFocusX = detector.focusX
            previousFocusY = detector.focusY
            return true
        }

        override fun onScale(detector: ScaleGestureDetector): Boolean {
            val nextZoom = (zoom * detector.scaleFactor).coerceIn(1f, 4f)
            val change = nextZoom / zoom
            zoom = nextZoom
            moveTo(
                detector.focusX - (previousFocusX - offsetX) * change,
                detector.focusY - (previousFocusY - offsetY) * change,
            )
            previousFocusX = detector.focusX
            previousFocusY = detector.focusY
            return true
        }
    }).apply {
        isQuickScaleEnabled = false
        isStylusScaleEnabled = false
    }

    private val gestureDetector = GestureDetector(context, object : GestureDetector.SimpleOnGestureListener() {
        override fun onDown(event: MotionEvent) = true

        override fun onSingleTapUp(event: MotionEvent) = !hadMultiplePointers && performClick()

        override fun onScroll(start: MotionEvent?, event: MotionEvent, distanceX: Float, distanceY: Float): Boolean {
            if (zoom > 1f && event.pointerCount == 1) moveTo(offsetX - distanceX, offsetY - distanceY)
            return true
        }
    }).apply { setOnDoubleTapListener(null) }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        super.onSizeChanged(w, h, oldw, oldh)
        if (w == 0 || h == 0) return
        val scale = min(w.toFloat() / frame.width, h.toFloat() / frame.height)
        val left = (w - frame.width * scale) / 2
        val top = (h - frame.height * scale) / 2
        viewport.set(left, top, w - left, h - top)
        zoom = 1f
        offsetX = 0f
        offsetY = 0f
        labels = ScreenTranslationLayout(frame, density, scale, viewport).place(blocks, obstacles)
        if (labels.size < blocks.size && !reported) {
            reported = true
            post { if (isAttachedToWindow) onUnplaced() }
        }
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        canvas.drawColor(Color.BLACK)
        canvas.save()
        canvas.translate(offsetX, offsetY)
        canvas.scale(zoom, zoom)
        canvas.drawBitmap(frame, null, viewport, imagePaint)
        for (label in labels) {
            background.color = label.color
            canvas.drawRect(label.bounds, background)
            canvas.save()
            canvas.translate(
                label.bounds.left + label.padding,
                label.bounds.top + (label.bounds.height() - label.text.height) / 2,
            )
            label.text.draw(canvas)
            canvas.restore()
        }
        canvas.restore()
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> hadMultiplePointers = false
            MotionEvent.ACTION_POINTER_DOWN -> hadMultiplePointers = true
        }
        scaleDetector.onTouchEvent(event)
        gestureDetector.onTouchEvent(event)
        return true
    }

    private fun moveTo(x: Float, y: Float) {
        offsetX = constrainedOffset(x, viewport.left, viewport.right, width)
        offsetY = constrainedOffset(y, viewport.top, viewport.bottom, height)
        invalidate()
    }

    private fun constrainedOffset(offset: Float, start: Float, end: Float, viewSize: Int): Float {
        val minimum = viewSize - end * zoom
        val maximum = -start * zoom
        return if (minimum <= maximum) offset.coerceIn(minimum, maximum) else (minimum + maximum) / 2
    }
}
