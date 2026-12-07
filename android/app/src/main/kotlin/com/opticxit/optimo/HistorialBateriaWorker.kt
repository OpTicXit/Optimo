package com.opticxit.optimo

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.io.File
import java.util.concurrent.TimeUnit

/**
 * Historial de batería (opcional, lo activa el usuario): cada 15 minutos guarda nivel, temperatura
 * y si está cargando en un archivo dentro de la app. Nada sale del teléfono. Se guardan 7 días.
 * Android puede retrasar las lecturas cuando el teléfono está en reposo profundo.
 */
class HistorialBateriaWorker(ctx: Context, params: WorkerParameters) : Worker(ctx, params) {

    override fun doWork(): Result {
        val i = applicationContext.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)) ?: return Result.success()
        val nivel = i.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val escala = i.getIntExtra(BatteryManager.EXTRA_SCALE, 100)
        if (nivel < 0 || escala <= 0) return Result.success()
        val temp = i.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0)
        val estado = i.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        val cargando = estado == BatteryManager.BATTERY_STATUS_CHARGING || estado == BatteryManager.BATTERY_STATUS_FULL
        val ahora = System.currentTimeMillis()
        val linea = "$ahora,${nivel * 100 / escala},$temp,${if (cargando) 1 else 0}"
        synchronized(BLOQUEO) {
            val f = archivo(applicationContext)
            val limite = ahora - TimeUnit.DAYS.toMillis(DIAS)
            val previas = if (f.exists()) f.readLines().filter { (it.substringBefore(',').toLongOrNull() ?: 0L) >= limite } else emptyList()
            f.writeText((previas + linea).joinToString("\n", postfix = "\n"))
        }
        return Result.success()
    }

    companion object {
        private const val NOMBRE = "historial_bateria"
        private const val DIAS = 7L
        private val BLOQUEO = Any()

        private fun archivo(ctx: Context) = File(ctx.filesDir, "historial_bateria.csv")

        fun leer(ctx: Context): String = synchronized(BLOQUEO) {
            archivo(ctx).let { if (it.exists()) it.readText() else "" }
        }

        /** Al apagarlo también se borra lo guardado. */
        fun activar(ctx: Context, si: Boolean) {
            val wm = WorkManager.getInstance(ctx)
            if (si) {
                wm.enqueueUniquePeriodicWork(
                    NOMBRE,
                    ExistingPeriodicWorkPolicy.KEEP,
                    PeriodicWorkRequestBuilder<HistorialBateriaWorker>(15, TimeUnit.MINUTES).build(),
                )
            } else {
                wm.cancelUniqueWork(NOMBRE)
                synchronized(BLOQUEO) { archivo(ctx).delete() }
            }
        }
    }
}
