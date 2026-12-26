package com.example.family_guard

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageStatsManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.telecom.TelecomManager
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor

/** Chạy trên máy của bé: đo thời gian dùng và che ứng dụng bị chặn. */
class AppControlService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private lateinit var tracker: ForegroundTracker
    private lateinit var rules: AppControlRules
    private var rulesStamp = -1L
    private var lastSnapshot = 0L
    private var overlay: View? = null
    private var overlayFor: String? = null
    private var syncEngine: FlutterEngine? = null

    // Hệ thống vẫn tính giờ cho ứng dụng nằm dưới màn hình khóa, nên phải trừ ra.
    private val coveredMillis = mutableMapOf<String, Long>()
    private var coveredApp: String? = null
    private var coveredDay = 0L
    private var lastTick = 0L

    private val tick = object : Runnable {
        override fun run() {
            try {
                check()
            } catch (error: Exception) {
                Log.w(TAG, "Không kiểm tra được ứng dụng đang mở", error)
            }
            if (!rules.enabled) {
                stopSelf()
                return
            }
            handler.postDelayed(this, TICK_MS)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        tracker = ForegroundTracker(
            getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager,
        )
        rules = AppControlStore.readRules(this)
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
        } else {
            0
        }
        ServiceCompat.startForeground(this, NOTIFICATION_ID, notification(), type)
        handler.post(tick)
        if (rules.enabled) startSyncEngine()
    }

    /** Đồng bộ với máy chủ ngay cả khi màn hình của app đã đóng. */
    private fun startSyncEngine() {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)
        syncEngine = FlutterEngine(applicationContext).also {
            it.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(
                    loader.findAppBundlePath(),
                    "package:family_guard/core/services/app_control_sync_service.dart",
                    "appControlBackground",
                ),
            )
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int = START_STICKY

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        hideOverlay()
        syncEngine?.destroy()
        syncEngine = null
        super.onDestroy()
    }

    private fun check() {
        val stamp = AppControlStore.rulesModifiedAt(this)
        if (stamp != rulesStamp) {
            rulesStamp = stamp
            rules = AppControlStore.readRules(this)
        }
        val now = System.currentTimeMillis()
        val hasUsage = AppControlStore.hasUsageAccess(this)
        if (hasUsage && (getSystemService(POWER_SERVICE) as PowerManager).isInteractive) {
            tracker.update(now)
        }
        val usage = if (hasUsage) usageWithoutCovered(now) else emptyMap()
        if (now - lastSnapshot >= SNAPSHOT_MS || now < lastSnapshot) {
            lastSnapshot = now
            AppControlStore.writeSnapshot(this, usage)
        }

        val app = tracker.current
        val reason = if (hasUsage && rules.enabled && app != null) blockReason(app, usage) else null
        if (reason == null) hideOverlay() else showOverlay(app!!, reason)
        coveredApp = if (overlay != null) app else null
        lastTick = now
    }

    private fun usageWithoutCovered(now: Long): Map<String, Long> {
        val today = AppControlStore.startOfToday()
        if (today != coveredDay) {
            coveredDay = today
            coveredMillis.clear()
            lastTick = maxOf(lastTick, today)
        }
        val covered = coveredApp
        if (covered != null && covered == tracker.current && now > lastTick) {
            coveredMillis[covered] = (coveredMillis[covered] ?: 0L) + now - lastTick
        }
        return tracker.usage(now).mapValues { (app, millis) ->
            maxOf(0L, millis - (coveredMillis[app] ?: 0L))
        }
    }

    private fun blockReason(app: String, usage: Map<String, Long>): String? {
        if (app in alwaysAllowed()) return null
        if (rules.paused) return "Bố mẹ đang tạm dừng việc dùng máy. Con vẫn gọi điện được."
        if (app in rules.blocked) return "Bố mẹ đã chặn ứng dụng này."
        val limit = rules.limitsMinutes[app] ?: return null
        val used = usage[app] ?: 0L
        return if (used >= limit * 60_000L) "Con đã dùng hết $limit phút của hôm nay." else null
    }

    /** Không bao giờ che: màn hình chính, gọi điện, giao diện hệ thống và app này. */
    private fun alwaysAllowed(): Set<String> {
        // Cài đặt cũng có một màn hình chính dự phòng (ưu tiên âm), không tính.
        val homes = packageManager.queryIntentActivities(homeIntent(), 0)
            .filter { it.priority >= 0 }
            .map { it.activityInfo.packageName }
        val dialer = (getSystemService(TELECOM_SERVICE) as? TelecomManager)?.defaultDialerPackage
        return homes.toSet() + setOfNotNull(
            packageName, dialer,
            "com.android.systemui", "com.android.phone", "com.android.server.telecom",
        )
    }

    private fun homeIntent() = Intent(Intent.ACTION_MAIN)
        .addCategory(Intent.CATEGORY_HOME)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

    private fun showOverlay(app: String, reason: String) {
        if (overlay != null && overlayFor == app + reason) return
        hideOverlay()
        if (!Settings.canDrawOverlays(this)) return
        if (app == SETTINGS_PACKAGE) {
            // Android ẩn mọi lớp che trên app Cài đặt, nên đưa về màn hình chính.
            startActivity(homeIntent())
            Toast.makeText(this, reason, Toast.LENGTH_LONG).show()
            return
        }
        val label = try {
            packageManager.getApplicationLabel(packageManager.getApplicationInfo(app, 0))
        } catch (error: PackageManager.NameNotFoundException) {
            app
        }
        val view = blockView(label.toString(), reason)
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.OPAQUE,
        )
        (getSystemService(WINDOW_SERVICE) as WindowManager).addView(view, params)
        overlay = view
        overlayFor = app + reason
    }

    private fun hideOverlay() {
        val view = overlay ?: return
        overlay = null
        overlayFor = null
        (getSystemService(WINDOW_SERVICE) as WindowManager).removeView(view)
    }

    private fun blockView(label: String, reason: String): View {
        val dp = resources.displayMetrics.density
        fun text(value: String, size: Float, color: String) = TextView(this).apply {
            text = value
            textSize = size
            gravity = Gravity.CENTER
            setTextColor(Color.parseColor(color))
            setPadding(0, 0, 0, (16 * dp).toInt())
        }
        return LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            isClickable = true
            setBackgroundColor(Color.parseColor("#F0F8F7"))
            setPadding((32 * dp).toInt(), 0, (32 * dp).toInt(), 0)
            addView(text("🔒", 52f, "#171D1D"))
            addView(text(label, 24f, "#171D1D"))
            addView(text(reason, 16f, "#3C4949"))
            addView(Button(this@AppControlService).apply {
                text = "Về màn hình chính"
                isAllCaps = false
                textSize = 16f
                setTextColor(Color.WHITE)
                background = GradientDrawable().apply {
                    cornerRadius = 28 * dp
                    setColor(Color.parseColor("#01ADB2"))
                }
                setPadding((28 * dp).toInt(), 0, (28 * dp).toInt(), 0)
                setOnClickListener { startActivity(homeIntent()) }
            })
        }
    }

    private fun notification(): Notification {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "Quản lý ứng dụng", NotificationManager.IMPORTANCE_LOW),
        )
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE,
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_launcher_foreground)
            .setContentTitle("Đang quản lý ứng dụng")
            .setContentText("Bố mẹ xem được thời gian con dùng từng ứng dụng.")
            .setContentIntent(open)
            .setOngoing(true)
            .build()
    }

    companion object {
        private const val TAG = "AppControl"
        private const val SETTINGS_PACKAGE = "com.android.settings"
        private const val CHANNEL_ID = "app_control"
        private const val NOTIFICATION_ID = 7301
        private const val TICK_MS = 1_000L
        private const val SNAPSHOT_MS = 15_000L

        fun start(context: Context) {
            ContextCompat.startForegroundService(
                context,
                Intent(context, AppControlService::class.java),
            )
        }
    }
}

/** Bật lại sau khi khởi động máy hoặc cập nhật app. */
class AppControlBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (AppControlStore.readRules(context).enabled) {
            AppControlService.start(context)
        }
    }
}
