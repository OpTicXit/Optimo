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
            "borrarCaches" -> ejecutar("borrarCaches", result)
            "ejecutar" -> ejecutar(call.argument<String>("comando") ?: "", result)
            "leerAjustes" -> leerAjustes(call.argument<List<String>>("claves") ?: emptyList(), result)
            "escribirAjuste" -> escribirAjuste(call.argument<String>("clave") ?: "", call.argument<String>("valor"), result)
            "modoJuego" -> modoJuego(call.argument<String>("paquete") ?: "", call.argument<String>("modo") ?: "", result)
            "listasPaquetes" -> listasPaquetes(result)
            "accionPaquete" -> accionPaquete(call.argument<String>("accion") ?: "", call.argument<String>("paquete") ?: "", result)
            "segundoPlano" -> segundoPlano(call.argument<List<String>>("paquetes") ?: emptyList(), result)
            "leerNoMolestar" -> result.success(leerNoMolestar())
            "noMolestar" -> noMolestar(call.argument<String>("modo") ?: "", result)
            "leerResolucion" -> leerResolucion(result)
            "fijarResolucion" -> fijarResolucion(call.argument<String>("tamano") ?: "", call.argument<String>("densidad") ?: "", result)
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

    /**
     * Lista cerrada de comandos que Optimo puede ejecutar con Shizuku. No se acepta ningún
     * comando que venga de afuera: solo estos nombres.
     */
    private fun comandos(nombre: String): List<Array<String>>? {
        val animaciones = listOf("animator_duration_scale", "transition_animation_scale", "window_animation_scale")
        return when (nombre) {
            // Borra la caché de todas las apps (no borra datos ni sesiones).
            "borrarCaches" -> listOf(arrayOf("pm", "trim-caches", "999G"))
            // Cierra los procesos en segundo plano que Android puede cerrar sin riesgo.
            "cerrarSegundoPlano" -> listOf(arrayOf("am", "kill-all"))
            // Compila las apps con ART, lo mismo que Android hace de noche mientras carga.
            "optimizarApps" -> listOf(arrayOf("cmd", "package", "bg-dexopt-job"))
            "animaciones05" -> animaciones.map { arrayOf("settings", "put", "global", it, "0.5") }
            "animaciones1" -> animaciones.map { arrayOf("settings", "put", "global", it, "1.0") }
            // Activa el modo avanzado sin computadora.
            "concederAjustes" -> listOf(
                arrayOf("pm", "grant", ctx.packageName, "android.permission.WRITE_SECURE_SETTINGS"),
            )
            else -> null
        }
    }

    private fun ejecutar(nombre: String, result: MethodChannel.Result) {
        val lista = comandos(nombre)
        if (lista == null) {
            result.error("comando", "Comando no permitido: $nombre", null)
            return
        }
        if (!permitido()) {
            result.success(mapOf("ok" to false, "ms" to 0L))
            return
        }
        Thread {
            val inicio = System.currentTimeMillis()
            val ok = lista.all { correr(it) }
            val ms = System.currentTimeMillis() - inicio
            android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(mapOf("ok" to ok, "ms" to ms)) }
        }.start()
    }

    // --- ajustes del sistema (perfiles) ---

    /** Valores permitidos por ajuste. null = cualquier número dentro del rango del refresco. */
    private val permitidos: Map<String, Set<String>?> = mapOf(
        "global:animator_duration_scale" to setOf("0", "0.5", "1", "1.0", "0.0"),
        "global:transition_animation_scale" to setOf("0", "0.5", "1", "1.0", "0.0"),
        "global:window_animation_scale" to setOf("0", "0.5", "1", "1.0", "0.0"),
        "global:mobile_data_always_on" to setOf("0", "1"),
        "global:private_dns_mode" to setOf("off", "opportunistic", "hostname"),
        "global:private_dns_specifier" to setOf("one.one.one.one", "dns.google", "dns.adguard-dns.com", "dns.quad9.net"),
        "global:low_power" to setOf("0", "1"),
        // guía de opciones de desarrollador
        "global:wifi_scan_throttle_enabled" to setOf("0", "1"),
        "global:tether_offload_disabled" to setOf("0", "1"),
        "global:adaptive_battery_management_enabled" to setOf("0", "1"),
        "system:show_touches" to setOf("0", "1"),
        "system:pointer_location" to setOf("0", "1"),
        // retraso de mantener presionado (Accesibilidad): corto, medio, largo
        "secure:long_press_timeout" to setOf("400", "1000", "1500"),
        "system:peak_refresh_rate" to null,
        "system:min_refresh_rate" to null,
    )

    private fun valido(clave: String, valor: String?): Boolean {
        if (!permitidos.containsKey(clave)) return false
        if (valor == null) return true // restaurar a "sin valor" (settings delete)
        val lista = permitidos[clave]
        if (lista != null) return valor in lista
        val n = valor.toFloatOrNull() ?: return false
        return n in 0f..240f
    }

    private fun leerAjustes(claves: List<String>, result: MethodChannel.Result) {
        if (!permitido() || claves.any { !permitidos.containsKey(it) }) {
            result.success(null)
            return
        }
        Thread {
            val valores = claves.associateWith { clave ->
                val (ns, k) = clave.split(":", limit = 2)
                correrSalida(arrayOf("settings", "get", ns, k))?.trim()?.takeIf { it.isNotEmpty() && it != "null" }
            }
            android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(valores) }
        }.start()
    }

    private fun escribirAjuste(clave: String, valor: String?, result: MethodChannel.Result) {
        if (!permitido() || !valido(clave, valor)) {
            result.success(false)
            return
        }
        val (ns, k) = clave.split(":", limit = 2)
        val comando = if (valor == null) arrayOf("settings", "delete", ns, k) else arrayOf("settings", "put", ns, k, valor)
        Thread {
            val ok = correr(comando)
            android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(ok) }
        }.start()
    }

    /** Modo de juego de Android 12+ (Game Mode API). El juego y el fabricante deciden cuánto se nota. */
    private fun modoJuego(paquete: String, modo: String, result: MethodChannel.Result) {
        val paqueteOk = Regex("^[A-Za-z0-9_]+(\\.[A-Za-z0-9_]+)+$").matches(paquete)
        if (!permitido() || !paqueteOk || modo !in setOf("performance", "standard", "battery") ||
            android.os.Build.VERSION.SDK_INT < android.os.Build.VERSION_CODES.S
        ) {
            result.success(false)
            return
        }
        Thread {
            val ok = correr(arrayOf("cmd", "game", "mode", modo, paquete))
            android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(ok) }
        }.start()
    }

    // --- debloat, segundo plano y compilación ---

    /** Apps preinstaladas que se pueden desactivar o quitar. Igual que appsPreinstaladas en debloat.dart. */
    private val desactivables = setOf(
        "com.facebook.appmanager", "com.facebook.services", "com.facebook.system", "com.facebook.katana",
        "com.microsoft.skydrive", "com.microsoft.office.officehubrow", "com.linkedin.android",
        "com.netflix.partner.activation", "com.netflix.mediaclient", "com.amazon.mShop.android.shopping",
        "com.amazon.appmanager", "com.spotify.music", "com.booking", "com.zhiliaoapp.musically",
        "com.google.android.apps.tachyon", "com.google.android.videos", "com.google.android.apps.youtube.music",
        "com.google.android.apps.magazines", "com.google.android.apps.podcasts", "com.google.android.apps.subscriptions.red",
        "com.google.android.keep", "com.google.android.apps.docs",
        "com.samsung.android.bixby.agent", "com.samsung.android.app.spage", "com.samsung.android.visionintelligence",
        "com.samsung.android.bixbyvision.framework", "com.samsung.android.arzone", "com.samsung.android.aremoji",
        "com.samsung.android.app.tips", "com.samsung.android.tvplus", "com.samsung.android.voc",
        "com.samsung.android.kidsinstaller",
        "com.miui.analytics", "com.miui.msa.global", "com.miui.videoplayer", "com.miui.player", "com.mi.globalbrowser",
        "com.xiaomi.glgm", "com.xiaomi.mipicks", "com.facemoji.lite.xiaomi",
    )

    private val formatoPaquete = Regex("^[A-Za-z0-9_]+(\\.[A-Za-z0-9_]+)+$")

    /** Salida cruda de `pm list packages`: activas, desactivadas, todas (con las quitadas) y las instaladas por el usuario. */
    private fun listasPaquetes(result: MethodChannel.Result) {
        if (!permitido()) {
            result.success(null)
            return
        }
        Thread {
            val r = mapOf(
                "activas" to correrSalida(arrayOf("pm", "list", "packages", "-e")),
                "desactivadas" to correrSalida(arrayOf("pm", "list", "packages", "-d")),
                "todas" to correrSalida(arrayOf("pm", "list", "packages", "-u")),
                "usuario" to correrSalida(arrayOf("pm", "list", "packages", "-3")),
            )
            android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(r) }
        }.start()
    }

    /** true si el paquete está instalado por el usuario (no es del sistema). */
    private fun deUsuario(paquete: String): Boolean =
        correrSalida(arrayOf("pm", "list", "packages", "-3"))?.lines()?.any { it.trim() == "package:$paquete" } == true

    private fun accionPaquete(accion: String, paquete: String, result: MethodChannel.Result) {
        if (!permitido() || !formatoPaquete.matches(paquete) || paquete == ctx.packageName) {
            result.success(false)
            return
        }
        Thread {
            val comando: Array<String>? = when (accion) {
                // debloat: solo apps de la lista
                "desactivar" -> if (paquete in desactivables) arrayOf("pm", "disable-user", "--user", "0", paquete) else null
                "activar" -> if (paquete in desactivables) arrayOf("pm", "enable", "--user", "0", paquete) else null
                // solo apps del sistema: en una app normal "uninstall --user 0" la borra del todo y no se podría restaurar
                "quitar" -> if (paquete in desactivables && !deUsuario(paquete)) arrayOf("pm", "uninstall", "-k", "--user", "0", paquete) else null
                "restaurar" -> if (paquete in desactivables) arrayOf("cmd", "package", "install-existing", "--user", "0", paquete) else null
                // segundo plano y compilación: solo apps instaladas por el usuario
                "restringir" -> if (deUsuario(paquete)) arrayOf("cmd", "appops", "set", paquete, "RUN_ANY_IN_BACKGROUND", "ignore") else null
                "permitir" -> if (deUsuario(paquete)) arrayOf("cmd", "appops", "set", paquete, "RUN_ANY_IN_BACKGROUND", "allow") else null
                "compilarMaximo" -> if (deUsuario(paquete)) arrayOf("cmd", "package", "compile", "-m", "speed", "-f", paquete) else null
                "compilarNormal" -> if (deUsuario(paquete)) arrayOf("cmd", "package", "compile", "-m", "speed-profile", "-f", paquete) else null
                else -> null
            }
            val salida = comando?.let { correrSalida(it) }
            // pm y cmd a veces terminan con código 0 aunque fallen: se revisa el texto
            val ok = salida != null && !salida.contains("Failure") && !salida.contains("Exception") && !salida.contains("Error")
            android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(ok) }
        }.start()
    }

    /** Qué apps tienen el segundo plano restringido (RUN_ANY_IN_BACKGROUND = ignore). */
    private fun segundoPlano(paquetes: List<String>, result: MethodChannel.Result) {
        if (!permitido() || paquetes.any { !formatoPaquete.matches(it) }) {
            result.success(null)
            return
        }
        Thread {
            val r = paquetes.take(300).associateWith { p ->
                correrSalida(arrayOf("cmd", "appops", "get", p, "RUN_ANY_IN_BACKGROUND"))?.contains("ignore") == true
            }
            android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(r) }
        }.start()
    }

    // --- lanzador de juegos: No molestar y resolución ---

    /** Settings.Global.zen_mode: 0 apagado, 1 prioridad, 2 silencio total, 3 solo alarmas. No necesita Shizuku. */
    private fun leerNoMolestar(): String? = try {
        android.provider.Settings.Global.getInt(ctx.contentResolver, "zen_mode").toString()
    } catch (e: Throwable) {
        null
    }

    private fun noMolestar(modo: String, result: MethodChannel.Result) {
        if (!permitido() || modo !in setOf("priority", "alarms", "none", "off")) {
            result.success(false)
            return
        }
        Thread {
            val salida = correrSalida(arrayOf("cmd", "notification", "set_dnd", modo))
            val ok = salida != null && !salida.contains("Exception") && !salida.contains("Unknown")
            android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(ok) }
        }.start()
    }

    /** Salida cruda de `wm size` y `wm density`. */
    private fun leerResolucion(result: MethodChannel.Result) {
        if (!permitido()) {
            result.success(null)
            return
        }
        Thread {
            val r = mapOf("tamano" to correrSalida(arrayOf("wm", "size")), "densidad" to correrSalida(arrayOf("wm", "density")))
            android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(r) }
        }.start()
    }

    private val formatoTamano = Regex("^(\\d{3,4})x(\\d{3,4})$")

    /**
     * Cambia la resolución con `wm size` / `wm density`. Solo acepta "reset" o valores razonables:
     * nunca menos del 60 % de la pantalla física, para que todo siga siendo usable.
     */
    private fun fijarResolucion(tamano: String, densidad: String, result: MethodChannel.Result) {
        if (!permitido()) {
            result.success(false)
            return
        }
        Thread {
            val fisico = correrSalida(arrayOf("wm", "size"))?.let { Regex("Physical size:\\s*(\\d+)x(\\d+)").find(it) }
            val fw = fisico?.groupValues?.get(1)?.toIntOrNull()
            val fh = fisico?.groupValues?.get(2)?.toIntOrNull()
            val m = formatoTamano.find(tamano)
            val tamanoOk = tamano == "reset" || (m != null && fw != null && fh != null &&
                m.groupValues[1].toInt() in 320..4000 && m.groupValues[2].toInt() in 320..4000 &&
                m.groupValues[1].toInt() >= fw * 0.6 && m.groupValues[2].toInt() >= fh * 0.6)
            val d = densidad.toIntOrNull()
            val densidadOk = densidad == "reset" || (d != null && d in 120..800)
            val ok = tamanoOk && densidadOk &&
                correrSalida(arrayOf("wm", "size", tamano)) != null &&
                correrSalida(arrayOf("wm", "density", densidad)) != null
            android.os.Handler(android.os.Looper.getMainLooper()).post { result.success(ok) }
        }.start()
    }

    private fun correrSalida(comando: Array<String>): String? = try {
        val metodo = Shizuku::class.java.getDeclaredMethod(
            "newProcess",
            Array<String>::class.java,
            Array<String>::class.java,
            String::class.java,
        )
        metodo.isAccessible = true
        val proceso = metodo.invoke(null, comando, null, null) as Process
        val salida = proceso.inputStream.use { it.readBytes().toString(Charsets.UTF_8) }
        if (proceso.waitFor() == 0) salida else null
    } catch (e: Throwable) {
        null
    }

    private fun correr(comando: Array<String>): Boolean = try {
        // Shizuku 13 no expone newProcess públicamente; se llama por reflexión (método estable).
        val metodo = Shizuku::class.java.getDeclaredMethod(
            "newProcess",
            Array<String>::class.java,
            Array<String>::class.java,
            String::class.java,
        )
        metodo.isAccessible = true
        val proceso = metodo.invoke(null, comando, null, null) as Process
        proceso.inputStream.use { it.readBytes() } // vaciar la salida para que el proceso no se bloquee
        proceso.waitFor() == 0
    } catch (e: Throwable) {
        false
    }

    companion object {
        const val PAQUETE_SHIZUKU = "moe.shizuku.privileged.api"
        private const val PETICION = 7302
    }
}
