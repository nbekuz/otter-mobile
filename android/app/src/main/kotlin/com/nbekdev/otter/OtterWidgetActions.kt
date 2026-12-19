package com.nbekdev.otter

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

object OtterWidgetActions {
  const val ACTION = "com.nbekdev.otter.WIDGET_ACTION"
  private const val PREFS = "HomeWidgetPreferences"
  private const val API = "https://admin.ottertime.ru/api/v1"

  fun pendingIntent(context: Context, uri: String, requestCode: Int): PendingIntent {
    val intent = Intent(context, OtterCalendarWidgetProvider::class.java).apply {
      action = ACTION
      data = Uri.parse(uri)
    }
    var flags = PendingIntent.FLAG_UPDATE_CURRENT
    if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
    return PendingIntent.getBroadcast(context, requestCode, intent, flags)
  }

  fun handle(context: Context, uri: Uri?) {
    if (uri == null) return
    val token = sessionToken(context)
    if (token.isNullOrEmpty()) {
      clearLoggedOut(context)
      redraw(context)
      return
    }
    when (uri.getQueryParameter("action").orEmpty()) {
      "today" -> {
        saveSelected(context, todayKey())
        renderSelected(context)
      }
      "prev" -> {
        saveSelected(context, shiftDays(selectedDate(context), -7))
        renderSelected(context)
      }
      "next" -> {
        saveSelected(context, shiftDays(selectedDate(context), 7))
        renderSelected(context)
      }
      "day" -> {
        val date = uri.getQueryParameter("date").orEmpty()
        if (date.isNotEmpty()) saveSelected(context, date)
        renderSelected(context)
      }
      "refresh" -> {
        refreshFromNetwork(context, token)
        renderSelected(context)
      }
      "toggle" -> {
        val id = uri.getQueryParameter("id").orEmpty()
        if (id.isNotEmpty()) toggleTask(context, token, id)
      }
    }
  }

  private fun toggleTask(context: Context, token: String, id: String) {
    val tasks = readTasks(context)
    val index = (0 until tasks.length()).firstOrNull {
      tasks.getJSONObject(it).optString("id") == id
    } ?: run {
      Log.w("OtterWidget", "toggle missed id=$id tasks=${tasks.length()}")
      return
    }
    val task = tasks.getJSONObject(index)
    val wasCompleted = task.optBoolean("completed")
    val title = task.optString("title")
    task.put("completed", !wasCompleted)
    writeTasks(context, tasks)
    renderSelected(context)
    if (!wasCompleted) cancelTaskReminder(context, id, title)
    val endpoint = if (wasCompleted) "uncomplete" else "complete"
    val ok = request(context, token, "POST", "$API/tasks/$id/$endpoint/")
    if (!ok) {
      task.put("completed", wasCompleted)
      writeTasks(context, tasks)
      renderSelected(context)
    }
  }

  private fun cancelTaskReminder(context: Context, taskId: String, title: String) {
    val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    taskId.toIntOrNull()?.let { manager.cancel(it) }
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
    for (posted in manager.activeNotifications) {
      val notification = posted.notification
      val channel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        notification.channelId
      } else {
        null
      }
      if (channel != null && channel != "task_reminders") continue
      val extras = notification.extras
      val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString().orEmpty()
      val big = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString().orEmpty()
      val matchesTitle = title.isNotEmpty() && (text == title || big == title)
      val matchesId = posted.id.toString() == taskId
      if (matchesTitle || matchesId) {
        manager.cancel(posted.tag, posted.id)
      }
    }
  }

  private fun refreshFromNetwork(context: Context, token: String) {
    val body = requestBody(context, token, "GET", "$API/tasks/grouped/?_=${System.currentTimeMillis()}")
      ?: return
    val groups = JSONArray(body)
    val tasks = JSONArray()
    for (i in 0 until groups.length()) {
      val group = groups.optJSONObject(i) ?: continue
      val items = group.optJSONArray("tasks") ?: continue
      for (j in 0 until items.length()) {
        val raw = items.optJSONObject(j) ?: continue
        tasks.put(taskFromApi(raw))
      }
    }
    writeTasks(context, tasks)
  }

  private fun taskFromApi(raw: JSONObject): JSONObject {
    val dueAt = raw.optString("due_at")
    val dueDate = if (dueAt.length >= 10) dueAt.substring(0, 10) else ""
    val dueTime = if (dueAt.length >= 16) dueAt.substring(11, 16) else ""
    val repeat = raw.optString("repeat_unit").let { it.isNotEmpty() && it != "none" && it != "null" }
    return JSONObject()
      .put("id", raw.opt("id")?.toString() ?: "")
      .put("title", raw.optString("title"))
      .put("dueDate", dueDate)
      .put("dueTime", dueTime)
      .put("completed", raw.optBoolean("is_completed"))
      .put("priority", priorityName(raw.optString("priority")))
      .put("repeat", repeat)
  }

  private fun priorityName(raw: String): String = when (raw) {
    "high", "1" -> "high"
    "medium", "2" -> "medium"
    "low", "3" -> "low"
    else -> "none"
  }

  private fun renderSelected(context: Context) {
    val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    val selected = selectedDate(context)
    val today = todayKey()
    val tasks = readTasks(context)
    val dayTasks = mutableListOf<JSONObject>()
    for (i in 0 until tasks.length()) {
      val task = tasks.optJSONObject(i) ?: continue
      if (task.optString("dueDate") == selected) dayTasks.add(task)
    }
    dayTasks.sortWith(
      compareBy<JSONObject> { it.optString("dueTime").ifEmpty { "99:99" } }
        .thenBy { it.optString("title") },
    )
    val edit = prefs.edit()
    edit.putBoolean("loggedIn", true)
    edit.putString("selectedDate", selected)
    edit.putString("monthTitle", monthTitle(selected))
    edit.putInt("todayDay", today.substring(8, 10).toInt())
    val monday = mondayOf(selected)
    val labels = listOf("пн", "вт", "ср", "чт", "пт", "сб", "вс")
    for (i in 0 until 7) {
      val key = shiftDays(monday, i)
      edit.putString("day_${i}_key", key)
      edit.putString("day_${i}_label", labels[i])
      edit.putInt("day_${i}_num", key.substring(8, 10).toInt())
      edit.putBoolean("day_${i}_selected", key == selected)
      edit.putBoolean("day_${i}_today", key == today)
    }
    for (i in 0 until 8) {
      val task = dayTasks.getOrNull(i)
      edit.putBoolean("task_${i}_visible", task != null)
      edit.putString("task_${i}_id", task?.optString("id") ?: "")
      edit.putString("task_${i}_title", task?.optString("title") ?: "")
      val dueTime = task?.optString("dueTime").orEmpty()
      val label = when {
        task == null -> ""
        dueTime.isNotEmpty() -> dueTime
        selected == today -> "Сегодня"
        else -> task.optString("dueDate")
      }
      edit.putString("task_${i}_label", label)
      edit.putString("task_${i}_priority", task?.optString("priority") ?: "")
      edit.putBoolean("task_${i}_completed", task?.optBoolean("completed") ?: false)
      edit.putBoolean("task_${i}_repeat", task?.optBoolean("repeat") ?: false)
    }
    edit.commit()
    redraw(context)
  }

  private fun clearLoggedOut(context: Context) {
    val edit = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
    edit.putBoolean("loggedIn", false)
    edit.putString("allTasksJson", "[]")
    for (i in 0 until 8) {
      edit.putBoolean("task_${i}_visible", false)
      edit.putString("task_${i}_id", "")
      edit.putString("task_${i}_title", "")
    }
    edit.commit()
  }

  private fun redraw(context: Context) {
    val manager = AppWidgetManager.getInstance(context)
    val ids = manager.getAppWidgetIds(ComponentName(context, OtterCalendarWidgetProvider::class.java))
    val intent = Intent(context, OtterCalendarWidgetProvider::class.java).apply {
      action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
      putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
    }
    context.sendBroadcast(intent)
  }

  private fun readTasks(context: Context): JSONArray {
    val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
      .getString("allTasksJson", "[]") ?: "[]"
    return try {
      JSONArray(raw)
    } catch (_: Exception) {
      JSONArray()
    }
  }

  private fun writeTasks(context: Context, tasks: JSONArray) {
    context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
      .edit()
      .putString("allTasksJson", tasks.toString())
      .commit()
  }

  private fun selectedDate(context: Context): String {
    val saved = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
      .getString("selectedDate", null)
    return if (saved.isNullOrEmpty()) todayKey() else saved
  }

  private fun saveSelected(context: Context, key: String) {
    context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
      .edit()
      .putString("selectedDate", key)
      .commit()
  }

  private fun sessionToken(context: Context): String? {
    return context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
      .getString("flutter.otter.access", null)
  }

  private fun todayKey(): String =
    SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Calendar.getInstance().time)

  private fun shiftDays(key: String, days: Int): String {
    val cal = parse(key)
    cal.add(Calendar.DAY_OF_MONTH, days)
    return SimpleDateFormat("yyyy-MM-dd", Locale.US).format(cal.time)
  }

  private fun mondayOf(key: String): String {
    val cal = parse(key)
    val day = cal.get(Calendar.DAY_OF_WEEK)
    val delta = if (day == Calendar.SUNDAY) -6 else Calendar.MONDAY - day
    cal.add(Calendar.DAY_OF_MONTH, delta)
    return SimpleDateFormat("yyyy-MM-dd", Locale.US).format(cal.time)
  }

  private fun monthTitle(key: String): String {
    val format = SimpleDateFormat("LLLL", Locale("ru"))
    return format.format(parse(key).time)
  }

  private fun parse(key: String): Calendar {
    val cal = Calendar.getInstance()
    val parts = key.split("-")
    if (parts.size == 3) {
      cal.set(parts[0].toInt(), parts[1].toInt() - 1, parts[2].toInt(), 0, 0, 0)
    }
    return cal
  }

  private fun request(context: Context, token: String, method: String, url: String): Boolean {
    return requestBody(context, token, method, url) != null
  }

  private fun requestBody(context: Context, token: String, method: String, url: String): String? {
    var connection: HttpURLConnection? = null
    return try {
      connection = (URL(url).openConnection() as HttpURLConnection).apply {
        requestMethod = method
        connectTimeout = 15000
        readTimeout = 15000
        setRequestProperty("Authorization", "Bearer $token")
        setRequestProperty("Content-Type", "application/json")
        setRequestProperty("Cache-Control", "no-cache")
        if (method == "POST") doOutput = true
      }
      if (method == "POST") connection.outputStream.use { it.write(ByteArray(0)) }
      val code = connection.responseCode
      if (code !in 200..299) return null
      connection.inputStream.bufferedReader().use { it.readText() }
    } catch (_: Exception) {
      null
    } finally {
      connection?.disconnect()
    }
  }
}
