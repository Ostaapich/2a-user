package com.twoalogistic.user

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.webkit.JavascriptInterface
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONObject

internal class KorobyshViewFactory(private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    companion object {
        const val TYPE = "com.twoalogistic.user/korobysh"
    }

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        KorobyshView(context, MethodChannel(messenger, "$TYPE/$viewId"))
}

/** Only bundled pages and models are loaded. Flutter keeps ownership of the game state. */
private class KorobyshView(
    context: Context,
    private val channel: MethodChannel
) : PlatformView {
    private val container = FrameLayout(context)
    private val main = Handler(Looper.getMainLooper())
    private var web: WebView? = null

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method != "load" && call.method != "state") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val value = call.arguments as? String
            if (value.isNullOrEmpty()) {
                result.error("INVALID_SCENE", null, null)
                return@setMethodCallHandler
            }
            try {
                if (call.method == "load") {
                    load(value)
                } else {
                    val state = JSONObject.quote(value)
                    web?.evaluateJavascript("window.receiveState(JSON.parse($state));", null)
                }
                result.success(null)
            } catch (_: RuntimeException) {
                // Android System WebView can be missing or disabled on this device.
                destroyWebView()
                channel.invokeMethod("event", "stage-unavailable")
                result.error("SCENE_UNAVAILABLE", null, null)
            }
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun load(html: String) {
        destroyWebView()
        val page = WebView(container.context)
        web = page
        page.setBackgroundColor(Color.TRANSPARENT)
        page.settings.apply {
            blockNetworkLoads = true
            allowFileAccess = false
            allowContentAccess = false
            setSupportZoom(false)
            javaScriptEnabled = true
        }
        page.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) = true

            override fun onReceivedError(
                view: WebView, request: WebResourceRequest, error: WebResourceError
            ) {
                if (request.isForMainFrame && view === web) {
                    channel.invokeMethod("event", "stage-unavailable")
                }
            }

            override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
                if (view === web) {
                    destroyWebView()
                    channel.invokeMethod("event", "stage-unavailable")
                }
                return true
            }
        }
        page.addJavascriptInterface(object {
            @JavascriptInterface
            fun postMessage(message: String?) {
                if (message == null || message.length > 80) return
                if (message != "stage-ready" && message != "stage-unavailable" &&
                    message != "close" && !message.startsWith("hit:")) return
                // JavascriptInterface calls come from WebView's private thread.
                main.post {
                    if (web === page) channel.invokeMethod("event", message)
                }
            }
        }, "Korobysh")
        container.addView(page, MATCH_PARENT, MATCH_PARENT)
        page.loadDataWithBaseURL("about:blank", html, "text/html", "UTF-8", null)
    }

    override fun getView(): View = container

    private fun destroyWebView() {
        val page = web ?: return
        web = null
        container.removeView(page)
        page.destroy()
    }

    override fun dispose() {
        channel.setMethodCallHandler(null)
        destroyWebView()
        main.removeCallbacksAndMessages(null)
    }
}
