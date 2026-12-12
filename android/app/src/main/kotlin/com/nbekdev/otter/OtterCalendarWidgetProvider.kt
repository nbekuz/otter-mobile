package com.nbekdev.otter

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class OtterCalendarWidgetProvider : HomeWidgetProvider() {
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
        HomeWidgetLaunchIntent.getActivity(
          context,
          MainActivity::class.java,
          Uri.parse("otter://widget?action=today"),
        ),
      )
      views.setOnClickPendingIntent(
        R.id.widget_prev,
        HomeWidgetLaunchIntent.getActivity(
          context,
          MainActivity::class.java,
          Uri.parse("otter://widget?action=prev"),
        ),
      )
      views.setOnClickPendingIntent(
        R.id.widget_next,
        HomeWidgetLaunchIntent.getActivity(
          context,
          MainActivity::class.java,
          Uri.parse("otter://widget?action=next"),
        ),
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
        HomeWidgetLaunchIntent.getActivity(
          context,
          MainActivity::class.java,
          Uri.parse("otter://widget?action=refresh"),
        ),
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
        val selected = widgetData.getBoolean("day_${i}_selected", false)
        val isToday = widgetData.getBoolean("day_${i}_today", false)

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
            HomeWidgetLaunchIntent.getActivity(
              context,
              MainActivity::class.java,
              Uri.parse("otter://widget?action=day&date=$key"),
            ),
          )
        }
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
        val visible = widgetData.getBoolean("task_${i}_visible", false)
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
        val completed = widgetData.getBoolean("task_${i}_completed", false)
        val repeat = widgetData.getBoolean("task_${i}_repeat", false)

        views.setTextViewText(row.title, title)
        views.setTextViewText(row.label, label)
        views.setViewVisibility(row.repeat, if (repeat) View.VISIBLE else View.GONE)
        views.setTextColor(
          row.title,
          if (completed) Color.parseColor("#9AA3AF") else Color.parseColor("#F3F4F6"),
        )
        views.setImageViewResource(row.check, priorityCheckDrawable(priority))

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
            HomeWidgetLaunchIntent.getActivity(
              context,
              MainActivity::class.java,
              Uri.parse("otter://widget?action=toggle&id=$id"),
            ),
          )
        }
      }

      views.setViewVisibility(
        R.id.widget_empty,
        if (visibleCount == 0) View.VISIBLE else View.GONE,
      )

      appWidgetManager.updateAppWidget(widgetId, views)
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
