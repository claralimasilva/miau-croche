package com.clara.miaucroche

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.os.SystemClock
import android.net.Uri
import java.util.UUID
import java.text.NumberFormat

class ProjectWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        val field = when (intent.action) {
            ADD_STITCH -> STITCHES
            ADD_ROW -> ROWS
            else -> {
                super.onReceive(context, intent)
                return
            }
        }
        val preferences = preferences(context)
        val id = preferences.getString(COUNTER_ID, null) ?: return
        if (intent.data?.schemeSpecificPart != id) return
        val key = countKey(id, field)
        preferences.edit().putInt(key, preferences.getInt(key, 0) + 1).apply()
        refresh(context)
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        if (appWidgetIds.isEmpty()) return
        val preferences = preferences(context)
        val projectId = preferences.getString(PROJECT_ID, null)
        val name = preferences.getString(PROJECT_NAME, null)
        val counterId = preferences.getString(COUNTER_ID, null)
        val source = source(context)
        fun displayed(field: String): Int {
            val baseline = preferences.getInt(field, 0)
            if (counterId == null) return baseline
            val applied = if (preferences.getString(SYNC_SOURCE, null) == source) {
                preferences.getInt("synced:$field", 0)
            } else 0
            val count = preferences.getInt(countKey(counterId, field), 0)
            return (baseline + (count - applied).coerceAtLeast(0)).coerceAtMost(999999)
        }
        val stitches = displayed(STITCHES)
        val rows = displayed(ROWS)
        val runningSince = preferences.getLong(RUNNING_SINCE, 0)
        val runningSeconds = if (runningSince == 0L) 0 else {
            (System.currentTimeMillis() - runningSince).coerceAtLeast(0L) / 1000L
        }
        val base = SystemClock.elapsedRealtime() -
            (preferences.getInt(SECONDS, 0) + runningSeconds) * 1000L
        val launch = Intent(context, MainActivity::class.java).apply {
            action = ACTION_OPEN_PROJECT
            putExtra(PROJECT_ID, projectId)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val tap = PendingIntent.getActivity(
            context,
            0,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        fun increment(actionName: String): PendingIntent {
            val intent = Intent(context, ProjectWidgetProvider::class.java).apply {
                action = actionName
                data = Uri.fromParts("miaucroche-counter", requireNotNull(counterId), null)
            }
            return PendingIntent.getBroadcast(context, 0, intent, PendingIntent.FLAG_IMMUTABLE)
        }
        val views = RemoteViews(context.packageName, R.layout.project_widget).apply {
            setTextViewText(
                R.id.widget_project_name,
                name ?: context.getString(R.string.project_widget_label),
            )
            setTextViewText(
                R.id.widget_stitches,
                if (projectId == null) context.getString(R.string.project_widget_pick)
                else context.resources.getQuantityString(
                    R.plurals.project_widget_stitches,
                    stitches,
                    NumberFormat.getIntegerInstance().format(stitches),
                ),
            )
            setViewVisibility(R.id.widget_controls, if (counterId == null) android.view.View.GONE else android.view.View.VISIBLE)
            if (counterId != null) {
                setTextViewText(R.id.widget_rows, context.resources.getQuantityString(
                    R.plurals.project_widget_rows, rows, NumberFormat.getIntegerInstance().format(rows),
                ))
                setChronometer(R.id.widget_time, base, null, runningSince != 0L)
                setOnClickPendingIntent(R.id.widget_add_stitch, increment(ADD_STITCH))
                setOnClickPendingIntent(R.id.widget_add_row, increment(ADD_ROW))
            }
            setOnClickPendingIntent(R.id.widget_root, tap)
        }
        manager.updateAppWidget(appWidgetIds, views)
    }

    companion object {
        const val ACTION_OPEN_PROJECT = "com.clara.miaucroche.OPEN_PROJECT_WIDGET"
        const val PROJECT_ID = "projectId"
        private const val COUNTER_ID = "counterId"
        private const val PROJECT_NAME = "name"
        private const val STITCHES = "stitches"
        private const val ROWS = "rows"
        private const val SECONDS = "seconds"
        private const val RUNNING_SINCE = "runningSince"
        private const val SYNC_SOURCE = "widgetSource"
        private const val ADD_STITCH = "com.clara.miaucroche.WIDGET_ADD_STITCH"
        private const val ADD_ROW = "com.clara.miaucroche.WIDGET_ADD_ROW"
        private const val COUNT_PREFIX = "increments/"

        private fun countKey(id: String, field: String) = "$COUNT_PREFIX$field/$id"

        private fun source(context: Context): String {
            val prefs = preferences(context)
            prefs.getString("source", null)?.let { return it }
            val id = UUID.randomUUID().toString()
            prefs.edit().putString("source", id).apply()
            return id
        }

        fun readCounts(context: Context): Map<String, Any> {
            val prefs = preferences(context)
            val counters = prefs.all.keys.asSequence()
                .filter { it.startsWith(COUNT_PREFIX) }
                .map { it.removePrefix(COUNT_PREFIX).substringAfter('/') }
                .distinct()
                .associateWith { id ->
                    listOf(prefs.getInt(countKey(id, STITCHES), 0), prefs.getInt(countKey(id, ROWS), 0))
                }
            return mapOf("source" to source(context), "counters" to counters)
        }

        private fun preferences(context: Context) =
            context.getSharedPreferences("project_widget", Context.MODE_PRIVATE)

        fun readSelection(context: Context): MutableMap<String, String?> {
            val preferences = preferences(context)
            return mutableMapOf(
                PROJECT_ID to preferences.getString(PROJECT_ID, null),
                COUNTER_ID to preferences.getString(COUNTER_ID, null),
            )
        }

        fun update(context: Context, project: Map<*, *>?) {
            preferences(context).edit()
                .putString(PROJECT_ID, project?.get(PROJECT_ID) as? String)
                .putString(COUNTER_ID, project?.get(COUNTER_ID) as? String)
                .putString(PROJECT_NAME, project?.get(PROJECT_NAME) as? String)
                .putInt(STITCHES, project?.get(STITCHES) as? Int ?: 0)
                .putInt(ROWS, project?.get(ROWS) as? Int ?: 0)
                .putInt(SECONDS, project?.get(SECONDS) as? Int ?: 0)
                .putLong(RUNNING_SINCE, (project?.get(RUNNING_SINCE) as? Number)?.toLong() ?: 0L)
                .putString(SYNC_SOURCE, project?.get(SYNC_SOURCE) as? String)
                .putInt("synced:$STITCHES", project?.get("widgetStitches") as? Int ?: 0)
                .putInt("synced:$ROWS", project?.get("widgetRows") as? Int ?: 0)
                .apply()
            refresh(context)
        }

        private fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val provider = ComponentName(context, ProjectWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(provider)
            ProjectWidgetProvider().onUpdate(context, manager, ids)
        }
    }
}
