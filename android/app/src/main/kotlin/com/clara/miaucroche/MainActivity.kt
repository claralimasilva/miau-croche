package com.clara.miaucroche

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private var notificationPermissionResult: MethodChannel.Result? = null
    private val channelName = "com.clara.miaucroche/app"
    private val notificationChannelId = "miau_croche_alerts_v1"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "initializeNotifications" -> {
                        createNotificationChannel()
                        result.success(null)
                    }
                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                        ) {
                            if (notificationPermissionResult != null) {
                                result.error("REQUEST_IN_PROGRESS", "A solicitação de permissão já está aberta.", null)
                            } else {
                                notificationPermissionResult = result
                                requestPermissions(
                                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                    NOTIFICATION_PERMISSION_REQUEST
                                )
                            }
                        } else {
                            result.success(notificationManager().areNotificationsEnabled())
                        }
                    }
                    "showTestNotification" -> {
                        if (!notificationManager().areNotificationsEnabled()) {
                            result.error("PERMISSION_DENIED", "Notificações desativadas.", null)
                        } else {
                            showTestNotification()
                            result.success(null)
                        }
                    }
                    "verifyApk" -> {
                        val path = call.argument<String>("path")
                        val expected = call.argument<String>("expectedCertificate")
                        if (path == null || expected == null) {
                            result.error("INVALID_ARGUMENT", "Caminho ou certificado ausente.", null)
                        } else {
                            result.success(verifyApk(path, expected))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIFICATION_PERMISSION_REQUEST) {
            val permissionResult = notificationPermissionResult ?: return
            notificationPermissionResult = null
            permissionResult.success(
                grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
            )
        }
    }

    private fun notificationManager() =
        getSystemService(NOTIFICATION_SERVICE) as NotificationManager

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val sound = Uri.parse("android.resource://$packageName/raw/miau_alerta")
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val channel = NotificationChannel(
            notificationChannelId,
            "Lembretes do Miau Crochê",
            NotificationManager.IMPORTANCE_DEFAULT
        ).apply {
            description = "Alertas e lembretes do aplicativo"
            setSound(sound, attributes)
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 250, 150, 250)
        }
        notificationManager().createNotificationChannel(channel)
    }

    private fun showTestNotification() {
        val notification = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, notificationChannelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
                .setSound(Uri.parse("android.resource://$packageName/raw/miau_alerta"))
                .setVibrate(longArrayOf(0, 250, 150, 250))
        }
        notification
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("Miau Crochê")
            .setContentText("Este é um alerta de teste.")
            .setAutoCancel(true)
        notificationManager().notify(7301, notification.build())
    }

    private fun verifyApk(path: String, expectedCertificate: String): Map<String, Any> {
        val archive = File(path)
        if (!archive.exists()) return mapOf("valid" to false)
        val flags = if (Build.VERSION.SDK_INT >=  P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_SIGNATURES
        }
        val info = packageManager.getPackageArchiveInfo(archive.absolutePath, flags)
            ?: return mapOf("valid" to false)
        if (info.packageName != packageName) return mapOf("valid" to false)
        val signatures = if (Build.VERSION.SDK_INT >= P) {
            info.signingInfo?.apkContentsSigners
        } else {
            @Suppress("DEPRECATION")
            info.signatures
        } ?: return mapOf("valid" to false)
        val actual = signatures.firstOrNull()?.toByteArray()?.let { bytes ->
            MessageDigest.getInstance("SHA-256").digest(bytes)
                .joinToString(":") { "%02X".format(it) }
        } ?: return mapOf("valid" to false)
        val versionCode = if (Build.VERSION.SDK_INT >= 28) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
        return mapOf(
            "valid" to actual.equals(expectedCertificate, ignoreCase = true),
            "versionCode" to versionCode.toInt(),
        )
    }

    companion object {
        private const val NOTIFICATION_PERMISSION_REQUEST = 7302
        private const val P = Build.VERSION_CODES.P
    }
}
