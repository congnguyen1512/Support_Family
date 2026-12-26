package com.example.family_guard

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Process
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/** Luật do phụ huynh đặt. */
data class AppControlRules(
    val enabled: Boolean,
    val paused: Boolean,
    val blocked: Set<String>,
    val limitsMinutes: Map<String, Int>,
)

/**
 * Trao đổi với Flutter qua hai tệp trong filesDir, vì phần Flutter chạy nền
 * (khi nhận tin từ máy chủ) không gọi được kênh của MainActivity.
 */
object AppControlStore {
    private const val RULES_FILE = "app_control_rules.json"
    private const val SNAPSHOT_FILE = "app_control_snapshot.json"

    fun readRules(context: Context): AppControlRules {
        val none = AppControlRules(false, false, emptySet(), emptyMap())
        val file = File(context.filesDir, RULES_FILE)
        if (!file.exists()) return none
        return try {
            val json = JSONObject(file.readText())
            val blocked = mutableSetOf<String>()
            val limits = mutableMapOf<String, Int>()
            val apps = json.optJSONArray("apps") ?: JSONArray()
            for (i in 0 until apps.length()) {
                val app = apps.getJSONObject(i)
                val name = app.getString("package_name")
                if (app.optBoolean("blocked")) blocked.add(name)
                val limit = app.optInt("daily_limit_minutes", 0)
                if (limit > 0) limits[name] = limit
            }
            AppControlRules(
                json.optBoolean("enabled"),
                json.optBoolean("paused"),
                blocked,
                limits,
            )
        } catch (error: Exception) {
            none
        }
    }

    fun rulesModifiedAt(context: Context): Long =
        File(context.filesDir, RULES_FILE).lastModified()

    fun writeSnapshot(context: Context, usageMillis: Map<String, Long>) {
        val apps = JSONArray()
        for ((name, label) in launchableApps(context)) {
            apps.put(
                JSONObject()
                    .put("package_name", name)
                    .put("label", label)
                    .put("minutes_today", ((usageMillis[name] ?: 0L) / 60_000L).toInt()),
            )
        }
        val json = JSONObject()
            .put("usage_date", SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date()))
            .put("device_name", deviceName())
            .put("os_version", "Android ${Build.VERSION.RELEASE}")
            .put("usage_access", hasUsageAccess(context))
            .put("overlay_access", Settings.canDrawOverlays(context))
            .put("apps", apps)
        val temp = File(context.filesDir, "$SNAPSHOT_FILE.tmp")
        temp.writeText(json.toString())
        temp.renameTo(File(context.filesDir, SNAPSHOT_FILE))
    }

    /** Các ứng dụng có biểu tượng trên màn hình, trừ chính app này. */
    private fun launchableApps(context: Context): Map<String, String> {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return context.packageManager.queryIntentActivities(intent, 0)
            .filter { it.activityInfo.packageName != context.packageName }
            .associate {
                it.activityInfo.packageName to
                    it.activityInfo.applicationInfo.loadLabel(context.packageManager).toString()
            }
    }

    private fun deviceName(): String {
        val maker = Build.MANUFACTURER.replaceFirstChar { it.uppercase() }
        return if (Build.MODEL.startsWith(maker, ignoreCase = true)) Build.MODEL
        else "$maker ${Build.MODEL}"
    }

    @Suppress("DEPRECATION")
    fun hasUsageAccess(context: Context): Boolean {
        val ops = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        return ops.checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            Process.myUid(),
            context.packageName,
        ) == AppOpsManager.MODE_ALLOWED
    }

    fun startOfToday(): Long = Calendar.getInstance().apply {
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }.timeInMillis
}

/** Cộng dồn thời gian mở của từng ứng dụng trong ngày từ nhật ký hệ thống. */
class ForegroundTracker(private val stats: UsageStatsManager) {
    private var dayStart = 0L
    private var settledUntil = 0L
    private var settled = ForegroundState()
    private var live = ForegroundState()

    val current: String? get() = live.current

    fun update(now: Long = System.currentTimeMillis()) {
        val today = AppControlStore.startOfToday()
        if (today != dayStart) {
            // Đọc lùi sáu giờ để biết ứng dụng nào đang mở lúc nửa đêm.
            dayStart = today
            settledUntil = today - 6 * 3_600_000L
            settled = ForegroundState(dayStart)
        }
        // Android ghi nhật ký trễ, nên đoạn cuối được đọc lại ở mỗi lượt.
        val settleTo = maxOf(settledUntil, now - LATE_EVENTS_MS)
        settled.apply(stats.queryEvents(settledUntil, settleTo))
        settledUntil = settleTo
        live = settled.copy().apply { apply(stats.queryEvents(settleTo, now + 1)) }
    }

    fun usage(now: Long = System.currentTimeMillis()): Map<String, Long> = live.usage(now)

    private companion object {
        const val LATE_EVENTS_MS = 10_000L
    }
}

private class ForegroundState(private val dayStart: Long = 0L) {
    private val totals = mutableMapOf<String, Long>()
    private val openActivities = mutableMapOf<String, MutableSet<String>>()
    private var since = 0L

    var current: String? = null
        private set

    fun copy() = ForegroundState(dayStart).also { other ->
        other.totals.putAll(totals)
        openActivities.forEach { (name, open) -> other.openActivities[name] = open.toMutableSet() }
        other.since = since
        other.current = current
    }

    fun apply(events: UsageEvents) {
        val event = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val name = event.packageName ?: continue
            val screen = event.className ?: ""
            when (event.eventType) {
                UsageEvents.Event.ACTIVITY_RESUMED -> {
                    openActivities.getOrPut(name) { mutableSetOf() }.add(screen)
                    switchTo(name, event.timeStamp)
                }
                UsageEvents.Event.ACTIVITY_PAUSED,
                UsageEvents.Event.ACTIVITY_STOPPED -> {
                    val open = openActivities[name]
                    open?.remove(screen)
                    if (name == current && open.isNullOrEmpty()) {
                        switchTo(null, event.timeStamp)
                    }
                }
                UsageEvents.Event.SCREEN_NON_INTERACTIVE,
                UsageEvents.Event.DEVICE_SHUTDOWN -> {
                    openActivities.clear()
                    switchTo(null, event.timeStamp)
                }
            }
        }
    }

    fun usage(now: Long): Map<String, Long> {
        val result = totals.toMutableMap()
        current?.let { result[it] = (result[it] ?: 0L) + openMillis(now) }
        return result
    }

    private fun switchTo(name: String?, at: Long) {
        if (name == current) return
        current?.let { totals[it] = (totals[it] ?: 0L) + openMillis(at) }
        current = name
        since = at
    }

    private fun openMillis(until: Long) = maxOf(0L, until - maxOf(since, dayStart))
}
