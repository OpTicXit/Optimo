package com.opticxit.optimo

import android.app.Activity

/**
 * Variante "play": no instala APK (Google Play no lo permite). Las actualizaciones llegan
 * por la actualización dentro de la app de Google Play.
 */
object Instalador {
    const val disponible = false

    @Suppress("UNUSED_PARAMETER")
    fun instalar(activity: Activity, ruta: String): String = "no_disponible"
}
