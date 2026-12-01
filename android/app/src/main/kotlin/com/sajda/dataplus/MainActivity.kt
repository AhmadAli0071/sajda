package com.sajda.dataplus

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.util.Log
import androidx.core.view.WindowCompat
import com.facebook.ads.Ad
import com.facebook.ads.AdError
import com.facebook.ads.InterstitialAd
import com.facebook.ads.InterstitialAdListener
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var pendingDeepLink: String? = null
    private var deepLinkChannel: MethodChannel? = null
    private var metaAdsChannel: MethodChannel? = null
    private var metaInterstitial: InterstitialAd? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        deepLinkChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "sajda/deeplink"
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "consumeLink" -> {
                        result.success(pendingDeepLink)
                        pendingDeepLink = null
                    }
                    else -> result.notImplemented()
                }
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "sajda/app_info"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getVersion" -> {
                    try {
                        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageInfo(
                                packageName,
                                PackageManager.PackageInfoFlags.of(0)
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageInfo(packageName, 0)
                        }
                        result.success(mapOf("version" to (info.versionName ?: "")))
                    } catch (e: Exception) {
                        result.error("APP_INFO_FAILED", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "sajda/hardware"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasCompassSensor" -> {
                    try {
                        val sensorManager =
                            getSystemService(Context.SENSOR_SERVICE) as SensorManager
                        val hasRotationVector =
                            sensorManager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR) != null
                        val hasMagnetometer =
                            sensorManager.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD) != null
                        result.success(hasRotationVector || hasMagnetometer)
                    } catch (e: Exception) {
                        result.error("SENSOR_CHECK_FAILED", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "sajda/prayer_alarm"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleAlarm" -> {
                    val prayerName = call.argument<String>("prayerName") ?: ""
                    val triggerAtMillis = (call.argument<Number>("triggerAtMillis") ?: 0L).toLong()
                    val hour = call.argument<Int>("hour") ?: 0
                    val minute = call.argument<Int>("minute") ?: 0
                    val isUrdu = call.argument<Boolean>("isUrdu") ?: false
                    val isReminder = call.argument<Boolean>("isReminder") ?: false
                    val mode = call.argument<String>("mode") ?: "full"
                    val notificationId = call.argument<Int>("notificationId") ?: 9000
                    val city = call.argument<String>("city")

                    val intent = PrayerAlarmScheduler.buildIntent(
                        this, prayerName, triggerAtMillis,
                        String.format("%02d:%02d", hour, minute),
                        isUrdu, isReminder, mode, notificationId, city
                    )
                    val success = PrayerAlarmScheduler.schedule(this, intent, notificationId)
                    result.success(success)
                }

                "cancelAlarm" -> {
                    val notificationId = call.argument<Int>("notificationId") ?: 9000
                    PrayerAlarmScheduler.cancel(this, notificationId)
                    result.success(true)
                }

                "cancelAllAlarms" -> {
                    PrayerAlarmScheduler.cancelAll(this)
                    result.success(true)
                }

                "vibrate" -> {
                    // Dart ints decode as java Integer â€” an argument<Long>
                    // cast throws ClassCastException and used to die here
                    // SILENTLY (success(false)), which is why release builds
                    // never vibrated. Read as Number and convert.
                    val duration = (call.argument<Number>("duration") ?: 50L).toLong()
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val vibratorManager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                            val vibrator = vibratorManager.defaultVibrator
                            vibrator.vibrate(VibrationEffect.createOneShot(duration, VibrationEffect.DEFAULT_AMPLITUDE))
                        } else {
                            @Suppress("DEPRECATION")
                            val vibrator = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                            @Suppress("DEPRECATION")
                            vibrator.vibrate(VibrationEffect.createOneShot(duration, VibrationEffect.DEFAULT_AMPLITUDE))
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        Log.w(TAG, "Native vibrate failed: ${e.message}")
                        // Report the failure so the Dart side can fall back
                        // to HapticFeedback instead of silently doing nothing.
                        result.error("VIBRATE_FAILED", e.message, null)
                    }
                }

                else -> result.notImplemented()
            }
        }

        // ── Meta Audience Network interstitial (direct SDK, no mediation) ──
        metaAdsChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "sajda/meta_ads"
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "loadInterstitial" -> {
                        val placementId = call.argument<String>("placementId") ?: ""
                        if (placementId.isEmpty()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        try {
                            metaInterstitial?.destroy()
                            val ad = InterstitialAd(this, placementId)
                            val listener = object : InterstitialAdListener {
                                override fun onAdLoaded(ad: Ad) {
                                    Log.d(TAG, "Meta interstitial LOADED")
                                    metaAdsChannel?.invokeMethod("onInterstitialLoaded", null)
                                }
                                override fun onError(ad: Ad, error: AdError) {
                                    Log.w(TAG, "Meta interstitial ERROR ${error.errorCode}: ${error.errorMessage}")
                                    metaAdsChannel?.invokeMethod(
                                        "onInterstitialError",
                                        mapOf(
                                            "code" to error.errorCode,
                                            "message" to (error.errorMessage ?: "")
                                        )
                                    )
                                }
                                override fun onAdClicked(ad: Ad) {}
                                override fun onLoggingImpression(ad: Ad) {}
                                override fun onInterstitialDisplayed(ad: Ad) {}
                                override fun onInterstitialDismissed(ad: Ad) {}
                            }
                            metaInterstitial = ad
                            val config = ad.buildLoadAdConfig().withAdListener(listener).build()
                            ad.loadAd(config)
                            result.success(true)
                        } catch (e: Exception) {
                            Log.w(TAG, "Meta interstitial load failed: ${e.message}")
                            result.success(false)
                        }
                    }

                    "showInterstitial" -> {
                        val ad = metaInterstitial
                        if (ad != null && ad.isAdLoaded) {
                            ad.show()
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
        }

        // System-settings helpers for background playback reliability
        // (battery-optimization exemption + notification settings on OEM
        // ROMs like HiOS that otherwise freeze/kill foreground services).
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "sajda/system_settings"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isIgnoringBatteryOptimizations" -> {
                    try {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }

                "requestIgnoreBatteryOptimizations" -> {
                    try {
                        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                        intent.data = Uri.parse("package:$packageName")
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        // ROM without the direct dialog â€” open the list instead.
                        try {
                            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                            result.success(true)
                        } catch (e2: Exception) {
                            result.success(false)
                        }
                    }
                }

                "openNotificationSettings" -> {
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            intent.putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            startActivity(intent)
                        } else {
                            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        try {
                            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                            result.success(true)
                        } catch (e2: Exception) {
                            result.success(false)
                        }
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleDeepLinkIntent(intent)
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.enableEdgeToEdge(window)
        handleDeepLinkIntent(intent)
    }

    private fun handleDeepLinkIntent(intent: Intent?) {
        val data = intent?.data ?: return
        val isSajdaLink = data.scheme == "sajda" && (data.host == "join" || data.host == "restore")
        // Firebase email-link sign-in lands on https://<project>.firebaseapp.com/__/auth/action
        val isAuthLink = data.scheme == "https" &&
            (data.host == "sajda-b8dce.firebaseapp.com" || data.host == "sajda-b8dce.web.app") &&
            (data.path?.startsWith("/__/auth") == true || data.getQueryParameter("oobCode") != null)
        if (isSajdaLink || isAuthLink) {
            val link = data.toString()
            val handler = deepLinkChannel
            if (handler != null) {
                handler.invokeMethod("onLink", link)
            } else {
                pendingDeepLink = link
            }
        }
    }

    companion object {
        private const val TAG = "MainActivity"
    }
}


