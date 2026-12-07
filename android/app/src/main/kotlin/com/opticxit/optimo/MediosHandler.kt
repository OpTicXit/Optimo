package com.opticxit.optimo

import android.content.ContentUris
import android.content.Context
import android.database.Cursor
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.security.MessageDigest

/**
 * Consultas a MediaStore. Solo lee lo que los permisos de medios permiten
 * (READ_MEDIA_* en Android 13+, READ_EXTERNAL_STORAGE antes). No usa
 * MANAGE_EXTERNAL_STORAGE: en Android 11+ los documentos de otras apps no son visibles,
 * y la app lo indica como "parcial".
 *
 * Corre en una cola en segundo plano (ver MainActivity).
 */
class MediosHandler(private val ctx: Context) : MethodChannel.MethodCallHandler {
    private val cr = ctx.contentResolver

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "categorias" -> result.success(categorias())
                "archivosGrandes" -> result.success(
                    archivosGrandes(
                        (call.argument<Number>("minBytes") ?: 0).toLong(),
                        call.argument<Int>("limite") ?: 300,
                    ),
                )
                "capturas" -> result.success(capturas())
                "whatsapp" -> result.success(whatsapp())
                "videosAnteriores" -> result.success(videosAnteriores((call.argument<Number>("antesDe") ?: 0).toLong()))
                "imagenes" -> result.success(consultar(imagenesUri(), null, null, "imagen"))
                "miniatura" -> result.success(miniatura(call.argument<String>("uri")!!, call.argument<Int>("lado") ?: 256))
                "grises" -> result.success(
                    grises(call.argument<String>("uri")!!, call.argument<Int>("ancho")!!, call.argument<Int>("alto")!!),
                )
                "huella" -> result.success(huella(call.argument<String>("uri")!!))
                else -> result.notImplemented()
            }
        } catch (e: SecurityException) {
            result.error("permiso", e.message, null)
        } catch (e: Exception) {
            result.error("medios", e.message, null)
        }
    }

    // --- colecciones ---
    private val q = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q

    private fun imagenesUri(): Uri =
        if (q) MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL) else MediaStore.Images.Media.EXTERNAL_CONTENT_URI

    private fun videosUri(): Uri =
        if (q) MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL) else MediaStore.Video.Media.EXTERNAL_CONTENT_URI

    private fun audioUri(): Uri =
        if (q) MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL) else MediaStore.Audio.Media.EXTERNAL_CONTENT_URI

    private fun archivosUri(): Uri = MediaStore.Files.getContentUri("external")

    private fun uriDe(tipo: String, id: Long): Uri = ContentUris.withAppendedId(
        when (tipo) {
            "imagen" -> imagenesUri()
            "video" -> videosUri()
            "audio" -> audioUri()
            else -> archivosUri()
        },
        id,
    )

    private val mimesDocumento = listOf(
        "application/pdf", "application/msword", "application/vnd.ms-excel", "application/vnd.ms-powerpoint",
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "application/vnd.openxmlformats-officedocument.presentationml.presentation",
        "text/plain", "application/rtf", "application/epub+zip",
    )

    private fun tipoPorMediaType(mt: Int, mime: String?): String = when (mt) {
        MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE -> "imagen"
        MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO -> "video"
        MediaStore.Files.FileColumns.MEDIA_TYPE_AUDIO -> "audio"
        else -> if (mime != null && (mime in mimesDocumento || mime.startsWith("text/"))) "documento" else "otro"
    }

    /**
     * Lee filas de una colección. `tipoFijo` = null significa colección Files (el tipo sale
     * de media_type).
     */
    private fun consultar(
        coleccion: Uri,
        seleccion: String?,
        args: Array<String>?,
        tipoFijo: String?,
        orden: String? = null,
        limite: Int = Int.MAX_VALUE,
        // antes de filtro: las llamadas pasan el filtro como lambda final
        rutaComoCarpeta: Boolean = false,
        filtro: ((Map<String, Any?>) -> Boolean)? = null,
    ): List<Map<String, Any?>> {
        val proyeccion = mutableListOf(
            MediaStore.MediaColumns._ID,
            MediaStore.MediaColumns.DISPLAY_NAME,
            MediaStore.MediaColumns.SIZE,
            MediaStore.MediaColumns.DATE_ADDED,
            MediaStore.MediaColumns.MIME_TYPE,
        )
        val visual = tipoFijo == "imagen" || tipoFijo == "video" || tipoFijo == null
        if (visual) {
            proyeccion += listOf(MediaStore.MediaColumns.WIDTH, MediaStore.MediaColumns.HEIGHT, "datetaken")
        }
        if (tipoFijo == null) proyeccion += MediaStore.Files.FileColumns.MEDIA_TYPE
        if (tipoFijo == "imagen" || tipoFijo == "video") proyeccion += "bucket_display_name"
        val columnaRuta = if (q) MediaStore.MediaColumns.RELATIVE_PATH else MediaStore.MediaColumns.DATA
        if (rutaComoCarpeta) proyeccion += columnaRuta

        val out = mutableListOf<Map<String, Any?>>()
        cr.query(coleccion, proyeccion.toTypedArray(), seleccion, args, orden)?.use { c ->
            val iId = c.getColumnIndexOrThrow(MediaStore.MediaColumns._ID)
            val iNombre = c.getColumnIndexOrThrow(MediaStore.MediaColumns.DISPLAY_NAME)
            val iTam = c.getColumnIndexOrThrow(MediaStore.MediaColumns.SIZE)
            val iAgregado = c.getColumnIndexOrThrow(MediaStore.MediaColumns.DATE_ADDED)
            val iMime = c.getColumnIndexOrThrow(MediaStore.MediaColumns.MIME_TYPE)
            val iAncho = c.getColumnIndex(MediaStore.MediaColumns.WIDTH)
            val iAlto = c.getColumnIndex(MediaStore.MediaColumns.HEIGHT)
            val iTomada = c.getColumnIndex("datetaken")
            val iTipo = c.getColumnIndex(MediaStore.Files.FileColumns.MEDIA_TYPE)
            val iCarpeta = c.getColumnIndex("bucket_display_name")
            val iRuta = if (rutaComoCarpeta) c.getColumnIndex(columnaRuta) else -1
            while (c.moveToNext() && out.size < limite) {
                val id = c.getLong(iId)
                val mime = c.getStringOrNull(iMime)
                val tipo = tipoFijo ?: tipoPorMediaType(if (iTipo >= 0) c.getInt(iTipo) else 0, mime)
                val tomada = if (iTomada >= 0 && !c.isNull(iTomada)) c.getLong(iTomada) else 0L
                val fila = mapOf<String, Any?>(
                    "id" to id,
                    "uri" to uriDe(tipo, id).toString(),
                    "nombre" to c.getStringOrNull(iNombre),
                    "tamano" to c.getLong(iTam),
                    "fecha" to if (tomada > 0) tomada else c.getLong(iAgregado) * 1000L,
                    "tipo" to tipo,
                    "mime" to mime,
                    "ancho" to if (iAncho >= 0 && !c.isNull(iAncho)) c.getInt(iAncho) else null,
                    "alto" to if (iAlto >= 0 && !c.isNull(iAlto)) c.getInt(iAlto) else null,
                    "carpeta" to when {
                        // RELATIVE_PATH ya es la carpeta; DATA (Android 9 o anterior) incluye el nombre del archivo
                        iRuta >= 0 -> c.getStringOrNull(iRuta)?.let { if (q) it else it.substringBeforeLast('/') + "/" }
                        iCarpeta >= 0 -> c.getStringOrNull(iCarpeta)
                        else -> null
                    },
                )
                if (filtro == null || filtro(fila)) out += fila
            }
        }
        return out
    }

    private fun Cursor.getStringOrNull(i: Int): String? = if (i < 0 || isNull(i)) null else getString(i)

    /** Suma de tamaños y cantidad de una consulta (sin traer las filas a Dart). */
    private fun sumar(coleccion: Uri, seleccion: String?, args: Array<String>?): Pair<Long, Int> {
        var bytes = 0L
        var n = 0
        cr.query(coleccion, arrayOf(MediaStore.MediaColumns.SIZE), seleccion, args, null)?.use { c ->
            while (c.moveToNext()) {
                bytes += c.getLong(0)
                n++
            }
        }
        return bytes to n
    }

    @Suppress("DEPRECATION") // MediaColumns.DATA solo se usa en Android 9 o anterior
    private fun categorias(): List<Map<String, Any>> {
        val restringido = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
        fun fila(cat: String, par: Pair<Long, Int>, parcial: Boolean = false) =
            mapOf("categoria" to cat, "bytes" to par.first, "cantidad" to par.second, "parcial" to parcial)

        val marcas = mimesDocumento.joinToString(",") { "?" }
        val docs = sumar(
            archivosUri(),
            "${MediaStore.Files.FileColumns.MIME_TYPE} IN ($marcas)",
            mimesDocumento.toTypedArray(),
        )
        val descargas = if (q) {
            sumar(archivosUri(), "${MediaStore.MediaColumns.RELATIVE_PATH} LIKE ?", arrayOf("Download/%"))
        } else {
            sumar(archivosUri(), "${MediaStore.MediaColumns.DATA} LIKE ?", arrayOf("%/Download/%"))
        }
        return listOf(
            fila("fotos", sumar(imagenesUri(), null, null)),
            fila("videos", sumar(videosUri(), null, null)),
            fila("audio", sumar(audioUri(), null, null)),
            fila("documentos", docs, restringido),
            fila("descargas", descargas, restringido),
        )
    }

    private fun archivosGrandes(minBytes: Long, limite: Int): List<Map<String, Any?>> = consultar(
        archivosUri(),
        "${MediaStore.MediaColumns.SIZE} >= ?",
        arrayOf(minBytes.toString()),
        null,
        "${MediaStore.MediaColumns.SIZE} DESC",
        limite,
    ) { (it["tamano"] as Long) > 0L }

    @Suppress("DEPRECATION") // MediaColumns.DATA solo se usa en Android 9 o anterior
    private fun capturas(): List<Map<String, Any?>> {
        val (sel, args) = if (q) {
            "(${MediaStore.MediaColumns.RELATIVE_PATH} LIKE ? OR ${MediaStore.MediaColumns.RELATIVE_PATH} LIKE ? OR bucket_display_name LIKE ?)" to
                arrayOf("%Screenshot%", "%Captura%", "%Screenshot%")
        } else {
            "(${MediaStore.MediaColumns.DATA} LIKE ? OR ${MediaStore.MediaColumns.DATA} LIKE ? OR bucket_display_name LIKE ?)" to
                arrayOf("%Screenshot%", "%Captura%", "%Screenshot%")
        }
        return consultar(imagenesUri(), sel, args, "imagen", "${MediaStore.MediaColumns.DATE_ADDED} DESC")
    }

    /**
     * Archivos de WhatsApp y WhatsApp Business que Android deja ver a otras apps (fotos, videos,
     * audios). "carpeta" lleva la ruta para separar por tipo y lo enviado.
     */
    private fun whatsapp(): List<Map<String, Any?>> {
        val rutas = arrayOf(
            "Android/media/com.whatsapp/WhatsApp/Media/%",
            "Android/media/com.whatsapp.w4b/WhatsApp Business/Media/%",
            "WhatsApp/Media/%",
            "WhatsApp Business/Media/%",
        )
        val (sel, args) = if (q) {
            rutas.joinToString(" OR ", "(", ")") { "${MediaStore.MediaColumns.RELATIVE_PATH} LIKE ?" } to rutas
        } else {
            rutas.joinToString(" OR ", "(", ")") { "${MediaStore.MediaColumns.DATA} LIKE ?" } to
                rutas.map { "%/$it" }.toTypedArray()
        }
        return consultar(archivosUri(), "$sel AND ${MediaStore.MediaColumns.SIZE} > 0", args, null,
            "${MediaStore.MediaColumns.SIZE} DESC", rutaComoCarpeta = true)
    }

    private fun videosAnteriores(antesDeMs: Long): List<Map<String, Any?>> =
        consultar(videosUri(), null, null, "video", "${MediaStore.MediaColumns.DATE_ADDED} DESC") {
            (it["fecha"] as Long) < antesDeMs
        }

    // --- imágenes ---
    @Suppress("DEPRECATION") // miniaturas antiguas solo en Android 9 o anterior
    private fun bitmap(uri: String, lado: Int): Bitmap? {
        val u = Uri.parse(uri)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return try {
                cr.loadThumbnail(u, Size(lado, lado), null)
            } catch (e: Exception) {
                null
            }
        }
        val id = try {
            ContentUris.parseId(u)
        } catch (e: Exception) {
            return null
        }
        return when {
            uri.contains("/video/") ->
                MediaStore.Video.Thumbnails.getThumbnail(cr, id, MediaStore.Video.Thumbnails.MINI_KIND, null)
            uri.contains("/images/") -> MediaStore.Images.Thumbnails.getThumbnail(cr, id, MediaStore.Images.Thumbnails.MINI_KIND, null)
                ?: decodificarReducida(u, lado)
            else -> null
        }
    }

    private fun decodificarReducida(u: Uri, lado: Int): Bitmap? {
        val limites = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        cr.openInputStream(u)?.use { BitmapFactory.decodeStream(it, null, limites) }
        var muestra = 1
        while (limites.outWidth / (muestra * 2) >= lado && limites.outHeight / (muestra * 2) >= lado) muestra *= 2
        val opciones = BitmapFactory.Options().apply { inSampleSize = muestra }
        return cr.openInputStream(u)?.use { BitmapFactory.decodeStream(it, null, opciones) }
    }

    private fun miniatura(uri: String, lado: Int): ByteArray? {
        val b = bitmap(uri, lado) ?: return null
        val salida = ByteArrayOutputStream()
        b.compress(Bitmap.CompressFormat.JPEG, 82, salida)
        return salida.toByteArray()
    }

    /** Imagen reducida a ancho x alto en escala de grises (para el dHash en Dart). */
    private fun grises(uri: String, ancho: Int, alto: Int): ByteArray? {
        val b = bitmap(uri, 64) ?: return null
        val chica = Bitmap.createScaledBitmap(b, ancho, alto, true)
        val px = IntArray(ancho * alto)
        chica.getPixels(px, 0, ancho, 0, 0, ancho, alto)
        return ByteArray(px.size) { i ->
            val p = px[i]
            val r = (p shr 16) and 0xFF
            val g = (p shr 8) and 0xFF
            val bl = p and 0xFF
            ((r * 299 + g * 587 + bl * 114) / 1000).toByte()
        }
    }

    /** SHA-256 del contenido (para duplicados exactos). */
    private fun huella(uri: String): String? {
        val md = MessageDigest.getInstance("SHA-256")
        val buf = ByteArray(64 * 1024)
        cr.openInputStream(Uri.parse(uri))?.use { s ->
            while (true) {
                val n = s.read(buf)
                if (n <= 0) break
                md.update(buf, 0, n)
            }
        } ?: return null
        return md.digest().joinToString("") { "%02x".format(it) }
    }
}
