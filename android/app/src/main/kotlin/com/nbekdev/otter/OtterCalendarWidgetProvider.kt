package com.nbekdev.otter

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.widget.RemoteViews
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
      val selectedDate = widgetData.getString("selectedDate", "") ?: ""
      val addUri = if (selectedDate.length == 10) {
        "otter://widget?action=add&date=$selectedDate"
      } else {
        "otter://widget?action=add"
      }
      views.setOnClickPendingIntent(
        R.id.widget_add,
        OtterWidgetActions.launchIntent(context, addUri, 15),
      )
      views.setOnClickPendingIntent(
        R.id.widget_refresh,
        OtterWidgetActions.pendingIntent(context, "otter://widget?action=refresh", 14),
      )
      views.setOnClickPendingIntent(
        R.id.widget_settings,
        OtterWidgetActions.launchIntent(context, "otter://widget?action=settings", 16),
      )

      applyAppearance(views, widgetData)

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
        val light = (widgetData.getString("widgetTheme", "dark") ?: "dark") == "light"
        if (selected) {
          views.setInt(ids.third, "setBackgroundResource", R.drawable.otter_widget_day_selected)
          views.setTextColor(ids.third, Color.WHITE)
        } else {
          views.setInt(ids.third, "setBackgroundResource", 0)
          views.setTextColor(
            ids.third,
            when {
              isToday -> Color.parseColor("#007AFF")
              light -> Color.parseColor("#1A1A1A")
              else -> Color.parseColor("#F3F4F6")
            },
          )
        }
        views.setTextColor(
          ids.second,
          if (light) Color.parseColor("#8E8E93") else Color.parseColor("#9AA3AF"),
        )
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
      val serviceIntent = Intent(context, OtterWidgetTaskService::class.java).apply {
        putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
        data = Uri.parse("otter://widget/list/$widgetId")
      }
      views.setRemoteAdapter(R.id.widget_task_list, serviceIntent)
      views.setEmptyView(R.id.widget_task_list, R.id.widget_empty)
      views.setPendingIntentTemplate(
        R.id.widget_task_list,
        OtterWidgetActions.listClickTemplate(context, widgetId),
      )

      views.setTextViewText(
        R.id.widget_empty,
        if (loggedIn) {
          context.getString(R.string.otter_widget_no_tasks)
        } else {
          context.getString(R.string.otter_widget_logged_out)
        },
      )

      appWidgetManager.updateAppWidget(widgetId, views)
    }
    appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetIds, R.id.widget_task_list)
  }

  private fun applyAppearance(views: RemoteViews, widgetData: SharedPreferences) {
    val light = (widgetData.getString("widgetTheme", "dark") ?: "dark") == "light"
    val font = widgetData.getString("widgetFontSize", "medium") ?: "medium"
    val opacity = readOpacity(widgetData).coerceIn(30, 100)
    val text = if (light) Color.parseColor("#1A1A1A") else Color.parseColor("#F3F4F6")
    val muted = if (light) Color.parseColor("#8E8E93") else Color.parseColor("#9AA3AF")
    val monthSp = when (font) {
      "small" -> 13f
      "large" -> 17f
      else -> 15f
    }
    val daySp = when (font) {
      "small" -> 11f
      "large" -> 15f
      else -> 13f
    }
    val labelSp = when (font) {
      "small" -> 9f
      "large" -> 11f
      else -> 10f
    }

    views.setImageViewResource(
      R.id.widget_bg,
      if (light) R.drawable.otter_widget_background_light else R.drawable.otter_widget_background,
    )
    views.setInt(R.id.widget_bg, "setImageAlpha", (opacity * 255) / 100)
    views.setInt(
      R.id.widget_today_btn,
      "setBackgroundResource",
      if (light) R.drawable.otter_widget_today_badge_light else R.drawable.otter_widget_today_badge,
    )
    views.setTextColor(R.id.widget_today_btn, text)
    views.setTextColor(R.id.widget_month, text)
    views.setTextColor(R.id.widget_prev, muted)
    views.setTextColor(R.id.widget_next, muted)
    views.setTextColor(R.id.widget_add, muted)
    views.setTextColor(R.id.widget_refresh, muted)
    views.setTextColor(R.id.widget_settings, muted)
    views.setTextColor(R.id.widget_empty, muted)
    views.setTextViewTextSize(R.id.widget_month, android.util.TypedValue.COMPLEX_UNIT_SP, monthSp)
    views.setTextViewTextSize(R.id.widget_today_btn, android.util.TypedValue.COMPLEX_UNIT_SP, if (font == "large") 13f else 12f)
    val dayNums = listOf(
      R.id.day_0_num, R.id.day_1_num, R.id.day_2_num, R.id.day_3_num,
      R.id.day_4_num, R.id.day_5_num, R.id.day_6_num,
    )
    val dayLabels = listOf(
      R.id.day_0_label, R.id.day_1_label, R.id.day_2_label, R.id.day_3_label,
      R.id.day_4_label, R.id.day_5_label, R.id.day_6_label,
    )
    dayNums.forEach { views.setTextViewTextSize(it, android.util.TypedValue.COMPLEX_UNIT_SP, daySp) }
    dayLabels.forEach { views.setTextViewTextSize(it, android.util.TypedValue.COMPLEX_UNIT_SP, labelSp) }
  }

  private fun readOpacity(widgetData: SharedPreferences): Int {
    return when (val value = widgetData.all["widgetOpacity"]) {
      is Int -> value
      is Long -> value.toInt()
      is String -> value.toIntOrNull() ?: 90
      else -> 90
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
}
