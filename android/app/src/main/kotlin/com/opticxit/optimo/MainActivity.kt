package com.opticxit.optimo

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

/**
 * Registra los canales nativos de Optimo.
 *
 * - optimo/dispositivo: almacenamiento, RAM, batería e información del equipo.
 * - optimo/medios: consultas a MediaStore (en una cola en segundo plano; también se usa
 *   desde el isolate del análisis de duplicados).
 * - optimo/apps: uso de apps (UsageStatsManager) y tamaños (StorageStatsManager).
 * - optimo/acciones: todo lo que abre una pantalla del sistema (borrar, abrir, Ajustes).
 *
 * Optimo nunca borra nada sin el diálogo del sistema (Android 11+) o la confirmación
 * explícita del usuario dentro de la app (Android 7-10), y nunca desinstala apps.
 */
class MainActivity : FlutterActivity() {
    private var resultadoBorrado: MethodChannel.Result? = null
    private var resultadoDesinstalar: MethodChannel.Result? = null
    private var shizuku: ShizukuHandler? = null
    private var urisPendientes: List<String> = emptyList()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val mensajero = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(mensajero, "optimo/dispositivo")
            .setMethodCallHandler(DispositivoHandler(applicationContext))
        MethodChannel(mensajero, "optimo/medios", StandardMethodCodec.INSTANCE, mensajero.makeBackgroundTaskQueue())
            .setMethodCallHandler(MediosHandler(applicationContext))
        MethodChannel(mensajero, "optimo/apps", StandardMethodCodec.INSTANCE, mensajero.makeBackgroundTaskQueue())
            .setMethodCallHandler(AppsHandler(applicationContext))
        MethodChannel(mensajero, "optimo/revision", StandardMethodCodec.INSTANCE, mensajero.makeBackgroundTaskQueue())
            .setMethodCallHandler(RevisionHandler(applicationContext))
        shizuku = ShizukuHandler(applicationContext).also {
            MethodChannel(mensajero, "optimo/shizuku").setMethodCallHandler(it)
        }
        MethodChannel(mensajero, "optimo/acciones").setMethodCallHandler { call, result ->
            when (call.method) {
                "borrar" -> borrar(call.argument<List<String>>("uris") ?: emptyList(), result)
                "abrir" -> abrir(call.argument<String>("uri")!!, call.argument<String>("mime"), result)
                "abrirInfoApp" -> abrirInfoApp(call.argument<String>("paquete")!!, result)
                "abrirAccesoUso" -> abrirAccesoUso(result)
                "abrirAjuste" -> abrirAjuste(call.argument<String>("ajuste")!!, result)
                "pantallaEncendida" -> {
                    if (call.argument<Boolean>("si") == true) {
                        window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(true)
                }
                "desinstalar" -> desinstalar(call.argument<String>("paquete")!!, result)
                "abrirApp" -> abrirApp(call.argument<String>("paquete")!!, result)
                "instalarActualizacion" -> result.success(Instalador.instalar(this, call.argument<String>("ruta")!!))
                else -> result.notImplemented()
            }
        }
    }

    private fun borrar(uris: List<String>, result: MethodChannel.Result) {
        if (uris.isEmpty()) {
            result.success(emptyList<String>())
            return
        }
        if (resultadoBorrado != null) {
            result.error("ocupado", "Ya hay un borrado en curso", null)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            // Android 11+: el sistema muestra su propio diálogo y el usuario decide.
            try {
                val pendiente = MediaStore.createDeleteRequest(contentResolver, uris.map { Uri.parse(it) })
                resultadoBorrado = result
                urisPendientes = uris
                startIntentSenderForResult(pendiente.intentSender, PETICION_BORRAR, null, 0, 0, 0)
            } catch (e: Exception) {
                resultadoBorrado = null
                result.error("borrado", e.message, null)
            }
        } else {
            // Android 7-10: la app ya pidió confirmación. Se borra con WRITE_EXTERNAL_STORAGE
            // (requestLegacyExternalStorage en Android 10).
            Thread {
                val borrados = uris.filter { u ->
                    try {
                        contentResolver.delete(Uri.parse(u), null, null) > 0
                    } catch (e: Exception) {
                        false
                    }
                }
                runOnUiThread { result.success(borrados) }
            }.start()
        }
    }

    @Deprecated("Se mantiene por compatibilidad con FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == PETICION_DESINSTALAR) {
            val r = resultadoDesinstalar
            resultadoDesinstalar = null
            r?.success(resultCode == Activity.RESULT_OK)
            return
        }
        if (requestCode == PETICION_BORRAR) {
            val r = resultadoBorrado
            resultadoBorrado = null
            r?.success(if (resultCode == Activity.RESULT_OK) urisPendientes else emptyList<String>())
            urisPendientes = emptyList()
            return
        }
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun abrir(uri: String, mime: String?, result: MethodChannel.Result) {
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(Uri.parse(uri), mime ?: "*/*")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        try {
            startActivity(Intent.createChooser(intent, null))
            result.success(true)
        } catch (e: ActivityNotFoundException) {
            result.success(false)
        }
    }

    private fun abrirInfoApp(paquete: String, result: MethodChannel.Result) {
        try {
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", paquete, null)))
            result.success(true)
        } catch (e: ActivityNotFoundException) {
            result.success(false)
        }
    }

    private fun abrirAccesoUso(result: MethodChannel.Result) {
        val conPaquete = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS, Uri.fromParts("package", packageName, null))
        try {
            startActivity(conPaquete)
        } catch (e: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
            } catch (e2: ActivityNotFoundException) {
                result.success(false)
                return
            }
        }
        result.success(true)
    }

    /** Abre una pantalla de Ajustes del sistema; prueba alternativas si el fabricante no la tiene. */
    private fun abrirAjuste(ajuste: String, result: MethodChannel.Result) {
        val opciones = when (ajuste) {
            "desarrollador" -> listOf(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS, Settings.ACTION_DEVICE_INFO_SETTINGS)
            "accesibilidad" -> listOf(Settings.ACTION_ACCESSIBILITY_SETTINGS)
            "ahorroBateria" -> listOf(Settings.ACTION_BATTERY_SAVER_SETTINGS, Intent.ACTION_POWER_USAGE_SUMMARY)
            "almacenamiento" -> listOf(Settings.ACTION_INTERNAL_STORAGE_SETTINGS)
            "actualizacion" -> listOf("android.settings.SYSTEM_UPDATE_SETTINGS", Settings.ACTION_DEVICE_INFO_SETTINGS)
            "infoDispositivo" -> listOf(Settings.ACTION_DEVICE_INFO_SETTINGS)
            "fondo" -> listOf(Intent.ACTION_SET_WALLPAPER)
            "pantalla" -> listOf(Settings.ACTION_DISPLAY_SETTINGS)
            "usoBateria" -> listOf(Intent.ACTION_POWER_USAGE_SUMMARY, Settings.ACTION_BATTERY_SAVER_SETTINGS)
            "bluetooth" -> listOf(Settings.ACTION_BLUETOOTH_SETTINGS)
            else -> listOf(Settings.ACTION_SETTINGS)
        }
        for (accion in opciones + Settings.ACTION_SETTINGS) {
            try {
                val intent = Intent(accion)
                if (accion == Intent.ACTION_SET_WALLPAPER) {
                    startActivity(Intent.createChooser(intent, null))
                } else {
                    startActivity(intent)
                }
                result.success(true)
                return
            } catch (e: ActivityNotFoundException) {
                // siguiente alternativa
            }
        }
        result.success(false)
    }

    /**
     * Abre el diálogo de desinstalación del sistema para una app. El usuario confirma o cancela;
     * Optimo nunca desinstala por su cuenta. Devuelve true si la app se desinstaló.
     */
    @Suppress("DEPRECATION") // ACTION_DELETE con EXTRA_RETURN_RESULT sigue siendo la vía documentada
    private fun desinstalar(paquete: String, result: MethodChannel.Result) {
        if (resultadoDesinstalar != null) {
            result.error("ocupado", "Ya hay una desinstalación en curso", null)
            return
        }
        try {
            val intent = Intent(Intent.ACTION_DELETE, Uri.fromParts("package", paquete, null))
                .putExtra(Intent.EXTRA_RETURN_RESULT, true)
            resultadoDesinstalar = result
            startActivityForResult(intent, PETICION_DESINSTALAR)
        } catch (e: ActivityNotFoundException) {
            resultadoDesinstalar = null
            result.success(false)
        }
    }

    /** Abre otra app (por ejemplo, Shizuku) si está instalada. */
    private fun abrirApp(paquete: String, result: MethodChannel.Result) {
        val intent = packageManager.getLaunchIntentForPackage(paquete)
        if (intent == null) {
            result.success(false)
            return
        }
        startActivity(intent)
        result.success(true)
    }

    override fun onDestroy() {
        shizuku?.liberar()
        super.onDestroy()
    }

    companion object {
        private const val PETICION_DESINSTALAR = 4712
        private const val PETICION_BORRAR = 4711
    }
}
