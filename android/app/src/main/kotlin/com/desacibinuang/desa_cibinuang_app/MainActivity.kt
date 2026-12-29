package com.desacibinuang.desa_cibinuang_app

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val LOCATION_CHANNEL = "com.desacibinuang.app/location"
    private val CAMERA_CHANNEL = "com.desacibinuang.app/camera"
    private val LOCATION_REQ_CODE = 4102
    private val CAMERA_REQ_CODE = 4103
    private var pendingResult: MethodChannel.Result? = null
    private var pendingCameraResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOCATION_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "getCurrentPosition") {
                    if (pendingResult != null) {
                        result.error("BUSY", "Permintaan lokasi sedang berlangsung.", null)
                        return@setMethodCallHandler
                    }
                    if (hasLocationPermission()) {
                        fetchDeviceLocation(result)
                    } else {
                        pendingResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(
                                Manifest.permission.ACCESS_FINE_LOCATION,
                                Manifest.permission.ACCESS_COARSE_LOCATION
                            ),
                            LOCATION_REQ_CODE
                        )
                    }
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CAMERA_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "checkCameraPermission" -> {
                        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)) {
                            result.success("unavailable")
                        } else if (hasCameraPermission()) {
                            result.success("granted")
                        } else {
                            result.success("denied")
                        }
                    }
                    "requestCameraPermission" -> {
                        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)) {
                            result.success("unavailable")
                        } else if (hasCameraPermission()) {
                            result.success("granted")
                        } else if (pendingCameraResult != null) {
                            result.error("BUSY", "Permintaan izin kamera sedang berlangsung.", null)
                        } else {
                            pendingCameraResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.CAMERA),
                                CAMERA_REQ_CODE
                            )
                        }
                    }
                    "openAppSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.fromParts("package", packageName, null)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasCameraPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.CAMERA
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun hasLocationPermission(): Boolean {
        val fine = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION)
        val coarse = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION)
        return fine == PackageManager.PERMISSION_GRANTED || coarse == PackageManager.PERMISSION_GRANTED
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == LOCATION_REQ_CODE) {
            val res = pendingResult
            pendingResult = null
            if (res != null) {
                if (hasLocationPermission()) {
                    fetchDeviceLocation(res)
                } else {
                    res.error(
                        "PERMISSION_DENIED",
                        "Izin lokasi GPS ditolak. Aktifkan izin lokasi di pengaturan Android untuk presensi GPS.",
                        null
                    )
                }
            }
        } else if (requestCode == CAMERA_REQ_CODE) {
            val res = pendingCameraResult
            pendingCameraResult = null
            if (res != null) {
                if (hasCameraPermission()) {
                    res.success("granted")
                } else {
                    val showRationale = ActivityCompat.shouldShowRequestPermissionRationale(
                        this,
                        Manifest.permission.CAMERA
                    )
                    res.success(if (showRationale) "denied" else "permanently_denied")
                }
            }
        }
    }

    @Suppress("MissingPermission")
    private fun fetchDeviceLocation(result: MethodChannel.Result) {
        val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val gpsEnabled = lm.isProviderEnabled(LocationManager.GPS_PROVIDER)
        val netEnabled = lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)

        if (!gpsEnabled && !netEnabled) {
            result.error(
                "LOCATION_DISABLED",
                "Layanan lokasi (GPS) pada ponsel sedang nonaktif. Silakan aktifkan GPS terlebih dahulu.",
                null
            )
            return
        }

        // Check fresh lastKnownLocation (< 2 minutes old)
        val nowMs = System.currentTimeMillis()
        val bestCached = listOfNotNull(
            if (gpsEnabled) lm.getLastKnownLocation(LocationManager.GPS_PROVIDER) else null,
            if (netEnabled) lm.getLastKnownLocation(LocationManager.NETWORK_PROVIDER) else null
        ).filter { (nowMs - it.time) < 120_000 }
            .minByOrNull { it.accuracy }

        if (bestCached != null) {
            result.success(
                mapOf(
                    "latitude" to bestCached.latitude,
                    "longitude" to bestCached.longitude,
                    "accuracy" to bestCached.accuracy.toDouble()
                )
            )
            return
        }

        var completed = false
        val handler = Handler(Looper.getMainLooper())
        val listener = object : LocationListener {
            override fun onLocationChanged(loc: Location) {
                if (completed) return
                completed = true
                lm.removeUpdates(this)
                result.success(
                    mapOf(
                        "latitude" to loc.latitude,
                        "longitude" to loc.longitude,
                        "accuracy" to loc.accuracy.toDouble()
                    )
                )
            }
            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
        }

        val provider = if (gpsEnabled) LocationManager.GPS_PROVIDER else LocationManager.NETWORK_PROVIDER
        lm.requestLocationUpdates(provider, 0L, 0f, listener, Looper.getMainLooper())

        handler.postDelayed({
            if (!completed) {
                completed = true
                lm.removeUpdates(listener)
                val fallback = listOfNotNull(
                    lm.getLastKnownLocation(LocationManager.GPS_PROVIDER),
                    lm.getLastKnownLocation(LocationManager.NETWORK_PROVIDER)
                ).maxByOrNull { it.time }

                if (fallback != null) {
                    result.success(
                        mapOf(
                            "latitude" to fallback.latitude,
                            "longitude" to fallback.longitude,
                            "accuracy" to fallback.accuracy.toDouble()
                        )
                    )
                } else {
                    result.error(
                        "TIMEOUT",
                        "Gagal memperoleh sinyal satelit GPS tepat waktu. Pastikan Anda berada di area terbuka atau gunakan Scan QR Absensi.",
                        null
                    )
                }
            }
        }, 10_000L)
    }
}
