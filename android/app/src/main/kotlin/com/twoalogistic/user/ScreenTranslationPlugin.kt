package com.twoalogistic.user

import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.net.URL

internal class ScreenTranslationPlugin :
    FlutterPlugin, ActivityAware, PluginRegistry.ActivityResultListener {
    private var appContext: Context? = null
    private var binding: ActivityPluginBinding? = null
    private lateinit var channel: MethodChannel
    private var pending: Launch? = null
    private var dialog: AlertDialog? = null

    private data class Launch(
        val config: ScreenTranslationConfig,
        val result: MethodChannel.Result,
    )

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "com.twoalogistic.user/screen_translation")
        channel.setMethodCallHandler(::onCall)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        cancel()
        ScreenTranslationService.stop(binding.applicationContext)
        appContext = null
        channel.setMethodCallHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        this.binding = binding
        binding.addActivityResultListener(this)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = detach()
    override fun onDetachedFromActivity() = detach()

    private fun detach() {
        binding?.removeActivityResultListener(this)
        binding = null
        cancel()
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        val activity = binding?.activity
        when (call.method) {
            "stop" -> {
                cancel()
                appContext?.let { ScreenTranslationService.stop(it) }
                result.success(null)
            }
            "present" -> {
                if (activity == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                    result.error("UNSUPPORTED_ANDROID", null, null)
                    return
                }
                if (pending != null) {
                    result.success(false)
                    return
                }
                if (dialog?.isShowing == true) {
                    result.success(false)
                    return
                }
                val config = try {
                    val endpoint = URL(requireNotNull(call.argument<String>("endpoint")))
                    require(endpoint.protocol == "https" && endpoint.host.isNotBlank())
                    require(endpoint.userInfo == null && endpoint.query == null && endpoint.ref == null)
                    require(endpoint.path.endsWith("/screen-translate/v1"))
                    val token = requireNotNull(call.argument<String>("accessToken"))
                    require(token.isNotBlank() && token.none { it == '\r' || it == '\n' })
                    val appearance = call.argument<Map<String, Any>>("appearance").orEmpty()
                    ScreenTranslationConfig(
                        endpoint = endpoint,
                        token = token,
                        accent = (appearance["primary"] as? Number)?.toInt() ?: 0xFFFF6537.toInt(),
                        chineseUi = appearance["language"] == "zh",
                    )
                } catch (_: Exception) {
                    result.error("INVALID_SESSION", null, null)
                    return
                }
                if (ScreenTranslationService.isRunning) {
                    val words = ScreenTranslationWords(config.chineseUi)
                    dialog?.dismiss()
                    dialog = AlertDialog.Builder(activity)
                        .setMessage(words.running)
                        .setNegativeButton(words.cancel, null)
                        .setPositiveButton(words.stop) { _, _ -> ScreenTranslationService.stop(activity) }
                        .show()
                    result.success(true)
                    return
                }
                pending = Launch(config, result)
                val words = ScreenTranslationWords(config.chineseUi)
                dialog = AlertDialog.Builder(activity)
                    .setTitle(words.title)
                    .setMessage(words.disclosure)
                    .setNegativeButton(words.cancel) { _, _ -> cancel() }
                    .setPositiveButton(words.start) { _, _ -> requestPermission(activity) }
                    .setOnCancelListener { cancel() }
                    .show()
            }
            else -> result.notImplemented()
        }
    }

    private fun requestPermission(activity: Activity) {
        try {
            if (Settings.canDrawOverlays(activity)) {
                requestCapture(activity)
            } else {
                val settings = Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:${activity.packageName}"),
                )
                activity.startActivityForResult(settings, OVERLAY_REQUEST)
            }
        } catch (_: Exception) {
            fail()
        }
    }

    private fun requestCapture(activity: Activity) {
        try {
            val projection = activity.getSystemService(MediaProjectionManager::class.java)
            activity.startActivityForResult(projection.createScreenCaptureIntent(), CAPTURE_REQUEST)
        } catch (_: Exception) {
            fail()
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != OVERLAY_REQUEST && requestCode != CAPTURE_REQUEST) return false
        val launch = pending ?: return true
        val activity = binding?.activity ?: return true
        when (requestCode) {
            OVERLAY_REQUEST -> {
                if (Settings.canDrawOverlays(activity)) requestCapture(activity) else cancel()
            }
            CAPTURE_REQUEST -> {
                pending = null
                if (resultCode != Activity.RESULT_OK || data == null) {
                    launch.result.success(false)
                } else {
                    try {
                        ScreenTranslationService.launch(activity, data, launch.config)
                        launch.result.success(true)
                    } catch (_: Exception) {
                        launch.result.error("START_FAILED", null, null)
                    }
                }
            }
        }
        return true
    }

    private fun cancel() {
        dialog?.dismiss()
        dialog = null
        val launch = pending
        pending = null
        launch?.result?.success(false)
    }

    private fun fail() {
        val launch = pending
        pending = null
        launch?.result?.error("START_FAILED", null, null)
    }

    private companion object {
        const val OVERLAY_REQUEST = 0x27A1
        const val CAPTURE_REQUEST = 0x27A2
    }
}
