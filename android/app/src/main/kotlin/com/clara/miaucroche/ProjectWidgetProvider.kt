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
import org.json.JSONArray
import org.json.JSONObject
import android.view.View

class ProjectWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == PREVIOUS || intent.action == NEXT) {
            val entries = catalog(context)
            if (entries.size < 2) return
            val index = selectedIndex(context, entries)
            val step = if (intent.action == NEXT) 1 else -1
            val next = entries[(index + step + entries.size) % entries.size]
            preferences(context).edit().putString(COUNTER_ID, next.getString(COUNTER_ID)).apply()
            refresh(context)
            return
        }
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
        val entries = catalog(context)
        val entry = entries.getOrNull(selectedIndex(context, entries))
        val projectId = entry?.optionalString(PROJECT_ID)
        val name = entry?.optionalString(PROJECT_NAME)
        val counterId = entry?.optionalString(COUNTER_ID)
        val source = source(context)
        fun displayed(field: String): Int {
            val baseline = entry?.optInt(field) ?: 0
            if (counterId == null) return baseline
            val applied = if (entry?.optionalString(SYNC_SOURCE) == source) {
                entry?.optInt(if (field == STITCHES) "widgetStitches" else "widgetRows") ?: 0
            } else 0
            val count = preferences.getInt(countKey(counterId, field), 0)
            return (baseline + (count - applied).coerceAtLeast(0)).coerceAtMost(999999)
        }
        val stitches = displayed(STITCHES)
        val rows = displayed(ROWS)
        val runningSince = entry?.optLong(RUNNING_SINCE) ?: 0L
        val runningSeconds = if (runningSince == 0L) 0 else {
            (System.currentTimeMillis() - runningSince).coerceAtLeast(0L) / 1000L
        }
        val base = SystemClock.elapsedRealtime() -
            ((entry?.optInt(SECONDS) ?: 0) + runningSeconds) * 1000L
        val launch = Intent(context, MainActivity::class.java).apply {
            action = ACTION_OPEN_PROJECT
            putExtra(PROJECT_ID, projectId)
            putExtra(COUNTER_ID, counterId)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val tap = PendingIntent.getActivity(
            context,
            0,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        fun action(actionName: String, id: String? = null): PendingIntent {
            val intent = Intent(context, ProjectWidgetProvider::class.java).apply {
                action = actionName
                if (id != null) data = Uri.fromParts("miaucroche-counter", id, null)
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
                if (counterId == null) context.getString(R.string.project_widget_pick)
                else context.resources.getQuantityString(
                    R.plurals.project_widget_stitches,
                    stitches,
                    NumberFormat.getIntegerInstance().format(stitches),
                ),
            )
            val arrows = if (entries.size > 1) View.VISIBLE else View.GONE
            setViewVisibility(R.id.widget_previous, arrows)
            setViewVisibility(R.id.widget_next, arrows)
            setOnClickPendingIntent(R.id.widget_previous, action(PREVIOUS))
            setOnClickPendingIntent(R.id.widget_next, action(NEXT))
            setViewVisibility(R.id.widget_controls, if (counterId == null) View.GONE else View.VISIBLE)
            if (counterId != null) {
                setTextViewText(R.id.widget_rows, context.resources.getQuantityString(
                    R.plurals.project_widget_rows, rows, NumberFormat.getIntegerInstance().format(rows),
                ))
                setChronometer(R.id.widget_time, base, null, runningSince != 0L)
                setOnClickPendingIntent(R.id.widget_add_stitch, action(ADD_STITCH, counterId))
                setOnClickPendingIntent(R.id.widget_add_row, action(ADD_ROW, counterId))
            }
            setOnClickPendingIntent(R.id.widget_root, tap)
        }
        manager.updateAppWidget(appWidgetIds, views)
    }

    companion object {
        const val ACTION_OPEN_PROJECT = "com.clara.miaucroche.OPEN_PROJECT_WIDGET"
        const val PROJECT_ID = "projectId"
        const val COUNTER_ID = "counterId"
        private const val CATALOG = "catalog"
        private const val PREVIOUS = "com.clara.miaucroche.WIDGET_PREVIOUS"
        private const val NEXT = "com.clara.miaucroche.WIDGET_NEXT"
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

        private fun JSONObject.optionalString(key: String): String? =
            if (isNull(key)) null else optString(key)

        private fun catalog(context: Context): List<JSONObject> {
            val raw = preferences(context).getString(CATALOG, null) ?: return emptyList()
            val entries = JSONArray(raw)
            return List(entries.length()) { entries.getJSONObject(it) }
        }

        private fun selectedIndex(context: Context, entries: List<JSONObject>): Int {
            val id = preferences(context).getString(COUNTER_ID, null)
            return entries.indexOfFirst { it.optionalString(COUNTER_ID) == id }.coerceAtLeast(0)
        }

        fun update(context: Context, projects: List<*>, selectCounterId: String?) {
            val entries = projects.mapNotNull { project ->
                (project as? Map<*, *>)?.let { JSONObject(it) }
            }
            val prefs = preferences(context)
            val oldId = prefs.getString(COUNTER_ID, null)
            val oldProjectId = prefs.getString(PROJECT_ID, null)
            val chosen = listOfNotNull(selectCounterId, oldId).firstOrNull { id ->
                entries.any { it.optionalString(COUNTER_ID) == id }
            } ?: entries.firstOrNull { oldProjectId != null && it.optionalString(PROJECT_ID) == oldProjectId }
                ?.optionalString(COUNTER_ID)
                ?: entries.firstOrNull()?.optionalString(COUNTER_ID)
            prefs.edit()
                .putString(CATALOG, JSONArray(entries).toString())
                .remove(PROJECT_ID)
                .putString(COUNTER_ID, chosen)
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
