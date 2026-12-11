package com.clara.miaucroche

import android.app.Activity
import android.app.AlertDialog
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Bundle

internal enum class ProjectWidgetTheme(
    val label: Int,
    val background: Int,
    val icon: Int,
    val button: Int,
) {
    YARN(R.string.project_widget_yarn, R.drawable.project_widget_background,
        R.drawable.project_widget_yarn, R.drawable.project_widget_button),
    LABEL(R.string.project_widget_tag, R.drawable.project_widget_tag_background,
        R.drawable.project_widget_tag, R.drawable.project_widget_filled_button),
    PAWS(R.string.project_widget_paws, R.drawable.project_widget_paws_background,
        R.drawable.project_widget_paw, R.drawable.project_widget_filled_button);

    companion object {
        fun load(preferences: SharedPreferences, key: String): ProjectWidgetTheme =
            entries.firstOrNull { it.name == preferences.getString(key, null) } ?: YARN
    }
}

class ProjectWidgetThemeActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)
        val requestedId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        val ids = widgetIds(this)
        when {
            requestedId in ids -> showThemes(requestedId)
            requestedId != AppWidgetManager.INVALID_APPWIDGET_ID || ids.isEmpty() -> finish()
            ids.size == 1 -> showThemes(ids[0])
            else -> chooseWidget(ids)
        }
    }

    private fun chooseWidget(ids: IntArray) {
        val labels = ids.mapIndexed { index, id ->
            val theme = ProjectWidgetProvider.theme(this, id)
            getString(R.string.project_widget_number_and_theme, index + 1, getString(theme.label))
        }.toTypedArray()
        AlertDialog.Builder(this)
            .setTitle(R.string.project_widget_select_instance)
            .setItems(labels) { _, index -> showThemes(ids[index]) }
            .setNegativeButton(android.R.string.cancel) { _, _ -> finish() }
            .setOnCancelListener { finish() }
            .show()
    }

    private fun showThemes(id: Int) {
        val themes = ProjectWidgetTheme.entries
        var selected = ProjectWidgetProvider.theme(this, id).ordinal
        AlertDialog.Builder(this)
            .setTitle(R.string.project_widget_theme)
            .setSingleChoiceItems(themes.map { getString(it.label) }.toTypedArray(), selected) { _, index ->
                selected = index
            }
            .setPositiveButton(android.R.string.ok) { _, _ ->
                ProjectWidgetProvider.setTheme(this, id, themes[selected])
                setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
            }
            .setNegativeButton(android.R.string.cancel, null)
            .setOnDismissListener { finish() }
            .show()
    }

    companion object {
        internal fun widgetIds(context: Context): IntArray =
            AppWidgetManager.getInstance(context)
                .getAppWidgetIds(ComponentName(context, ProjectWidgetProvider::class.java))
                .sortedArray()
    }
}
