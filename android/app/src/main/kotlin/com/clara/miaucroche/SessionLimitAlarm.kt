package com.clara.miaucroche

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import java.util.UUID

class SessionLimitAlarm : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val token = intent.data?.schemeSpecificPart ?: return
        val preferences = preferences(context)
        if (token != preferences.getString(TOKEN, null)) return
        val sessionId = preferences.getString(SESSION_ID, null) ?: return
        cancelScheduled(context)
        deliver(context, sessionId)
    }

    companion object {
        private const val TOKEN = "alarmToken"
        private const val SESSION_ID = "sessionId"
        private const val ALERT_TIME = "alertTime"
        private const val PRECISE = "precise"
        private const val DELIVERED = "deliveredSessions"

        private fun preferences(context: Context) =
            context.getSharedPreferences("session_limit_alarm", Context.MODE_PRIVATE)

        private fun alarmManager(context: Context) =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        fun canSchedulePrecisely(context: Context) =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                alarmManager(context).canScheduleExactAlarms()

        fun refreshPrecision(context: Context) {
            val preferences = preferences(context)
            if (preferences.getBoolean(PRECISE, false) || !canSchedulePrecisely(context)) return
            val sessionId = preferences.getString(SESSION_ID, null) ?: return
            update(context, sessionId, preferences.getLong(ALERT_TIME, 0L))
        }

        fun update(context: Context, sessionId: String?, alertAt: Long?) {
            val preferences = preferences(context)
            val delivered = preferences.getStringSet(DELIVERED, emptySet()).orEmpty()
            if (sessionId == null || alertAt == null || sessionId in delivered) {
                cancelScheduled(context)
                return
            }

            val precise = canSchedulePrecisely(context)
            val currentToken = preferences.getString(TOKEN, null)
            if (currentToken != null &&
                sessionId == preferences.getString(SESSION_ID, null) &&
                alertAt == preferences.getLong(ALERT_TIME, 0L) &&
                precise == preferences.getBoolean(PRECISE, false) &&
                pendingIntent(context, currentToken, PendingIntent.FLAG_NO_CREATE) != null
            ) return

            cancelScheduled(context)
            val remaining = alertAt - System.currentTimeMillis()
            if (remaining <= 0L) {
                deliver(context, sessionId)
                return
            }

            val token = UUID.randomUUID().toString()
            val pending = requireNotNull(pendingIntent(context, token, 0))
            preferences.edit()
                .putString(TOKEN, token)
                .putString(SESSION_ID, sessionId)
                .putLong(ALERT_TIME, alertAt)
                .putBoolean(PRECISE, precise)
                .apply()

            val alarm = alarmManager(context)
            val deadline = SystemClock.elapsedRealtime() + remaining
            if (precise) {
                try {
                    alarm.setExactAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, deadline, pending)
                    return
                } catch (_: SecurityException) {
                    preferences.edit().putBoolean(PRECISE, false).apply()
                }
            }
            alarm.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, deadline, pending)
        }

        private fun pendingIntent(context: Context, token: String, flags: Int): PendingIntent? {
            val intent = Intent(context, SessionLimitAlarm::class.java).apply {
                data = Uri.fromParts("miaucroche-session-alarm", token, null)
            }
            return PendingIntent.getBroadcast(
                context,
                0,
                intent,
                flags or PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_ONE_SHOT,
            )
        }

        private fun cancelScheduled(context: Context) {
            val preferences = preferences(context)
            val token = preferences.getString(TOKEN, null) ?: return
            pendingIntent(context, token, PendingIntent.FLAG_NO_CREATE)?.let {
                alarmManager(context).cancel(it)
                it.cancel()
            }
            preferences.edit()
                .remove(TOKEN)
                .remove(SESSION_ID)
                .remove(ALERT_TIME)
                .remove(PRECISE)
                .apply()
        }

        private fun deliver(context: Context, sessionId: String) {
            if (!CrochetNotifications.areEnabled(context)) return
            val preferences = preferences(context)
            val delivered = preferences.getStringSet(DELIVERED, emptySet()).orEmpty()
            if (sessionId in delivered) return
            CrochetNotifications.showSessionLimit(context)
            preferences.edit().putStringSet(DELIVERED, delivered + sessionId).apply()
        }
    }
}
