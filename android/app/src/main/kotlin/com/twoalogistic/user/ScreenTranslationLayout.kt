package com.twoalogistic.user

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.floor

/** Expands labels only into space that is free in the captured frame. */
internal class ScreenTranslationLayout(
    private val frame: Bitmap,
    private val density: Float,
    private val scale: Float,
    private val viewport: RectF,
) {
    data class Label(val bounds: RectF, val text: StaticLayout, val color: Int, val padding: Float)

    private val pixels = IntArray(frame.width * frame.height).also {
        frame.getPixels(it, 0, frame.width, 0, 0, frame.width, frame.height)
    }

    fun place(blocks: List<ScreenTextBlock>, obstacles: List<Rect>): List<Label> {
        val sourceBounds = Rect(0, 0, frame.width, frame.height)
        val reserved = (obstacles + blocks.map { it.bounds }).mapNotNull {
            Rect(it).takeIf { rect -> rect.intersect(sourceBounds) }
        }.toMutableList()
        val labels = mutableListOf<Label>()
        for (block in blocks.sortedWith(compareBy({ it.bounds.top }, { it.bounds.left }))) {
            val original = Rect(block.bounds)
            if (!original.intersect(sourceBounds)) continue

            val background = borderColor(original)
            val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (Color.luminance(background) > 0.5f) Color.BLACK else Color.WHITE
                textSize = (original.height() * scale * 0.75f).coerceIn(10f * density, 18f * density)
            }
            val padding = minOf(2f * density, minOf(original.width(), original.height()) * scale * 0.1f)
            val preferredWidth = ceil((Layout.getDesiredWidth(block.text, paint) + 2 * padding) / scale).toInt()
            val area = textArea(original, reserved, background, preferredWidth)
            val expanded = fit(block.text, original, area, padding, paint, background)
            val label = if (expanded != null && labels.none { RectF.intersects(it.bounds, expanded.bounds) }) {
                expanded
            } else {
                fit(block.text, original, original, padding, paint, background)
                    ?.takeUnless { candidate -> labels.any { RectF.intersects(it.bounds, candidate.bounds) } }
                    ?: continue
            }
            // Reserve both the original text and the new patch for later labels.
            reserved += Rect(
                floor((label.bounds.left - viewport.left) / scale).toInt(),
                floor((label.bounds.top - viewport.top) / scale).toInt(),
                ceil((label.bounds.right - viewport.left) / scale).toInt(),
                ceil((label.bounds.bottom - viewport.top) / scale).toInt(),
            )
            labels += label
        }
        return labels
    }

    private fun textArea(original: Rect, reserved: List<Rect>, background: Int, preferredWidth: Int): Rect {
        var left = 0
        var right = frame.width
        for (other in reserved) {
            if (other == original || other.top >= original.bottom || other.bottom <= original.top) continue
            when {
                other.right <= original.left -> left = maxOf(left, (other.right + original.left + 1) / 2)
                other.left >= original.right -> right = minOf(right, (other.left + original.right) / 2)
                else -> {
                    left = original.left
                    right = original.right
                }
            }
        }
        var x1 = original.left
        var x2 = original.right
        // Stop as soon as the preferred line fits or both directions are blocked.
        while (x2 - x1 < preferredWidth) {
            val previousLeft = x1
            val previousRight = x2
            if (x1 > left && columnMatches(x1 - 1, original, background)) x1--
            if (x2 < right && x2 - x1 < preferredWidth && columnMatches(x2, original, background)) x2++
            if (x1 == previousLeft && x2 == previousRight) break
        }

        var top = 0
        var bottom = frame.height
        for (other in reserved) {
            if (other == original || other.left >= x2 || other.right <= x1) continue
            when {
                other.bottom <= original.top -> top = maxOf(top, (other.bottom + original.top + 1) / 2)
                other.top >= original.bottom -> bottom = minOf(bottom, (other.top + original.bottom) / 2)
                else -> {
                    top = original.top
                    bottom = original.bottom
                }
            }
        }
        var y1 = original.top
        var y2 = original.bottom
        while (y1 > top && rowMatches(y1 - 1, x1, x2, background)) y1--
        while (y2 < bottom && rowMatches(y2, x1, x2, background)) y2++
        return Rect(x1, y1, x2, y2)
    }

    private fun fit(
        text: String,
        original: Rect,
        area: Rect,
        padding: Float,
        preferredPaint: TextPaint,
        background: Int,
    ): Label? {
        val width = floor(area.width() * scale - 2 * padding).toInt()
        val height = area.height() * scale - 2 * padding
        if (width < 1 || height < 1) return null

        val minimum = 7f * density
        val paint = TextPaint(preferredPaint)
        while (true) {
            val layout = StaticLayout.Builder.obtain(text, 0, text.length, paint, width)
                .setAlignment(Layout.Alignment.ALIGN_NORMAL)
                .setBreakStrategy(Layout.BREAK_STRATEGY_SIMPLE)
                .build()
            if (layout.height <= height &&
                layout.getLineEnd(layout.lineCount - 1) == text.length &&
                (0 until layout.lineCount).all { layout.getLineMax(it) <= width + 0.5f }
            ) {
                // The area may include blank rows. Draw only the rows required by the translation,
                // centered on the original label as far as the safe area permits.
                val top = viewport.top + area.top * scale
                val bottom = viewport.top + area.bottom * scale
                val patchHeight = maxOf(original.height() * scale, layout.height + 2 * padding)
                val originalCenter = viewport.top + original.exactCenterY() * scale
                val y = (originalCenter - patchHeight / 2).coerceIn(top, maxOf(top, bottom - patchHeight))
                return Label(RectF(
                    viewport.left + area.left * scale,
                    y,
                    viewport.left + area.right * scale,
                    y + patchHeight,
                ), layout, background, padding)
            }
            if (paint.textSize <= minimum) return null
            paint.textSize = maxOf(minimum, paint.textSize - 0.5f * density)
        }
    }

    private fun borderColor(rect: Rect): Int {
        val samples = ArrayList<Int>(12)
        for (step in 1..3) {
            val x = rect.left + (rect.width() - 1) * step / 4
            val y = rect.top + (rect.height() - 1) * step / 4
            if (rect.top > 0) samples += pixel(x, rect.top - 1)
            if (rect.bottom < frame.height) samples += pixel(x, rect.bottom)
            if (rect.left > 0) samples += pixel(rect.left - 1, y)
            if (rect.right < frame.width) samples += pixel(rect.right, y)
        }
        if (samples.isEmpty()) return Color.WHITE
        fun median(channel: (Int) -> Int) = samples.map(channel).sorted()[samples.size / 2]
        return Color.rgb(median(Color::red), median(Color::green), median(Color::blue))
    }

    private fun columnMatches(x: Int, label: Rect, background: Int) =
        (label.top until label.bottom).all { matches(pixel(x, it), background) }

    private fun rowMatches(y: Int, left: Int, right: Int, background: Int) =
        (left until right).all { matches(pixel(it, y), background) }

    private fun matches(color: Int, background: Int) =
        abs(Color.red(color) - Color.red(background)) <= 12 &&
        abs(Color.green(color) - Color.green(background)) <= 12 &&
        abs(Color.blue(color) - Color.blue(background)) <= 12

    private fun pixel(x: Int, y: Int) = pixels[y * frame.width + x]
}
