package com.nbekdev.otter

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Paint
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

class OtterWidgetTaskService : RemoteViewsService() {
  override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
    return OtterWidgetTaskFactory(applicationContext)
  }
}

private class OtterWidgetTaskFactory(
  private val context: Context,
) : RemoteViewsService.RemoteViewsFactory {
  private var tasks: List<JSONObject> = emptyList()
  private var selectedDate: String = ""
  private var today: String = ""
  private var showCompleted: Boolean = true
  private var lightTheme: Boolean = false
  private var titleSizeSp: Float = 13f
  private var labelSizeSp: Float = 12f

  override fun onCreate() = Unit

  override fun onDataSetChanged() {
    val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
    val loggedIn = if (prefs.contains("loggedIn")) flag(prefs.all["loggedIn"]) else true
    today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Calendar.getInstance().time)
    selectedDate = prefs.getString("selectedDate", null).orEmpty().ifEmpty { today }
    showCompleted = if (prefs.contains("widgetShowCompleted")) {
      flag(prefs.all["widgetShowCompleted"])
    } else {
      true
    }
    lightTheme = prefs.getString("widgetTheme", "dark") == "light"
    when (prefs.getString("widgetFontSize", "medium")) {
      "small" -> {
        titleSizeSp = 11f
        labelSizeSp = 10f
      }
      "large" -> {
        titleSizeSp = 16f
        labelSizeSp = 14f
      }
      else -> {
        titleSizeSp = 13f
        labelSizeSp = 12f
      }
    }
    tasks = if (loggedIn) loadDayTasks(prefs.getString("allTasksJson", "[]") ?: "[]") else emptyList()
    if (loggedIn && tasks.isEmpty()) {
      tasks = loadLegacyRows(prefs)
    }
  }

  override fun onDestroy() {
    tasks = emptyList()
  }

  override fun getCount(): Int = tasks.size

  override fun getViewAt(position: Int): RemoteViews {
    val views = RemoteViews(context.packageName, R.layout.otter_widget_task_row)
    val task = tasks.getOrNull(position) ?: return views
    val id = jsonText(task, "id")
    val title = jsonText(task, "title")
    val dueTime = jsonText(task, "dueTime").let { if (it == "00:00") "" else it }
    val completed = task.optBoolean("completed")
    val repeat = task.optBoolean("repeat")
    val priority = jsonText(task, "priority").ifEmpty { "none" }
    val label = when {
      dueTime.isNotEmpty() -> dueTime
      selectedDate == today -> "Сегодня"
      else -> jsonText(task, "dueDate")
    }

    views.setTextViewText(R.id.task_title, title)
    views.setTextViewText(R.id.task_label, label)
    views.setTextViewTextSize(R.id.task_title, android.util.TypedValue.COMPLEX_UNIT_SP, titleSizeSp)
    views.setTextViewTextSize(R.id.task_label, android.util.TypedValue.COMPLEX_UNIT_SP, labelSizeSp)
    views.setTextViewTextSize(R.id.task_repeat, android.util.TypedValue.COMPLEX_UNIT_SP, labelSizeSp)
    views.setViewVisibility(R.id.task_repeat, if (repeat) View.VISIBLE else View.GONE)
    val titleColor = when {
      completed && lightTheme -> "#8E8E93"
      completed -> "#9AA3AF"
      lightTheme -> "#1A1A1A"
      else -> "#F3F4F6"
    }
    val mutedColor = if (lightTheme) "#8E8E93" else "#9AA3AF"
    views.setTextColor(R.id.task_title, Color.parseColor(titleColor))
    views.setTextColor(R.id.task_label, Color.parseColor(mutedColor))
    views.setTextColor(R.id.task_repeat, Color.parseColor(mutedColor))
    views.setInt(
      R.id.task_title,
      "setPaintFlags",
      if (completed) {
        Paint.STRIKE_THRU_TEXT_FLAG or Paint.ANTI_ALIAS_FLAG
      } else {
        Paint.ANTI_ALIAS_FLAG
      },
    )
    views.setImageViewResource(
      R.id.task_check,
      if (completed) R.drawable.otter_widget_check_done else priorityDrawable(priority),
    )

    if (id.isNotEmpty()) {
      val open = Intent().setData(Uri.parse("otter://widget?action=open&id=$id"))
      val toggle = Intent().setData(Uri.parse("otter://widget?action=toggle&id=$id"))
      views.setOnClickFillInIntent(R.id.task_row, open)
      views.setOnClickFillInIntent(R.id.task_title, open)
      views.setOnClickFillInIntent(R.id.task_label, open)
      views.setOnClickFillInIntent(R.id.task_check, toggle)
    }
    return views
  }

  override fun getLoadingView(): RemoteViews? = null

  override fun getViewTypeCount(): Int = 1

  override fun getItemId(position: Int): Long {
    return tasks.getOrNull(position)?.optString("id")?.hashCode()?.toLong() ?: position.toLong()
  }

  override fun hasStableIds(): Boolean = true

  private fun loadDayTasks(raw: String): List<JSONObject> {
    val array = try {
      JSONArray(raw)
    } catch (_: Exception) {
      JSONArray()
    }
    val dayTasks = mutableListOf<JSONObject>()
    for (i in 0 until array.length()) {
      val task = array.optJSONObject(i) ?: continue
      if (jsonText(task, "dueDate") != selectedDate) continue
      if (!showCompleted && task.optBoolean("completed")) continue
      dayTasks.add(task)
    }
    dayTasks.sortWith(
      compareBy<JSONObject> { jsonText(it, "dueTime").ifEmpty { "99:99" } }
        .thenBy { jsonText(it, "title") },
    )
    return dayTasks
  }

  private fun loadLegacyRows(prefs: android.content.SharedPreferences): List<JSONObject> {
    val rows = mutableListOf<JSONObject>()
    for (i in 0 until 8) {
      if (!flag(prefs.all["task_${i}_visible"])) continue
      if (!showCompleted && flag(prefs.all["task_${i}_completed"])) continue
      val id = prefs.getString("task_${i}_id", "") ?: ""
      if (id.isEmpty()) continue
      rows.add(
        JSONObject()
          .put("id", id)
          .put("title", prefs.getString("task_${i}_title", "") ?: "")
          .put("dueDate", selectedDate)
          .put("dueTime", prefs.getString("task_${i}_label", "") ?: "")
          .put("completed", flag(prefs.all["task_${i}_completed"]))
          .put("priority", prefs.getString("task_${i}_priority", "none") ?: "none")
          .put("repeat", flag(prefs.all["task_${i}_repeat"])),
      )
    }
    return rows
  }

  private fun jsonText(task: JSONObject, key: String): String {
    if (!task.has(key) || task.isNull(key)) return ""
    val value = task.optString(key).trim()
    return if (value.isEmpty() || value.equals("null", ignoreCase = true)) "" else value
  }

  private fun flag(value: Any?): Boolean = when (value) {
    is Boolean -> value
    is String -> value.equals("true", ignoreCase = true) || value == "1"
    is Int -> value != 0
    else -> false
  }

  private fun priorityDrawable(priority: String): Int = when (priority) {
    "high" -> R.drawable.otter_widget_check_high
    "medium" -> R.drawable.otter_widget_check_medium
    "low" -> R.drawable.otter_widget_check_low
    else -> R.drawable.otter_widget_check_none
  }
}
