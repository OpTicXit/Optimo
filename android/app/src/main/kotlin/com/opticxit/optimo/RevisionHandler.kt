package com.opticxit.optimo

import android.Manifest
import android.app.WallpaperManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Lecturas para la "Revisión del teléfono" y el único cambio que Optimo puede aplicar:
 * la velocidad de las animaciones del sistema.
 *
 * Escribir esos tres valores de Settings.Global requiere WRITE_SECURE_SETTINGS, que una
 * app normal no puede obtener: el usuario lo concede desde una PC con
 *   adb shell pm grant com.opticxit.optimo android.permission.WRITE_SECURE_SETTINGS
 * Sin ese permiso, Optimo solo lee los valores y guía al usuario a Opciones de desarrollador.
 */
class RevisionHandler(private val ctx: Context) : MethodChannel.MethodCallHandler {
    private val claves = listOf(
        Settings.Global.ANIMATOR_DURATION_SCALE,
        Settings.Global.TRANSITION_ANIMATION_SCALE,
        Settings.Global.WINDOW_ANIMATION_SCALE,
    )

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "estado" -> result.success(estado())
                "fijarAnimaciones" -> result.success(fijarAnimaciones((call.argument<Number>("escala") ?: 1.0).toFloat()))
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("revision", e.message, null)
        }
    }

    private fun puedeEscribir(): Boolean =
        ctx.checkSelfPermission(Manifest.permission.WRITE_SECURE_SETTINGS) == PackageManager.PERMISSION_GRANTED

    private fun estado(): Map<String, Any?> {
        val cr = ctx.contentResolver
        val pm = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
        val termico = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) pm.currentThermalStatus else -1
        val fondoAnimado = try {
            WallpaperManager.getInstance(ctx).wallpaperInfo != null
        } catch (e: Exception) {
            false
        }
        return mapOf(
            "animaciones" to claves.map { Settings.Global.getFloat(cr, it, 1f).toDouble() },
            "ahorroBateria" to pm.isPowerSaveMode,
            "termico" to termico,
            "fondoAnimado" to fondoAnimado,
            "parche" to Build.VERSION.SECURITY_PATCH,
            "encendidoMs" to SystemClock.elapsedRealtime(),
            "desarrollador" to (Settings.Global.getInt(cr, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0) == 1),
            "puedeEscribir" to puedeEscribir(),
        )
    }

    /** Aplica la misma escala a las tres animaciones. Devuelve false si falta el permiso. */
    private fun fijarAnimaciones(escala: Float): Boolean {
        if (!puedeEscribir()) return false
        val valor = escala.coerceIn(0f, 1f)
        return claves.all { Settings.Global.putFloat(ctx.contentResolver, it, valor) }
    }
}
