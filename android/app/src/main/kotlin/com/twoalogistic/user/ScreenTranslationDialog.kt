package com.twoalogistic.user

import android.app.Activity
import android.app.Dialog
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.os.Build
import android.view.Gravity
import android.view.View
import android.view.Window
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.core.widget.TextViewCompat
import kotlin.math.roundToInt

internal class ScreenTranslationDialog(
    private val activity: Activity,
    private val words: ScreenTranslationWords,
    private val accent: Int,
    dark: Boolean,
) {
    private val surface = if (dark) 0xFF262420.toInt() else 0xFFFFFDFA.toInt()
    private val inset = if (dark) 0xFF2D2A25.toInt() else 0xFFF5F2EB.toInt()
    private val border = if (dark) 0xFF565146.toInt() else 0xFFCEC9BB.toInt()
    private val ink = if (dark) 0xFFF7F3EC.toInt() else 0xFF292822.toInt()
    private val muted = if (dark) 0xFFCFC7BB.toInt() else 0xFF555348.toInt()
    private val danger = if (dark) 0xFFFFB2AC.toInt() else 0xFFA03436.toInt()
    private val bold = translationTypeface(activity, "ExtraBold")
    private val semibold = translationTypeface(activity, "SemiBold")

    fun show(running: Boolean, onAction: () -> Unit, onCancel: () -> Unit): Dialog {
        val dialog = Dialog(activity)
        dialog.requestWindowFeature(Window.FEATURE_NO_TITLE)
        val panel = LinearLayout(activity).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(18), dp(18), dp(18))
        }
        val scroller = ScrollView(activity).apply {
            isVerticalScrollBarEnabled = false
            isClickable = true
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
            background = shape(surface, 20)
            clipToOutline = true
            addView(panel)
        }
        fun append(view: View, gap: Int = 16) {
            panel.addView(view, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(gap) })
        }
        append(LinearLayout(activity).apply {
            gravity = Gravity.CENTER_VERTICAL
            minimumHeight = dp(40)
            addView(icon("Translate", accent).apply {
                setPadding(dp(9), dp(9), dp(9), dp(9))
                background = shape(inset, 10)
            }, LinearLayout.LayoutParams(dp(38), dp(38)))
            addView(label(if (running) words.running else words.title, 21, 26, ink, true).apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) isAccessibilityHeading = true
            }, LinearLayout.LayoutParams(0, -2, 1f).apply { leftMargin = dp(11) })
        }, gap = 0)
        if (!running) {
            append(label(words.permissions, 15, 21, ink).apply { minimumHeight = dp(63) })
            append(label(words.dataDisclosure, 13, 18, muted).apply {
                minimumHeight = dp(60)
                setPadding(dp(12), dp(12), dp(12), dp(12))
                background = shape(inset, 10)
            })
        }
        append(button(
            if (running) words.stop else words.start,
            if (running) danger else Color.WHITE,
            if (running) surface else accent,
            outline = running,
            symbol = if (running) "Stop" else null,
        ) { dialog.dismiss(); onAction() })
        append(button(words.cancel, ink, surface, outline = true) {
            dialog.dismiss()
            onCancel()
        }, gap = 8)
        val backdrop = FrameLayout(activity).apply {
            setBackgroundColor(0x75171611)
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
            setOnClickListener { dialog.cancel() }
            addView(scroller, FrameLayout.LayoutParams(
                minOf(dp(372), (activity.resources.displayMetrics.widthPixels - dp(32)).coerceAtLeast(1)),
                -2,
                Gravity.CENTER,
            ))
        }
        dialog.setContentView(backdrop)
        dialog.setOnCancelListener { onCancel() }
        dialog.setCanceledOnTouchOutside(true)
        dialog.show()
        dialog.window?.apply {
            setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                addFlags(WindowManager.LayoutParams.FLAG_BLUR_BEHIND)
                attributes = attributes.apply { blurBehindRadius = dp(4) }
            }
            setLayout(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
            )
        }
        return dialog
    }

    private fun label(value: String, size: Int, line: Int, color: Int, strong: Boolean = false) =
        TextView(activity).apply {
            text = value
            textSize = size.toFloat()
            typeface = if (strong) bold else semibold
            setTextColor(color)
            includeFontPadding = false
            gravity = Gravity.CENTER_VERTICAL
            TextViewCompat.setLineHeight(this, dp(line))
        }

    private fun button(
        title: String,
        color: Int,
        fill: Int,
        outline: Boolean,
        symbol: String? = null,
        onClick: () -> Unit,
    ) = LinearLayout(activity).apply {
        gravity = Gravity.CENTER
        minimumHeight = dp(52)
        setPadding(dp(14), dp(8), dp(14), dp(8))
        background = RippleDrawable(ColorStateList.valueOf(0x1C292822), shape(fill, 12, outline), null)
        if (symbol != null) {
            addView(icon(symbol, color), LinearLayout.LayoutParams(dp(18), dp(18)).apply {
                marginEnd = dp(8)
            })
        }
        addView(label(title, 15, 20, color, true).apply {
            gravity = Gravity.CENTER
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        })
        contentDescription = title
        accessibilityDelegate = object : View.AccessibilityDelegate() {
            override fun onInitializeAccessibilityNodeInfo(host: View, info: android.view.accessibility.AccessibilityNodeInfo) {
                super.onInitializeAccessibilityNodeInfo(host, info)
                info.className = android.widget.Button::class.java.name
            }
        }
        isFocusable = true
        setOnClickListener { onClick() }
    }

    private fun icon(asset: String, tint: Int) = ImageView(activity).apply {
        val bitmap = runCatching {
            activity.assets.open("flutter_assets/assets/images/screen_translation/$asset.png")
                .use { BitmapFactory.decodeStream(it) }
        }.getOrNull()
        setImageBitmap(bitmap)
        setColorFilter(tint)
        scaleType = ImageView.ScaleType.FIT_CENTER
        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
    }

    private fun shape(color: Int, radius: Int, outline: Boolean = false) = GradientDrawable().apply {
        cornerRadius = dp(radius).toFloat()
        setColor(color)
        if (outline) setStroke(dp(1), border)
    }

    private fun dp(value: Int) = (value * activity.resources.displayMetrics.density).roundToInt()
}

internal fun translationTypeface(context: Context, weight: String): Typeface =
    runCatching {
        Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/gilroy/Gilroy-$weight.ttf")
    }.getOrElse {
        Typeface.create("sans-serif", Typeface.BOLD)
    }
