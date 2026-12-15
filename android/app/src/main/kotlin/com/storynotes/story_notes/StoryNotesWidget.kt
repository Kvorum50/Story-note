package com.storynotes.story_notes

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale

/**
 * Домашний виджет: сегодняшний прогресс, цель, серия и последняя заметка.
 * Данные присылает Flutter через MethodChannel в SharedPreferences.
 */
class StoryNotesWidget : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { update(context, appWidgetManager, it) }
    }

    companion object {
        private const val ACCENT = "#B9A7FF"
        private const val DONE = "#7BD88F"

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, StoryNotesWidget::class.java),
            )
            ids.forEach { update(context, manager, it) }
        }

        fun update(context: Context, manager: AppWidgetManager, id: Int) {
            val prefs = context.getSharedPreferences(
                "FlutterSharedPreferences",
                Context.MODE_PRIVATE,
            )
            var today = 0
            var goal = 0
            var streak = 0
            var total = 0
            var unit = "слов"
            var note = ""
            try {
                val json = JSONObject(prefs.getString("flutter.widget_data", "{}") ?: "{}")
                today = json.optInt("today", 0)
                goal = json.optInt("goal", 0)
                streak = json.optInt("streak", 0)
                total = json.optInt("total", 0)
                unit = json.optString("unitLabel").ifEmpty {
                    if (json.optString("unit") == "chars") "символов" else "слов"
                }
                note = json.optString("note", "")
                val day = json.optString("day", "")
                // Виджет мог не обновляться с прошлого дня: сегодняшний прогресс
                // начинается с нуля, даже если приложение не открывали.
                if (day.isNotEmpty() && day != todayKey()) today = 0
            } catch (_: Exception) {
            }

            val views = RemoteViews(context.packageName, R.layout.storynotes_widget)
            val percent = if (goal > 0) (today * 100 / goal).coerceIn(0, 100) else 0
            val reached = goal > 0 && today >= goal
            val accent = Color.parseColor(if (reached) DONE else ACCENT)

            views.setTextViewText(R.id.widget_value, format(today))
            views.setTextViewText(
                R.id.widget_goal,
                when {
                    goal <= 0 -> "цель не задана · $unit"
                    reached -> "цель выполнена · $unit"
                    else -> "из ${format(goal)} $unit"
                },
            )
            views.setTextViewText(
                R.id.widget_percent,
                if (goal > 0) "$percent%" else "—",
            )
            views.setTextColor(R.id.widget_percent, accent)

            views.setProgressBar(R.id.widget_progress, 100, percent, false)
            views.setProgressBar(R.id.widget_progress_done, 100, percent, false)
            views.setViewVisibility(
                R.id.widget_progress,
                if (reached) View.GONE else View.VISIBLE,
            )
            views.setViewVisibility(
                R.id.widget_progress_done,
                if (reached) View.VISIBLE else View.GONE,
            )

            views.setTextViewText(
                R.id.widget_sub,
                "Серия: $streak дн. · Всего: ${format(total)} $unit",
            )

            // Строка «Продолжить» появляется, только если виджет достаточно
            // высокий: в компактном варианте ей не хватит места.
            val minHeight = manager.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
            val showContinue = note.isNotBlank() && minHeight >= 150
            views.setViewVisibility(
                R.id.widget_continue,
                if (showContinue) View.VISIBLE else View.GONE,
            )
            if (showContinue) {
                views.setTextViewText(R.id.widget_continue, "Продолжить: «$note»")
            }

            val intent = Intent(context, MainActivity::class.java)
            val pending = PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            views.setContentDescription(
                R.id.widget_root,
                "$today ${unit} за сегодня, цель ${if (goal > 0) format(goal) else "не задана"}," +
                    " серия $streak дней",
            )
            manager.updateAppWidget(id, views)
        }

        /// 1234567 → «1 234 567».
        fun format(value: Int): String {
            val text = value.toString()
            val out = StringBuilder()
            for ((i, c) in text.withIndex()) {
                if (i > 0 && (text.length - i) % 3 == 0) out.append(' ')
                out.append(c)
            }
            return out.toString()
        }

        /// Ключ дня в том же формате, что и на стороне Flutter: yyyy-MM-dd.
        private fun todayKey(): String {
            val c = Calendar.getInstance()
            return String.format(
                Locale.US,
                "%04d-%02d-%02d",
                c.get(Calendar.YEAR),
                c.get(Calendar.MONTH) + 1,
                c.get(Calendar.DAY_OF_MONTH),
            )
        }
    }
}
