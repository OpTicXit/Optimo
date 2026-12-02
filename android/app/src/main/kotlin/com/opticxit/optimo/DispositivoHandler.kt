package com.opticxit.optimo

import android.app.ActivityManager
import android.app.usage.StorageStatsManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.display.DisplayManager
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.os.storage.StorageManager
import android.util.DisplayMetrics
import android.view.Display
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Lecturas rápidas del sistema. Solo informa: no cambia nada del teléfono. */
class DispositivoHandler(private val ctx: Context) : MethodChannel.MethodCallHandler {

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "almacenamiento" -> result.success(almacenamiento())
                "memoria" -> result.success(memoria())
                "bateria" -> result.success(bateria())
                "info" -> result.success(info())
                "hardware" -> result.success(hardware())
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("dispositivo", e.message, null)
        }
    }

    private fun almacenamiento(): Map<String, Long> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val ssm = ctx.getSystemService(StorageStatsManager::class.java)
                return mapOf(
                    "total" to ssm.getTotalBytes(StorageManager.UUID_DEFAULT),
                    "libre" to ssm.getFreeBytes(StorageManager.UUID_DEFAULT),
                )
            } catch (e: Exception) {
                // sigue con StatFs
            }
        }
        val fs = StatFs(Environment.getDataDirectory().path)
        return mapOf("total" to fs.totalBytes, "libre" to fs.availableBytes)
    }

    private fun memoria(): Map<String, Any> {
        val am = ctx.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val mi = ActivityManager.MemoryInfo()
        am.getMemoryInfo(mi)
        return mapOf("total" to mi.totalMem, "disponible" to mi.availMem, "baja" to mi.lowMemory)
    }

    private fun bateria(): Map<String, Any?> {
        val filtro = IntentFilter(Intent.ACTION_BATTERY_CHANGED)
        val i: Intent = (
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                ctx.registerReceiver(null, filtro, Context.RECEIVER_NOT_EXPORTED)
            } else {
                ctx.registerReceiver(null, filtro)
            }
            ) ?: return mapOf("nivel" to -1)
        val nivel = i.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val escala = i.getIntExtra(BatteryManager.EXTRA_SCALE, 100)
        val salud = when (i.getIntExtra(BatteryManager.EXTRA_HEALTH, 0)) {
            BatteryManager.BATTERY_HEALTH_GOOD -> "buena"
            BatteryManager.BATTERY_HEALTH_OVERHEAT -> "sobrecalentada"
            BatteryManager.BATTERY_HEALTH_DEAD -> "muerta"
            BatteryManager.BATTERY_HEALTH_OVER_VOLTAGE -> "sobrevoltaje"
            BatteryManager.BATTERY_HEALTH_UNSPECIFIED_FAILURE -> "fallo"
            BatteryManager.BATTERY_HEALTH_COLD -> "fria"
            else -> "desconocida"
        }
        val estado = when (i.getIntExtra(BatteryManager.EXTRA_STATUS, 0)) {
            BatteryManager.BATTERY_STATUS_CHARGING -> "cargando"
            BatteryManager.BATTERY_STATUS_DISCHARGING -> "descargando"
            BatteryManager.BATTERY_STATUS_FULL -> "completa"
            BatteryManager.BATTERY_STATUS_NOT_CHARGING -> "sinCargar"
            else -> "desconocido"
        }
        val conectado = when (i.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0)) {
            BatteryManager.BATTERY_PLUGGED_AC -> "ac"
            BatteryManager.BATTERY_PLUGGED_USB -> "usb"
            BatteryManager.BATTERY_PLUGGED_WIRELESS -> "inalambrico"
            0 -> null
            else -> "otro"
        }
        val ciclos = i.getIntExtra("android.os.extra.CYCLE_COUNT", -1)
        return mapOf(
            "nivel" to if (nivel >= 0 && escala > 0) nivel * 100 / escala else -1,
            "temperatura" to i.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) / 10.0,
            "salud" to salud,
            "estado" to estado,
            "conectado" to conectado,
            "voltaje" to i.getIntExtra(BatteryManager.EXTRA_VOLTAGE, 0),
            "tecnologia" to i.getStringExtra(BatteryManager.EXTRA_TECHNOLOGY),
            "ciclos" to if (ciclos >= 0) ciclos else null,
        )
    }

    /** Datos del hardware para el mantenimiento completo (solo lectura). */
    private fun hardware(): Map<String, Any?> {
        val nucleos = Runtime.getRuntime().availableProcessors()
        val frecuencias = (0 until nucleos).mapNotNull { i ->
            try {
                java.io.File("/sys/devices/system/cpu/cpu$i/cpufreq/cpuinfo_max_freq").readText().trim().toLong() / 1000
            } catch (e: Exception) {
                null
            }
        }
        val chip = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            "${Build.SOC_MANUFACTURER} ${Build.SOC_MODEL}".trim()
        } else {
            Build.HARDWARE
        }
        val sensores = try {
            val sm = ctx.getSystemService(Context.SENSOR_SERVICE) as android.hardware.SensorManager
            sm.getSensorList(android.hardware.Sensor.TYPE_ALL).map { it.name }.distinct()
        } catch (e: Exception) {
            emptyList()
        }
        val dm = ctx.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
        val pantalla = dm.getDisplay(Display.DEFAULT_DISPLAY)
        val refresco = pantalla?.refreshRate?.toDouble() ?: 0.0
        val refrescoMax = pantalla?.supportedModes?.maxOfOrNull { it.refreshRate.toDouble() } ?: refresco
        return mapOf(
            "nucleos" to nucleos,
            "frecuenciasMhz" to frecuencias,
            "chip" to chip,
            "kernel" to (System.getProperty("os.version") ?: ""),
            "sensores" to sensores,
            "refrescoHz" to refresco,
            "refrescoMaxHz" to refrescoMax,
            "abis" to Build.SUPPORTED_ABIS.toList(),
        )
    }

    @Suppress("DEPRECATION") // getRealMetrics sigue siendo la forma más simple de leer la resolución
    private fun info(): Map<String, Any> {
        val dm = ctx.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
        val metricas = DisplayMetrics()
        dm.getDisplay(Display.DEFAULT_DISPLAY)?.getRealMetrics(metricas)
        return mapOf(
            "fabricante" to Build.MANUFACTURER.replaceFirstChar { it.uppercase() },
            "modelo" to Build.MODEL,
            "android" to Build.VERSION.RELEASE,
            "sdk" to Build.VERSION.SDK_INT,
            "abi" to (Build.SUPPORTED_ABIS.firstOrNull() ?: ""),
            "pantalla" to "${metricas.widthPixels} × ${metricas.heightPixels}",
        )
    }
}
