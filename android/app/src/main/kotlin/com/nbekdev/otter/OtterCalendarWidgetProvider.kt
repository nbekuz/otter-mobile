package com.nbekdev.otter

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.graphics.Paint
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class OtterCalendarWidgetProvider : HomeWidgetProvider() {
  override fun onReceive(context: Context, intent: Intent) {
    if (intent.action == OtterWidgetActions.ACTION) {
      val pending = goAsync()
      Thread {
        try {
          OtterWidgetActions.handle(context.applicationContext, intent.data)
        } finally {
          pending.finish()
        }
      }.start()
      return
    }
    super.onReceive(context, intent)
  }

  override fun onUpdate(
    context: Context,
    appWidgetManager: AppWidgetManager,
    appWidgetIds: IntArray,
    widgetData: SharedPreferences,
  ) {
    appWidgetIds.forEach { widgetId ->
      val views = RemoteViews(context.packageName, R.layout.otter_calendar_widget)

      val openApp = HomeWidgetLaunchIntent.getActivity(
        context,
        MainActivity::class.java,
        Uri.parse("otter://widget"),
      )
      views.setOnClickPendingIntent(R.id.otter_widget_root, openApp)

      views.setOnClickPendingIntent(
        R.id.widget_today_btn,
        OtterWidgetActions.pendingIntent(context, "otter://widget?action=today", 11),
      )
      views.setOnClickPendingIntent(
        R.id.widget_prev,
        OtterWidgetActions.pendingIntent(context, "otter://widget?action=prev", 12),
      )
      views.setOnClickPendingIntent(
        R.id.widget_next,
        OtterWidgetActions.pendingIntent(context, "otter://widget?action=next", 13),
      )
      views.setOnClickPendingIntent(
        R.id.widget_add,
        HomeWidgetLaunchIntent.getActivity(
          context,
          MainActivity::class.java,
          Uri.parse("otter://widget?action=add"),
        ),
      )
      views.setOnClickPendingIntent(
        R.id.widget_refresh,
        OtterWidgetActions.pendingIntent(context, "otter://widget?action=refresh", 14),
      )
      views.setOnClickPendingIntent(
        R.id.widget_settings,
        HomeWidgetLaunchIntent.getActivity(
          context,
          MainActivity::class.java,
          Uri.parse("otter://widget?action=settings"),
        ),
      )

      val todayDay = widgetData.getInt("todayDay", 0)
      views.setTextViewText(
        R.id.widget_today_btn,
        if (todayDay > 0) todayDay.toString() else "",
      )
      views.setTextViewText(
        R.id.widget_month,
        widgetData.getString("monthTitle", "…") ?: "…",
      )

      val dayIds = listOf(
        Triple(R.id.day_0, R.id.day_0_label, R.id.day_0_num),
        Triple(R.id.day_1, R.id.day_1_label, R.id.day_1_num),
        Triple(R.id.day_2, R.id.day_2_label, R.id.day_2_num),
        Triple(R.id.day_3, R.id.day_3_label, R.id.day_3_num),
        Triple(R.id.day_4, R.id.day_4_label, R.id.day_4_num),
        Triple(R.id.day_5, R.id.day_5_label, R.id.day_5_num),
        Triple(R.id.day_6, R.id.day_6_label, R.id.day_6_num),
      )
      dayIds.forEachIndexed { i, ids ->
        val key = widgetData.getString("day_${i}_key", "") ?: ""
        val label = widgetData.getString("day_${i}_label", "") ?: ""
        val num = widgetData.getInt("day_${i}_num", 0)
        val selected = widgetData.flag("day_${i}_selected")
        val isToday = widgetData.flag("day_${i}_today")

        views.setTextViewText(ids.second, label)
        views.setTextViewText(ids.third, if (num > 0) num.toString() else "")
        if (selected) {
          views.setInt(ids.third, "setBackgroundResource", R.drawable.otter_widget_day_selected)
          views.setTextColor(ids.third, Color.WHITE)
        } else {
          views.setInt(ids.third, "setBackgroundResource", 0)
          views.setTextColor(
            ids.third,
            if (isToday) Color.parseColor("#007AFF") else Color.parseColor("#F3F4F6"),
          )
        }
        if (key.isNotEmpty()) {
          views.setOnClickPendingIntent(
            ids.first,
            OtterWidgetActions.pendingIntent(
              context,
              "otter://widget?action=day&date=$key",
              20 + i,
            ),
          )
        }
      }

      val loggedIn = if (widgetData.contains("loggedIn")) {
        widgetData.flag("loggedIn")
      } else {
        true
      }
      var visibleCount = 0
      val taskRows = listOf(
        TaskRowIds(R.id.task_0, R.id.task_0_title, R.id.task_0_label, R.id.task_0_repeat, R.id.task_0_check),
        TaskRowIds(R.id.task_1, R.id.task_1_title, R.id.task_1_label, R.id.task_1_repeat, R.id.task_1_check),
        TaskRowIds(R.id.task_2, R.id.task_2_title, R.id.task_2_label, R.id.task_2_repeat, R.id.task_2_check),
        TaskRowIds(R.id.task_3, R.id.task_3_title, R.id.task_3_label, R.id.task_3_repeat, R.id.task_3_check),
        TaskRowIds(R.id.task_4, R.id.task_4_title, R.id.task_4_label, R.id.task_4_repeat, R.id.task_4_check),
        TaskRowIds(R.id.task_5, R.id.task_5_title, R.id.task_5_label, R.id.task_5_repeat, R.id.task_5_check),
        TaskRowIds(R.id.task_6, R.id.task_6_title, R.id.task_6_label, R.id.task_6_repeat, R.id.task_6_check),
        TaskRowIds(R.id.task_7, R.id.task_7_title, R.id.task_7_label, R.id.task_7_repeat, R.id.task_7_check),
      )

      taskRows.forEachIndexed { i, row ->
        val visible = loggedIn && widgetData.flag("task_${i}_visible")
        if (!visible) {
          views.setViewVisibility(row.row, View.GONE)
          return@forEachIndexed
        }
        visibleCount += 1
        views.setViewVisibility(row.row, View.VISIBLE)
        val id = widgetData.getString("task_${i}_id", "") ?: ""
        val title = widgetData.getString("task_${i}_title", "") ?: ""
        val label = widgetData.getString("task_${i}_label", "") ?: ""
        val priority = widgetData.getString("task_${i}_priority", "none") ?: "none"
        val completed = widgetData.flag("task_${i}_completed")
        val repeat = widgetData.flag("task_${i}_repeat")

        views.setTextViewText(row.title, title)
        views.setTextViewText(row.label, label)
        views.setViewVisibility(row.repeat, if (repeat) View.VISIBLE else View.GONE)
        views.setTextColor(
          row.title,
          if (completed) Color.parseColor("#9AA3AF") else Color.parseColor("#F3F4F6"),
        )
        views.setInt(
          row.title,
          "setPaintFlags",
          if (completed) {
            Paint.STRIKE_THRU_TEXT_FLAG or Paint.ANTI_ALIAS_FLAG
          } else {
            Paint.ANTI_ALIAS_FLAG
          },
        )
        views.setImageViewResource(
          row.check,
          if (completed) R.drawable.otter_widget_check_done else priorityCheckDrawable(priority),
        )

        if (id.isNotEmpty()) {
          views.setOnClickPendingIntent(
            row.row,
            HomeWidgetLaunchIntent.getActivity(
              context,
              MainActivity::class.java,
              Uri.parse("otter://widget?action=open&id=$id"),
            ),
          )
          views.setOnClickPendingIntent(
            row.check,
            OtterWidgetActions.pendingIntent(
              context,
              "otter://widget?action=toggle&id=$id",
              40 + i,
            ),
          )
        }
      }

      views.setTextViewText(
        R.id.widget_empty,
        if (loggedIn) {
          context.getString(R.string.otter_widget_no_tasks)
        } else {
          context.getString(R.string.otter_widget_logged_out)
        },
      )
      views.setViewVisibility(
        R.id.widget_empty,
        if (visibleCount == 0) View.VISIBLE else View.GONE,
      )

      appWidgetManager.updateAppWidget(widgetId, views)
    }
  }

  private fun SharedPreferences.flag(key: String): Boolean {
    return when (val value = all[key]) {
      is Boolean -> value
      is String -> value.equals("true", ignoreCase = true) || value == "1"
      is Int -> value != 0
      else -> false
    }
  }

  private fun priorityCheckDrawable(priority: String): Int = when (priority) {
    "high" -> R.drawable.otter_widget_check_high
    "medium" -> R.drawable.otter_widget_check_medium
    "low" -> R.drawable.otter_widget_check_low
    else -> R.drawable.otter_widget_check_none
  }

  private data class TaskRowIds(
    val row: Int,
    val title: Int,
    val label: Int,
    val repeat: Int,
    val check: Int,
  )
}
