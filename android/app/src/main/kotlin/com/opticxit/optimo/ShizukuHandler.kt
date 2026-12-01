package com.opticxit.optimo

import android.content.Context
import android.content.pm.PackageManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import rikka.shizuku.Shizuku

/**
 * Integración opcional con Shizuku (https://shizuku.rikka.app): una app gratuita que da a otras
 * apps los mismos permisos que ADB, sin root.
 *
 * Optimo solo la usa para un comando: `pm trim-caches 999G`, que le pide a Android borrar la
 * caché de todas las apps (lo mismo que se puede hacer desde una PC con ADB). Las apps no
 * pierden datos ni sesiones; la caché se vuelve a crear con el uso.
 */
class ShizukuHandler(private val ctx: Context) : MethodChannel.MethodCallHandler {
    private var pendiente: MethodChannel.Result? = null

    private val oyente = Shizuku.OnRequestPermissionResultListener { codigo, resultado ->
        if (codigo == PETICION) {
            pendiente?.success(resultado == PackageManager.PERMISSION_GRANTED)
            pendiente = null
        }
    }

    init {
        Shizuku.addRequestPermissionResultListener(oyente)
    }

    fun liberar() {
        Shizuku.removeRequestPermissionResultListener(oyente)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "estado" -> result.success(estado())
            "pedirPermiso" -> pedirPermiso(result)
            "borrarCaches" -> borrarCaches(result)
            else -> result.notImplemented()
        }
    }

    private fun instalado(): Boolean = try {
        ctx.packageManager.getPackageInfo(PAQUETE_SHIZUKU, 0)
        true
    } catch (e: PackageManager.NameNotFoundException) {
        false
    }

    private fun activo(): Boolean = try {
        Shizuku.pingBinder() && !Shizuku.isPreV11()
    } catch (e: Throwable) {
        false
    }

    private fun permitido(): Boolean = try {
        activo() && Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
    } catch (e: Throwable) {
        false
    }

    private fun estado(): Map<String, Boolean> =
        mapOf("instalado" to instalado(), "activo" to activo(), "permitido" to permitido())

    private fun pedirPermiso(result: MethodChannel.Result) {
        if (!activo()) {
            result.success(false)
            return
        }
        if (permitido()) {
            result.success(true)
            return
        }
        if (pendiente != null) {
            result.error("ocupado", "Ya hay una solicitud en curso", null)
            return
        }
        pendiente = result
        try {
            Shizuku.requestPermission(PETICION)
        } catch (e: Throwable) {
            pendiente = null
            result.error("shizuku", e.message, null)
        }
    }

    private fun borrarCaches(result: MethodChannel.Result) {
        if (!permitido()) {
            result.success(false)
            return
        }
        Thread {
            val ok = try {
                // Shizuku 13 no expone newProcess públicamente; se llama por reflexión (método estable).
                val metodo = Shizuku::class.java.getDeclaredMethod(
                    "newProcess",
                    Array<String>::class.java,
                    Array<String>::class.java,
                    String::class.java,
                )
                metodo.isAccessible = true
                val proceso = metodo.invoke(null, arrayOf("pm", "trim-caches", "999G"), null, null) as Process
                proceso.waitFor() == 0
            } catch (e: Throwable) {
                false
            }
            android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(ok) }
        }.start()
    }

    companion object {
        const val PAQUETE_SHIZUKU = "moe.shizuku.privileged.api"
        private const val PETICION = 7302
    }
}
