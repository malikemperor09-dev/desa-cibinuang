package com.desacibinuang.desa_cibinuang_app

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.desacibinuang.app/location"
    private val LOCATION_REQ_CODE = 4102
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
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
