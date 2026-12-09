package com.clara.miaucroche

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.text.NumberFormat

class ProjectWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        if (appWidgetIds.isEmpty()) return
        val preferences = preferences(context)
        val projectId = preferences.getString(PROJECT_ID, null)
        val name = preferences.getString(PROJECT_NAME, null)
        val stitches = preferences.getInt(STITCHES, 0)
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
                .apply()
            val manager = AppWidgetManager.getInstance(context)
            val provider = ComponentName(context, ProjectWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(provider)
            ProjectWidgetProvider().onUpdate(context, manager, ids)
        }
    }
}
