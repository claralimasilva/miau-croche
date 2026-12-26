package com.clara.miaucroche

import android.Manifest
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private var notificationPermissionResult: MethodChannel.Result? = null
    private var resumedForScreenLock = false
    private val channelName = "com.clara.miaucroche/app"

    private var projectWidgetChannel: MethodChannel? = null
    private var pendingProjectWidgetLaunch: Intent? = null
    private var counterSound: SoundPool? = null
    private var counterSample = 0
    private var counterSoundReady = false

    private fun prepareCounterSound() {
        val pool = SoundPool.Builder()
            .setMaxStreams(1)
            .setAudioAttributes(AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build())
            .build()
        counterSound = pool
        pool.setOnLoadCompleteListener { loaded, sample, status ->
            if (loaded === counterSound && sample == counterSample) {
                counterSoundReady = status == 0
            }
        }
        try {
            val key = FlutterInjector.instance().flutterLoader()
                .getLookupKeyForAsset("assets/sounds/counter_click.wav")
            assets.openFd(key).use { counterSample = pool.load(it, 1) }
        } catch (_: Exception) {
            pool.release()
            counterSound = null
        }
    }

    private fun playCounterSound() {
        val audio = getSystemService(AUDIO_SERVICE) as AudioManager
        if (!resumedForScreenLock || !counterSoundReady ||
            audio.ringerMode != AudioManager.RINGER_MODE_NORMAL) return
        counterSound?.play(counterSample, 0.55f, 0.55f, 1, 0, 1f)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        prepareCounterSound()
        if (intent?.action == ProjectWidgetProvider.ACTION_OPEN_PROJECT) {
            pendingProjectWidgetLaunch = intent
        }
        projectWidgetChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.clara.miaucroche/project_widget",
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "readState" -> {
                        val state = mutableMapOf<String, String?>()
                        pendingProjectWidgetLaunch?.let { launch ->
                            state["launchProjectId"] =
                                launch.getStringExtra(ProjectWidgetProvider.PROJECT_ID)
                            state["launchCounterId"] =
                                launch.getStringExtra(ProjectWidgetProvider.COUNTER_ID)
                            pendingProjectWidgetLaunch = null
                        }
                        result.success(state)
                    }
                    "readCounts" -> result.success(ProjectWidgetProvider.readCounts(this@MainActivity))
                    "openVideo" -> {
                        val uri = (call.arguments as? String)?.let { Uri.parse(it) }
                        val opened = if (uri != null && uri.scheme in listOf("http", "https")) {
                            try {
                                startActivity(Intent(Intent.ACTION_VIEW, uri))
                                true
                            } catch (_: android.content.ActivityNotFoundException) {
                                false
                            }
                        } else false
                        result.success(opened)
                    }
                    "openThemeSettings" -> {
                        val hasWidgets = ProjectWidgetThemeActivity.widgetIds(this@MainActivity).isNotEmpty()
                        if (hasWidgets) {
                            startActivity(Intent(this@MainActivity, ProjectWidgetThemeActivity::class.java))
                        }
                        result.success(hasWidgets)
                    }
                    "requestPin" -> {
                        val manager = AppWidgetManager.getInstance(this@MainActivity)
                        val requested = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            manager.isRequestPinAppWidgetSupported &&
                            manager.requestPinAppWidget(
                                ComponentName(this@MainActivity, ProjectWidgetProvider::class.java),
                                null,
                                null,
                            )
                        result.success(requested)
                    }
                    "updateProjects" -> {
                        ProjectWidgetProvider.update(
                            this@MainActivity,
                            call.argument<List<*>>("projects").orEmpty(),
                            call.argument<String>("selectCounterId"),
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "playCounterClick" -> {
                        playCounterSound()
                        result.success(null)
                    }
                    "setCounterScreenOn" -> {
                        if (resumedForScreenLock && call.arguments == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            clearCounterScreenOn()
                        }
                        result.success(null)
                    }
                    "initializeNotifications" -> {
                        CrochetNotifications.createChannel(this)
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
                            result.success(CrochetNotifications.areEnabled(this))
                        }
                    }
                    "showTestNotification" -> {
                        if (!CrochetNotifications.areEnabled(this)) {
                            result.error("PERMISSION_DENIED", "Notificações desativadas.", null)
                        } else {
                            CrochetNotifications.showTest(this)
                            result.success(null)
                        }
                    }
                    "syncSessionLimit" -> {
                        SessionLimitAlarm.update(
                            this,
                            call.argument<String>("sessionId"),
                            call.argument<Number>("alertAt")?.toLong(),
                        )
                        result.success(null)
                    }
                    "canSchedulePreciseAlerts" -> {
                        result.success(SessionLimitAlarm.canSchedulePrecisely(this))
                    }
                    "openPreciseAlertSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            startActivity(Intent(
                                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.fromParts("package", packageName, null),
                            ))
                        }
                        result.success(null)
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

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == ProjectWidgetProvider.ACTION_OPEN_PROJECT) {
            pendingProjectWidgetLaunch = intent
            projectWidgetChannel?.invokeMethod("launchAvailable", null)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        clearCounterScreenOn()
        counterSound?.release()
        counterSound = null
        counterSoundReady = false
        projectWidgetChannel?.setMethodCallHandler(null)
        projectWidgetChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onResume() {
        resumedForScreenLock = true
        super.onResume()
        SessionLimitAlarm.refreshPrecision(this)
    }

    override fun onPause() {
        resumedForScreenLock = false
        clearCounterScreenOn()
        super.onPause()
    }

    private fun clearCounterScreenOn() {
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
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
