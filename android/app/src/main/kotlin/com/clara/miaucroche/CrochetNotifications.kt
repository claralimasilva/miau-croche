package com.clara.miaucroche

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build

internal object CrochetNotifications {
    private const val CHANNEL_ID = "miau_croche_alerts_v2"
    private val vibration = longArrayOf(0, 250, 150, 250)

    private fun manager(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun sound(context: Context) =
        Uri.parse("android.resource://${context.packageName}/raw/miau_alerta")

    fun areEnabled(context: Context) = manager(context).areNotificationsEnabled()

    fun createChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Lembretes do Miau Crochê",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "Alertas e lembretes do aplicativo"
            setSound(sound(context), attributes)
            enableVibration(true)
            vibrationPattern = vibration
        }
        manager(context).createNotificationChannel(channel)
    }

    fun showTest(context: Context) {
        manager(context).notify(
            7301,
            buildNotification(context, "Miau Crochê", "Este é um alerta de teste.").build(),
        )
    }

    fun showSessionLimit(context: Context) {
        val title = "Seu tempo de crochê acabou"
        val message = "Hora de parar e fazer uma pausa!"
        val openApp = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openAppIntent = PendingIntent.getActivity(
            context, 7303, openApp, PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = buildNotification(context, title, message)
            .setContentIntent(openAppIntent)
            .setStyle(Notification.BigTextStyle().bigText(message))
            .build()
        manager(context).notify(7303, notification)
    }

    private fun buildNotification(context: Context, title: String, message: String): Notification.Builder {
        createChannel(context)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setSound(sound(context))
                .setVibrate(vibration)
        }
        return builder
            .setSmallIcon(R.drawable.ic_stat_paw)
            .setContentTitle(title)
            .setContentText(message)
            .setAutoCancel(true)
    }
}
