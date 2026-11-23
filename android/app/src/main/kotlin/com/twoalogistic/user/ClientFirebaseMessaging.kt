package com.twoalogistic.user

import android.content.Context
import android.content.Intent
import com.google.firebase.messaging.RemoteMessage
import io.appmetrica.analytics.push.provider.firebase.AppMetricaMessagingService
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingReceiver
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService

class ClientFirebaseMessagingService : FlutterFirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        if (AppMetricaMessagingService.isNotificationRelatedToSDK(message)) {
            AppMetricaMessagingService().processPush(this, message)
        } else {
            super.onMessageReceived(message)
        }
    }

    override fun onNewToken(token: String) {
        super.onNewToken(token)
        AppMetricaMessagingService().processToken(this, token)
    }
}

class ClientFirebaseMessagingReceiver : FlutterFirebaseMessagingReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val extras = intent.extras ?: return
        if (!AppMetricaMessagingService.isNotificationRelatedToSDK(RemoteMessage(extras))) {
            super.onReceive(context, intent)
        }
    }
}
