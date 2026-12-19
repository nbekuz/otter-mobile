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

  fun launchIntent(context: Context, uri: String, requestCode: Int): PendingIntent {
    val intent = Intent(context, MainActivity::class.java).apply {
      action = "es.antonborri.home_widget.action.LAUNCH"
      data = Uri.parse(uri)
      addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
    }
    var flags = PendingIntent.FLAG_UPDATE_CURRENT
    if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
    return PendingIntent.getActivity(context, requestCode, intent, flags)
  }

  fun listClickTemplate(context: Context, widgetId: Int): PendingIntent {
    val intent = Intent(context, OtterCalendarWidgetProvider::class.java).apply {
      action = ACTION
    }
    var flags = PendingIntent.FLAG_UPDATE_CURRENT
    if (Build.VERSION.SDK_INT >= 31) {
      flags = flags or PendingIntent.FLAG_MUTABLE
    }
    return PendingIntent.getBroadcast(context, 1000 + widgetId, intent, flags)
  }

  fun handle(context: Context, uri: Uri?) {
    if (uri == null) return
    val action = uri.getQueryParameter("action").orEmpty()
    if (action == "open") {
      openTask(context, uri.getQueryParameter("id").orEmpty())
      return
    }
    val token = sessionToken(context)
    if (token.isNullOrEmpty()) {
      clearLoggedOut(context)
      redraw(context)
      return
    }
    when (action) {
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
    val seen = mutableSetOf<String>()
    for (i in 0 until groups.length()) {
      val group = groups.optJSONObject(i) ?: continue
      val items = group.optJSONArray("tasks") ?: continue
      for (j in 0 until items.length()) {
        val raw = items.optJSONObject(j) ?: continue
        val task = taskFromApi(raw)
        val id = task.optString("id")
        if (id.isNotEmpty() && !seen.add(id)) continue
        tasks.put(task)
      }
    }
    appendCompletedTasks(context, token, tasks, seen)
    writeTasks(context, tasks)
  }

  private fun appendCompletedTasks(
    context: Context,
    token: String,
    tasks: JSONArray,
    seen: MutableSet<String>,
  ) {
    var offset = 0
    while (offset < 1000) {
      val body = requestBody(
        context,
        token,
        "GET",
        "$API/tasks/?is_completed=true&limit=100&offset=$offset&_=${System.currentTimeMillis()}",
      ) ?: return
      val page = try {
        JSONObject(body)
      } catch (_: Exception) {
        return
      }
      val results = page.optJSONArray("results") ?: return
      for (i in 0 until results.length()) {
        val raw = results.optJSONObject(i) ?: continue
        val task = taskFromApi(raw)
        val id = task.optString("id")
        if (id.isEmpty() || !seen.add(id)) continue
        tasks.put(task)
      }
      if (page.isNull("next") || results.length() == 0) return
      offset += results.length()
    }
  }

  private fun taskFromApi(raw: JSONObject): JSONObject {
    val dueAt = jsonText(raw, "due_at")
    val clock = wallClock(dueAt)
    val allDay = raw.optBoolean("is_all_day")
    val dueDate = clock?.first ?: ""
    val rawDueTime = clock?.second.orEmpty()
    val dueTime = if (allDay || rawDueTime == "00:00") "" else rawDueTime
    val repeat = jsonText(raw, "repeat_unit").let { it.isNotEmpty() && it != "none" }
    return JSONObject()
      .put("id", raw.opt("id")?.toString() ?: "")
      .put("title", jsonText(raw, "title"))
      .put("dueDate", dueDate)
      .put("dueTime", dueTime)
      .put("completed", raw.optBoolean("is_completed"))
      .put("priority", priorityName(jsonText(raw, "priority")))
      .put("repeat", repeat)
  }

  private fun wallClock(iso: String): Pair<String, String>? {
    if (iso.isEmpty()) return null
    return try {
      val local = java.time.OffsetDateTime.parse(iso)
        .atZoneSameInstant(java.time.ZoneId.systemDefault())
      local.toLocalDate().toString() to "%02d:%02d".format(local.hour, local.minute)
    } catch (_: Exception) {
      try {
        val local = java.time.LocalDateTime.parse(iso.take(19))
        local.toLocalDate().toString() to "%02d:%02d".format(local.hour, local.minute)
      } catch (_: Exception) {
        if (iso.length >= 10) iso.substring(0, 10) to "" else null
      }
    }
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
      if (jsonText(task, "dueDate") != selected) continue
      if (!showCompleted(context) && task.optBoolean("completed")) continue
      dayTasks.add(task)
    }
    dayTasks.sortWith(
      compareBy<JSONObject> { jsonText(it, "dueTime").ifEmpty { "99:99" } }
        .thenBy { jsonText(it, "title") },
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
      edit.putString("task_${i}_id", task?.let { jsonText(it, "id") } ?: "")
      edit.putString("task_${i}_title", task?.let { jsonText(it, "title") } ?: "")
      val dueTime = task?.let { jsonText(it, "dueTime") }.orEmpty().let {
        if (it == "00:00") "" else it
      }
      val label = when {
        task == null -> ""
        dueTime.isNotEmpty() -> dueTime
        selected == today -> "Сегодня"
        else -> jsonText(task, "dueDate")
      }
      edit.putString("task_${i}_label", label)
      edit.putString("task_${i}_priority", task?.let { jsonText(it, "priority") } ?: "")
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

  private fun openTask(context: Context, id: String) {
    val uri = if (id.isEmpty()) {
      Uri.parse("otter://widget")
    } else {
      Uri.parse("otter://widget?action=open&id=$id")
    }
    launchIntent(context, uri.toString(), 17).send()
  }

  private fun redraw(context: Context) {
    val manager = AppWidgetManager.getInstance(context)
    val ids = manager.getAppWidgetIds(ComponentName(context, OtterCalendarWidgetProvider::class.java))
    val intent = Intent(context, OtterCalendarWidgetProvider::class.java).apply {
      action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
      putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
    }
    context.sendBroadcast(intent)
    manager.notifyAppWidgetViewDataChanged(ids, R.id.widget_task_list)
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

  private fun showCompleted(context: Context): Boolean {
    val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    if (!prefs.contains("widgetShowCompleted")) return true
    return when (val value = prefs.all["widgetShowCompleted"]) {
      is Boolean -> value
      is String -> value.equals("true", ignoreCase = true) || value == "1"
      is Int -> value != 0
      else -> true
    }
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

  private fun jsonText(task: JSONObject, key: String): String {
    if (!task.has(key) || task.isNull(key)) return ""
    val value = task.optString(key).trim()
    return if (value.isEmpty() || value.equals("null", ignoreCase = true)) "" else value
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
