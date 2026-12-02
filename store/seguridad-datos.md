# Formularios de Play Console para Optimo

> Estos formularios son para la variante **play** (el `.aab`). No tiene `INTERNET` ni `REQUEST_INSTALL_PACKAGES`: el CI falla si aparecen. El actualizador integrado solo existe en la variante **github**.

## Seguridad de los datos
Optimo analiza fotos, videos y estadísticas de uso **solo en el teléfono**. No declara el permiso de INTERNET,
así que no puede enviar nada. Para Google, procesar datos en el dispositivo sin transmitirlos **no** es "recopilar".

| Pregunta | Respuesta |
|----------|-----------|
| ¿Tu app recopila o comparte alguno de los tipos de datos del usuario requeridos? | **No** |
| ¿Los datos están encriptados en tránsito? | No aplica (no se transmite nada) |
| ¿Los usuarios pueden pedir que se borren sus datos? | No aplica. El historial se borra en la app (Historial → ícono de papelera) o al desinstalar. |

Resultado en la ficha: «No se recopilan datos» y «No se comparten datos con terceros».

## Declaración de permisos de fotos y videos (Política de permisos de fotos y videos)
Play Console → Contenido de la app → **Permisos de fotos y videos**. Optimo usa `READ_MEDIA_IMAGES` y `READ_MEDIA_VIDEO`.

- **Uso principal:** «Limpieza y administración de almacenamiento»: buscar fotos y videos duplicados, parecidos,
  capturas de pantalla, videos antiguos y archivos grandes para que el usuario libere espacio.
- **Por qué el selector de fotos del sistema no es suficiente:** para encontrar duplicados y archivos grandes hay que
  analizar toda la galería; elegir fotos una por una no permite encontrar copias.
- Texto sugerido (en inglés, como lo pide el formulario):
  > Optimo is a storage cleaner. Its core feature scans the whole photo and video library on the device to find exact
  > duplicates, near-duplicate photos, screenshots, old videos and large files, so the user can review and delete them
  > with the system delete dialog. This requires broad read access; the photo picker cannot find duplicates. All
  > processing happens on the device and the app has no internet permission.
- Si te piden un video: graba la pantalla mostrando "Fotos duplicadas y parecidas" → "Analizar fotos" → resultado → borrar.

## Otros permisos
- `READ_MEDIA_AUDIO`: tamaño y archivos grandes de audio (categoría Audio).
- `WRITE_SECURE_SETTINGS` (modo avanzado, opcional): **no se concede desde la app**; solo el usuario puede darlo desde una
  PC con `adb shell pm grant`. Se usa únicamente para cambiar las tres escalas de animación del sistema, con opción de volver
  a 1x. No es un permiso de la lista de permisos restringidos de Play, pero si el equipo de revisión pregunta, la explicación es:
  > The optional "advanced mode" lets users who grant WRITE_SECURE_SETTINGS via ADB change the system animation scales
  > (0x / 0.5x / 1x) from the app, the same setting available in Developer options. It is never granted automatically
  > and can be reverted at any time.
- `REQUEST_DELETE_PACKAGES`: abre el diálogo de desinstalación del sistema para las apps que el usuario marca.
  Es un permiso normal (no requiere formulario). El usuario confirma cada desinstalación.
- **Shizuku** (opcional): el `ShizukuProvider` del manifiesto está protegido con `INTERACT_ACROSS_USERS_FULL` (solo lo
  puede llamar Shizuku). Optimo no pide ese permiso; el usuario instala Shizuku y autoriza a Optimo desde allí. Solo se
  ejecuta una lista cerrada de comandos definida en el código: `pm trim-caches` (cachés), `cmd package bg-dexopt-job`
  (compilación ART), `settings put global *_animation_scale` (animaciones), `am kill-all` (cerrar apps en segundo plano) y
  `pm grant ... WRITE_SECURE_SETTINGS` (modo avanzado). Nada se ejecuta sin que el usuario lo pida.
- **Riesgo de revisión:** "cerrar apps en segundo plano" es el punto más sensible ante la política de comportamiento
  engañoso. Está apagado por defecto, solo funciona con Shizuku, muestra la RAM medida y advierte que no acelera el teléfono.
  Si Google lo objeta, se puede quitar sin afectar el resto.
- **Actualizaciones:** la librería oficial de Google Play (In-App Updates) habla con Play Store; Optimo sigue sin permiso de INTERNET.
- `PACKAGE_USAGE_STATS`: el usuario lo activa en Ajustes; la app lo explica antes en la pestaña Apps. No requiere formulario.
- **No** usa `MANAGE_EXTERNAL_STORAGE` ni `QUERY_ALL_PACKAGES` (la lista de apps sale de las que tienen ícono en el lanzador).
- **ID de publicidad:** No. **Anuncios:** No. **Acceso a la app:** sin restricciones (no hay inicio de sesión).
- **Público objetivo:** 18 años o más.
- **Política de privacidad:** `https://opticxit.github.io/Optimo/privacy.html`
