package com.opticxit.optimo

import android.app.Application
import android.content.Context
import androidx.work.Configuration
import java.io.File
import java.io.PrintWriter
import java.io.StringWriter

/**
 * - Si Optimo se cierra por un error, guarda el detalle en un archivo dentro de la app para
 *   mostrarlo la próxima vez (nada sale del teléfono si el usuario no lo comparte).
 * - WorkManager no arranca con la app: solo se inicia cuando se usa el historial de batería.
 */
class OptimoApp : Application(), Configuration.Provider {

    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(base)
        // Antes que los content providers, para atrapar también errores al arrancar.
        val anterior = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { hilo, error ->
            try {
                val texto = StringWriter().also { error.printStackTrace(PrintWriter(it)) }.toString()
                File(base.filesDir, ARCHIVO_ERROR).writeText(
                    "Optimo ${version(base)} · Android ${android.os.Build.VERSION.RELEASE} · " +
                        "${android.os.Build.MANUFACTURER} ${android.os.Build.MODEL}\nHilo: ${hilo.name}\n\n${texto.take(6000)}",
                )
            } catch (_: Throwable) {
            }
            anterior?.uncaughtException(hilo, error)
        }
    }

    override val workManagerConfiguration: Configuration
        get() = Configuration.Builder().build()

    private fun version(ctx: Context): String = try {
        ctx.packageManager.getPackageInfo(ctx.packageName, 0).versionName ?: "?"
    } catch (_: Throwable) {
        "?"
    }

    companion object {
        const val ARCHIVO_ERROR = "ultimo_error.txt"

        /** Devuelve el último error guardado y lo borra. */
        fun leerError(ctx: Context): String? = try {
            val f = File(ctx.filesDir, ARCHIVO_ERROR)
            if (f.exists()) f.readText().also { f.delete() } else null
        } catch (_: Throwable) {
            null
        }
    }
}
