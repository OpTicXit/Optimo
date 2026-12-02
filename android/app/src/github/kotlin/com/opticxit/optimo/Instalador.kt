package com.opticxit.optimo

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
import java.security.MessageDigest

/**
 * Variante "github": instala la actualización descargada.
 *
 * Antes de abrir el instalador comprueba que el APK sea de Optimo y esté firmado con la
 * misma clave que la app instalada; si no, Android lo rechazaría ("conflicto con un paquete
 * existente") y el usuario no sabría por qué.
 */
object Instalador {
    const val disponible = true

    /** "ok", "permiso" (falta permitir instalar apps desconocidas), "firma", "paquete" o "error". */
    fun instalar(activity: Activity, ruta: String): String {
        val archivo = File(ruta)
        if (!archivo.exists()) return "error"
        val pm = activity.packageManager
        if (!esMismaApp(activity, archivo)) return "paquete"
        if (!mismaFirma(activity, archivo)) return "firma"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !pm.canRequestPackageInstalls()) {
            activity.startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${activity.packageName}")),
            )
            return "permiso"
        }
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.actualizaciones", archivo)
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        activity.startActivity(intent)
        return "ok"
    }

    private fun esMismaApp(activity: Activity, apk: File): Boolean {
        val info = activity.packageManager.getPackageArchiveInfo(apk.path, 0) ?: return false
        return info.packageName == activity.packageName
    }

    @Suppress("DEPRECATION") // GET_SIGNATURES solo en Android 8 o anterior
    private fun huellas(activity: Activity, apk: File?): Set<String> {
        val pm = activity.packageManager
        val firmas = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val info = if (apk == null) {
                pm.getPackageInfo(activity.packageName, PackageManager.GET_SIGNING_CERTIFICATES)
            } else {
                pm.getPackageArchiveInfo(apk.path, PackageManager.GET_SIGNING_CERTIFICATES)
            }
            val si = info?.signingInfo ?: return emptySet()
            if (si.hasMultipleSigners()) si.apkContentsSigners else si.signingCertificateHistory
        } else {
            val info = if (apk == null) {
                pm.getPackageInfo(activity.packageName, PackageManager.GET_SIGNATURES)
            } else {
                pm.getPackageArchiveInfo(apk.path, PackageManager.GET_SIGNATURES)
            }
            info?.signatures
        } ?: return emptySet()
        return firmas.map { f ->
            MessageDigest.getInstance("SHA-256").digest(f.toByteArray()).joinToString("") { "%02x".format(it) }
        }.toSet()
    }

    private fun mismaFirma(activity: Activity, apk: File): Boolean {
        val instalada = huellas(activity, null)
        val nueva = huellas(activity, apk)
        return instalada.isNotEmpty() && nueva.isNotEmpty() && instalada.intersect(nueva).isNotEmpty()
    }
}
