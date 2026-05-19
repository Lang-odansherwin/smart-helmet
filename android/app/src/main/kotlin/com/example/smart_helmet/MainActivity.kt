package com.example.smart_helmet

import android.Manifest
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.os.Build
import android.content.pm.PackageManager
import android.telephony.SmsManager
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
	private val CHANNEL = "com.smarthelmet/sms"
	private var emergencyTone: Ringtone? = null

	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)
		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
			when (call.method) {
				"sendSms" -> {
					val phone: String? = call.argument("phone")
					val message: String? = call.argument("message")
					if (phone == null || message == null) {
						result.error("INVALID_ARGS", "Phone or message missing", null)
						return@setMethodCallHandler
					}

					if (ContextCompat.checkSelfPermission(this, Manifest.permission.SEND_SMS) != PackageManager.PERMISSION_GRANTED) {
						result.error("NO_PERMISSION", "SEND_SMS permission not granted", null)
						return@setMethodCallHandler
					}

					try {
						val smsManager = SmsManager.getDefault()
						val parts = smsManager.divideMessage(message)
						if (parts.size > 1) {
							smsManager.sendMultipartTextMessage(phone, null, parts, null, null)
						} else {
							smsManager.sendTextMessage(phone, null, message, null, null)
						}
						result.success(true)
					} catch (e: Exception) {
						result.error("SMS_FAILED", e.message, null)
					}
				}
				"startAlarm" -> {
					try {
						val audioManager = getSystemService(AUDIO_SERVICE) as AudioManager
						val maxVolume = audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM)
						audioManager.setStreamVolume(AudioManager.STREAM_ALARM, maxVolume, 0)

						val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
							?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
						emergencyTone?.stop()
						emergencyTone = RingtoneManager.getRingtone(applicationContext, uri)
						emergencyTone?.audioAttributes = AudioAttributes.Builder()
							.setUsage(AudioAttributes.USAGE_ALARM)
							.setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
							.build()
						if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
							emergencyTone?.isLooping = true
						}
						emergencyTone?.play()
						result.success(true)
					} catch (e: Exception) {
						result.error("ALARM_FAILED", e.message, null)
					}
				}
				"stopAlarm" -> {
					emergencyTone?.stop()
					emergencyTone = null
					result.success(true)
				}
				else -> result.notImplemented()
			}
		}
	}

	override fun onDestroy() {
		emergencyTone?.stop()
		emergencyTone = null
		super.onDestroy()
	}
}
