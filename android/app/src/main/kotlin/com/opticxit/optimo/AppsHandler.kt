package com.opticxit.optimo

import android.app.AppOpsManager
import android.app.usage.StorageStatsManager
import android.app.usage.UsageStats
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.Process
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

/**
 * Tiempo de pantalla (UsageStatsManager) y tamaño (StorageStatsManager) de cada app.
 * Requiere que el usuario active "Acceso a datos de uso" en Ajustes (PACKAGE_USAGE_STATS).
 *
 * La lista de apps sale de las que tienen ícono en el lanzador (<queries> con
 * MAIN/LAUNCHER en el manifiesto), sin QUERY_ALL_PACKAGES. Optimo nunca desinstala ni
 * cierra apps: solo abre la página de información de la app en Ajustes.
 */
class AppsHandler(private val ctx: Context) : MethodChannel.MethodCallHandler {

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "tieneAccesoUso" -> result.success(tieneAccesoUso())
                "uso" -> result.success(uso((call.argument<Number>("desde") ?: 0).toLong()))
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("apps", e.message, null)
        }
    }

    @Suppress("DEPRECATION") // checkOpNoThrow solo en Android 9 o anterior
    private fun tieneAccesoUso(): Boolean {
        val ops = ctx.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val modo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), ctx.packageName)
        } else {
            ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), ctx.packageName)
        }
        return if (modo == AppOpsManager.MODE_DEFAULT) {
            ctx.checkCallingOrSelfPermission(android.Manifest.permission.PACKAGE_USAGE_STATS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            modo == AppOpsManager.MODE_ALLOWED
        }
    }

    @Suppress("DEPRECATION") // queryIntentActivities(Intent, Int) sigue funcionando en todas las versiones
    private fun uso(desde: Long): List<Map<String, Any?>> {
        if (!tieneAccesoUso()) return emptyList()
        val ahora = System.currentTimeMillis()
        val usm = ctx.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val estadisticas: Map<String, UsageStats> = usm.queryAndAggregateUsageStats(desde, ahora) ?: emptyMap()
        val pm = ctx.packageManager
        val lanzador = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val conIcono = pm.queryIntentActivities(lanzador, 0).map { it.activityInfo.packageName }.toSet()
        val paquetes = conIcono + estadisticas.filterValues { it.totalTimeInForeground > 0 }.keys

        val out = mutableListOf<Map<String, Any?>>()
        for (p in paquetes) {
            val ai: ApplicationInfo = try {
                pm.getApplicationInfo(p, 0)
            } catch (e: PackageManager.NameNotFoundException) {
                continue // no visible para Optimo (sin QUERY_ALL_PACKAGES)
            }
            val est = estadisticas[p]
            val fila = mutableMapOf<String, Any?>(
                "paquete" to p,
                "nombre" to pm.getApplicationLabel(ai).toString(),
                "tiempo" to (est?.totalTimeInForeground ?: 0L),
                "ultimoUso" to (est?.lastTimeUsed ?: 0L),
                "icono" to icono(pm.getApplicationIcon(ai)),
                "sistema" to ((ai.flags and ApplicationInfo.FLAG_SYSTEM) != 0),
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                try {
                    val ssm = ctx.getSystemService(StorageStatsManager::class.java)
                    val s = ssm.queryStatsForPackage(ai.storageUuid, p, Process.myUserHandle())
                    fila["bytesApp"] = s.appBytes
                    fila["bytesDatos"] = s.dataBytes
                    fila["bytesCache"] = s.cacheBytes
                } catch (e: Exception) {
                    // sin tamaño para esta app
                }
            }
            out += fila
        }
        return out
    }

    private fun icono(d: Drawable): ByteArray? = try {
        val lado = 96
        val bmp = Bitmap.createBitmap(lado, lado, Bitmap.Config.ARGB_8888)
        val lienzo = Canvas(bmp)
        d.setBounds(0, 0, lado, lado)
        d.draw(lienzo)
        val salida = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.PNG, 100, salida)
        salida.toByteArray()
    } catch (e: Exception) {
        null
    }
}
