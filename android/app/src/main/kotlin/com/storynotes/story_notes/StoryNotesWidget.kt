package com.storynotes.story_notes

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONObject

/// Домашний виджет: сегодняшний прогресс, цель, серия и всего.
/// Данные присылает Flutter через MethodChannel в SharedPreferences.
class StoryNotesWidget : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { update(context, appWidgetManager, it) }
    }

    companion object {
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
            try {
                val json = JSONObject(prefs.getString("flutter.widget_data", "{}") ?: "{}")
                today = json.optInt("today", 0)
                goal = json.optInt("goal", 0)
                streak = json.optInt("streak", 0)
                total = json.optInt("total", 0)
                unit = if (json.optString("unit") == "chars") "символов" else "слов"
            } catch (_: Exception) {
            }

            val views = RemoteViews(context.packageName, R.layout.storynotes_widget)
            views.setTextViewText(R.id.widget_value, format(today))
            views.setTextViewText(
                R.id.widget_goal,
                if (goal > 0) "из ${format(goal)} $unit" else "цель не задана · $unit",
            )
            val progress = if (goal > 0) (today * 100 / goal).coerceIn(0, 100) else 0
            views.setProgressBar(R.id.widget_progress, 100, progress, false)
            views.setTextViewText(
                R.id.widget_sub,
                "Серия: $streak дн. · Всего: ${format(total)} $unit",
            )

            val intent = Intent(context, MainActivity::class.java)
            val pending = PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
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
    }
}
