package com.nirjas.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.PersistableBundle
import java.net.HttpURLConnection
import java.net.URL
import java.util.Calendar
import java.util.TimeZone

/**
 * Stage 2 background morning check (2026-12-21, zero dependencies).
 *
 * A framework JobScheduler job (~08:15 Asia/Dhaka, inexact,
 * network-constrained, persisted across reboot) that fetches ONLY
 * the editions index, compares its newest edition_date with the
 * newest date the phone holds (mirrored from Dart), and posts the
 * daily notification only when a genuinely newer edition exists.
 * It never downloads an edition: tap opens the app and the existing
 * Dart path downloads + validates. Low-data therefore needs no
 * special case here — this job is notify-only by construction.
 *
 * No exact-alarm permission, no battery-optimization prompt.
 * POST_NOTIFICATIONS denied = silent no-op post. Force-stop and
 * aggressive OEM battery killers can still suppress it; Dart
 * re-arms on every boot/resume/sync so it self-heals on next open.
 */
object MorningCheckScheduler {
    const val JOB_ID = 20261221
    private const val PREFS = "nirjas_morning_check"
    private const val KEY_ENABLED = "enabled"
    private const val KEY_INDEX_URL = "index_url"
    private const val KEY_NEWEST_HELD = "newest_held_date"
    private const val KEY_LAST_NOTIFIED = "last_notified_date"
    private const val KEY_LOW_DATA = "low_data"
    private const val KEY_TITLE = "title"
    private const val KEY_BODY = "body"
    private const val KEY_CHANNEL_ID = "channel_id"
    private const val KEY_CHANNEL_NAME = "channel_name"
    private const val DEFAULT_INDEX_URL =
        "https://amiroudro.github.io/nirjas-editions/editions/index.json"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Mirror Dart truth into native prefs and (re-)arm the job. */
    fun arm(
        context: Context,
        indexUrl: String?,
        newestHeldDate: String?,
        lowData: Boolean,
        title: String?,
        body: String?,
        channelId: String?,
        channelName: String?,
    ) {
        prefs(context).edit()
            .putBoolean(KEY_ENABLED, true)
            .putString(KEY_INDEX_URL, indexUrl ?: DEFAULT_INDEX_URL)
            .putString(KEY_NEWEST_HELD, newestHeldDate ?: "")
            .putBoolean(KEY_LOW_DATA, lowData)
            .putString(KEY_TITLE, title ?: "নির্যাস")
            .putString(KEY_BODY, body ?: "আজকের সংবাদপত্র এসেছে — পড়তে ট্যাপ করুন")
            .putString(KEY_CHANNEL_ID, channelId ?: "nirjas_daily")
            .putString(KEY_CHANNEL_NAME, channelName ?: "Daily newspaper")
            .apply()
        // If today's edition is still missing inside the morning
        // window (e.g. cold-start sync failed offline), retry soon
        // instead of waiting for tomorrow.
        val now = System.currentTimeMillis()
        val dhaka = Calendar.getInstance(TimeZone.getTimeZone("GMT+06:00"))
        val minutes = dhaka.get(Calendar.HOUR_OF_DAY) * 60 +
            dhaka.get(Calendar.MINUTE)
        val today = dhakaDateString(now)
        val held = newestHeldDate ?: ""
        if (minutes in (8 * 60 + 15)..(11 * 60) && held < today) {
            schedule(context, delayMs = 45L * 60 * 1000, attempt = 1)
        } else {
            schedule(context, delayMs = nextMorningDelayMs(now), attempt = 0)
        }
    }

    fun cancel(context: Context) {
        prefs(context).edit().putBoolean(KEY_ENABLED, false).apply()
        val scheduler =
            context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
        scheduler.cancel(JOB_ID)
    }

    /** Boot: persisted jobs survive, but re-arm anyway (OEM safety). */
    fun rearmAfterBoot(context: Context) {
        val p = prefs(context)
        if (!p.getBoolean(KEY_ENABLED, false)) return
        if (p.getString(KEY_INDEX_URL, null) == null) return
        schedule(
            context,
            delayMs = nextMorningDelayMs(System.currentTimeMillis()),
            attempt = 0,
        )
    }

    fun schedule(context: Context, delayMs: Long, attempt: Int) {
        val scheduler =
            context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
        val extras = PersistableBundle().apply { putInt("attempt", attempt) }
        val job = JobInfo.Builder(
            JOB_ID,
            ComponentName(context, MorningCheckJobService::class.java),
        )
            .setMinimumLatency(delayMs.coerceAtLeast(0))
            // Inexact window: 45 minutes of Doze/OEM slack is fine
            // for a newspaper; punctuality is not worth a prompt.
            .setOverrideDeadline(delayMs.coerceAtLeast(0) + 45L * 60 * 1000)
            .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
            .setPersisted(true)
            .setExtras(extras)
            .build()
        scheduler.schedule(job)
    }

    fun scheduleTomorrow(context: Context) {
        schedule(
            context,
            delayMs = nextMorningDelayMs(System.currentTimeMillis()),
            attempt = 0,
        )
    }

    /** Retry ladder: +45 min, up to 3 attempts, not past 11:00 Dhaka. */
    fun scheduleRetryOrTomorrow(context: Context, attempt: Int) {
        val dhaka = Calendar.getInstance(TimeZone.getTimeZone("GMT+06:00"))
        val minutes = dhaka.get(Calendar.HOUR_OF_DAY) * 60 +
            dhaka.get(Calendar.MINUTE)
        if (attempt < 3 && minutes + 45 <= 11 * 60) {
            schedule(context, delayMs = 45L * 60 * 1000, attempt = attempt + 1)
        } else {
            scheduleTomorrow(context)
        }
    }

    /** Milliseconds until next 08:15 Asia/Dhaka (fixed UTC+6). */
    fun nextMorningDelayMs(nowMs: Long): Long {
        val tz = TimeZone.getTimeZone("GMT+06:00")
        val candidate = Calendar.getInstance(tz).apply {
            timeInMillis = nowMs
            set(Calendar.HOUR_OF_DAY, 8)
            set(Calendar.MINUTE, 15)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (candidate.timeInMillis <= nowMs) {
            candidate.add(Calendar.DAY_OF_YEAR, 1)
        }
        return candidate.timeInMillis - nowMs
    }

    fun dhakaDateString(nowMs: Long): String {
        val c = Calendar.getInstance(TimeZone.getTimeZone("GMT+06:00"))
        c.timeInMillis = nowMs
        return "%04d-%02d-%02d".format(
            c.get(Calendar.YEAR),
            c.get(Calendar.MONTH) + 1,
            c.get(Calendar.DAY_OF_MONTH),
        )
    }

    fun readState(context: Context): Map<String, String> {
        val p = prefs(context)
        return mapOf(
            "indexUrl" to (p.getString(KEY_INDEX_URL, null) ?: DEFAULT_INDEX_URL),
            "newestHeld" to (p.getString(KEY_NEWEST_HELD, null) ?: ""),
            "lastNotified" to (p.getString(KEY_LAST_NOTIFIED, null) ?: ""),
            "title" to (p.getString(KEY_TITLE, null) ?: "নির্যাস"),
            "body" to (p.getString(KEY_BODY, null)
                ?: "আজকের সংবাদপত্র এসেছে — পড়তে ট্যাপ করুন"),
            "channelId" to (p.getString(KEY_CHANNEL_ID, null) ?: "nirjas_daily"),
            "channelName" to (p.getString(KEY_CHANNEL_NAME, null)
                ?: "Daily newspaper"),
        )
    }

    fun recordNotified(context: Context, date: String) {
        prefs(context).edit().putString(KEY_LAST_NOTIFIED, date).apply()
    }

    fun isEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ENABLED, false)
}

class MorningCheckBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action == Intent.ACTION_BOOT_COMPLETED) {
            MorningCheckScheduler.rearmAfterBoot(context)
        }
    }
}

class MorningCheckJobService : JobService() {
    @Volatile
    private var worker: Thread? = null

    override fun onStartJob(params: JobParameters?): Boolean {
        val attempt = params?.extras?.getInt("attempt", 0) ?: 0
        worker = Thread {
            try {
                runCheck(attempt)
            } catch (_: Exception) {
                // Silent failure, self-healing: retry ladder, then
                // tomorrow. Never crash, never error UI.
                MorningCheckScheduler.scheduleRetryOrTomorrow(this, attempt)
            } finally {
                jobFinished(params, false)
            }
        }.apply { start() }
        return true // work continues on the worker thread
    }

    override fun onStopJob(params: JobParameters?): Boolean {
        worker?.interrupt()
        return true // reschedule: constraints will be re-met
    }

    private fun runCheck(attempt: Int) {
        if (!MorningCheckScheduler.isEnabled(this)) return
        val state = MorningCheckScheduler.readState(this)
        val newestRemote = fetchNewestEditionDate(state["indexUrl"]!!)
        if (newestRemote == null) {
            // Offline is handled by the network constraint; a fetch
            // failure here (CDN lag, bad index) retries, not gives up.
            MorningCheckScheduler.scheduleRetryOrTomorrow(this, attempt)
            return
        }
        val held = state["newestHeld"] ?: ""
        val lastNotified = state["lastNotified"] ?: ""
        if (newestRemote > held && newestRemote != lastNotified) {
            if (postNotification(state, newestRemote)) {
                MorningCheckScheduler.recordNotified(this, newestRemote)
            }
            MorningCheckScheduler.scheduleTomorrow(this)
        } else if (newestRemote <= held) {
            // Already have it (or a correction only — corrections
            // never notify). If today is still missing, the publish
            // may just be late: retry ladder within the window.
            val today = MorningCheckScheduler.dhakaDateString(
                System.currentTimeMillis(),
            )
            if (held < today) {
                MorningCheckScheduler.scheduleRetryOrTomorrow(this, attempt)
            } else {
                MorningCheckScheduler.scheduleTomorrow(this)
            }
        } else {
            MorningCheckScheduler.scheduleTomorrow(this)
        }
    }

    /** GET the index only; parse edition_date values; return max. */
    private fun fetchNewestEditionDate(indexUrl: String): String? {
        val url = URL(indexUrl)
        if (url.protocol != "https" && url.protocol != "http") return null
        val connection = url.openConnection() as HttpURLConnection
        connection.connectTimeout = 15_000
        connection.readTimeout = 15_000
        connection.setRequestProperty("User-Agent", "Nirjas morning check")
        try {
            if (connection.responseCode != HttpURLConnection.HTTP_OK) return null
            val body = connection.inputStream.bufferedReader().use { reader ->
                val buffer = CharArray(8192)
                val out = StringBuilder()
                while (true) {
                    val read = reader.read(buffer)
                    if (read < 0) break
                    out.append(buffer, 0, read)
                    if (out.length > 2_000_000) return null // index cap
                }
                out.toString()
            }
            val dates = Regex(""""edition_date"\s*:\s*"(\d{4}-\d{2}-\d{2})"""")
                .findAll(body)
                .map { it.groupValues[1] }
                .toList()
            return dates.maxOrNull()
        } finally {
            connection.disconnect()
        }
    }

    /** Returns true when posted. Denied permission = silent no-op. */
    private fun postNotification(
        state: Map<String, String>,
        date: String,
    ): Boolean {
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        val manager =
            getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = state["channelId"]!!
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    channelId,
                    state["channelName"],
                    NotificationManager.IMPORTANCE_DEFAULT,
                ).apply {
                    description =
                        "Notifies when a new daily newspaper (edition) is available."
                },
            )
        }
        val tapIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("edition_date", date)
        }
        val pending = PendingIntent.getActivity(
            this,
            date.replace("-", "").toIntOrNull() ?: 0,
            tapIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val notification = builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(state["title"])
            .setContentText(state["body"])
            .setContentIntent(pending)
            .setAutoCancel(true)
            .build()
        // Same YYYYMMDD id as the Dart notification: a race replaces,
        // never duplicates.
        manager.notify(date.replace("-", "").toIntOrNull() ?: date.hashCode(), notification)
        return true
    }
}
