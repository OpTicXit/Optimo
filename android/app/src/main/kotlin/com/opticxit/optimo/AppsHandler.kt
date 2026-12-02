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
import java.util.concurrent.Callable
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/**
 * Tiempo de pantalla (UsageStatsManager) y tamaño (StorageStatsManager) de cada app.
 * Requiere que el usuario active "Acceso a datos de uso" en Ajustes (PACKAGE_USAGE_STATS).
 *
 * La lista de apps sale de las que tienen ícono en el lanzador (<queries> con
 * MAIN/LAUNCHER en el manifiesto), sin QUERY_ALL_PACKAGES. Optimo nunca desinstala ni
 * cierra apps: solo abre la página de información de la app en Ajustes.
 */
class AppsHandler(private val ctx: Context) : MethodChannel.MethodCallHandler {
    /** Íconos ya dibujados (no cambian mientras la app está abierta). */
    private val iconos = ConcurrentHashMap<String, ByteArray>()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "tieneAccesoUso" -> result.success(tieneAccesoUso())
                "uso" -> result.success(uso((call.argument<Number>("desde") ?: 0).toLong()))
                "juegos" -> result.success(juegos())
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

        // Cada app se procesa en paralelo (íconos y tamaños son consultas independientes al sistema).
        val ssm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) ctx.getSystemService(StorageStatsManager::class.java) else null
        val hilos = Executors.newFixedThreadPool(Runtime.getRuntime().availableProcessors().coerceIn(2, 6))
        try {
            val tareas = paquetes.map { p ->
                hilos.submit(Callable<Map<String, Any?>?> {
                    val ai: ApplicationInfo = try {
                        pm.getApplicationInfo(p, 0)
                    } catch (e: PackageManager.NameNotFoundException) {
                        return@Callable null // no visible para Optimo (sin QUERY_ALL_PACKAGES)
                    }
                    val est = estadisticas[p]
                    val fila = mutableMapOf<String, Any?>(
                        "paquete" to p,
                        "nombre" to pm.getApplicationLabel(ai).toString(),
                        "tiempo" to (est?.totalTimeInForeground ?: 0L),
                        "ultimoUso" to (est?.lastTimeUsed ?: 0L),
                        "icono" to iconos.getOrPut(p) { icono(pm.getApplicationIcon(ai)) ?: ByteArray(0) }.takeIf { it.isNotEmpty() },
                        "sistema" to ((ai.flags and ApplicationInfo.FLAG_SYSTEM) != 0),
                    )
                    if (ssm != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        try {
                            val s = ssm.queryStatsForPackage(ai.storageUuid, p, Process.myUserHandle())
                            fila["bytesApp"] = s.appBytes
                            fila["bytesDatos"] = s.dataBytes
                            fila["bytesCache"] = s.cacheBytes
                        } catch (e: Exception) {
                            // sin tamaño para esta app
                        }
                    }
                    fila
                })
            }
            return tareas.mapNotNull { it.get() }
        } finally {
            hilos.shutdown()
        }
    }

    /** Juegos instalados (con ícono en el lanzador), para el modo de juego de Android 12+. */
    @Suppress("DEPRECATION") // FLAG_IS_GAME para juegos antiguos que no declaran categoría
    private fun juegos(): List<Map<String, Any?>> {
        val pm = ctx.packageManager
        val lanzador = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return pm.queryIntentActivities(lanzador, 0).map { it.activityInfo.applicationInfo }.distinctBy { it.packageName }
            .filter { ai ->
                (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && ai.category == ApplicationInfo.CATEGORY_GAME) ||
                    (ai.flags and ApplicationInfo.FLAG_IS_GAME) != 0
            }
            .map { ai ->
                mapOf(
                    "paquete" to ai.packageName,
                    "nombre" to pm.getApplicationLabel(ai).toString(),
                    "icono" to iconos.getOrPut(ai.packageName) { icono(pm.getApplicationIcon(ai)) ?: ByteArray(0) }.takeIf { it.isNotEmpty() },
                )
            }
            .sortedBy { (it["nombre"] as String).lowercase() }
    }

    private fun icono(d: Drawable): ByteArray? = try {
        val lado = 72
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
