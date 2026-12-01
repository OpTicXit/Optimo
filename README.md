<p align="center">
  <img src="store/graficos/grafico-funciones.png" alt="Optimo" width="720">
</p>

<p align="center">
  <a href="https://github.com/OpTicXit/Optimo/actions/workflows/ci.yml"><img src="https://github.com/OpTicXit/Optimo/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/OpTicXit/Optimo/releases"><img src="https://img.shields.io/github/v/release/OpTicXit/Optimo?label=versi%C3%B3n" alt="Versión"></a>
  <img src="https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Kotlin-canales%20nativos-7F52FF?logo=kotlin" alt="Kotlin">
  <img src="https://img.shields.io/badge/Android-7.0%2B%20(API%2024)-3DDC84?logo=android" alt="Android 7+">
  <img src="https://img.shields.io/badge/internet-no%20requiere-0F766E" alt="Sin internet">
</p>

# Optimo

**Un optimizador honesto para Android.** Libera espacio y entiende tu teléfono con datos reales.
Sin "boost" de RAM, sin "enfriar la CPU", sin alertas falsas de virus y sin permiso de internet.

**Google Play:** próximamente.

| Panel | Revisión | Duplicadas | Uso de apps |
|---|---|---|---|
| <img src="store/capturas/01-panel.png" width="200"> | <img src="store/capturas/09-revision.png" width="200"> | <img src="store/capturas/04-duplicadas.png" width="200"> | <img src="store/capturas/05-uso-de-apps.png" width="200"> |

## Funciones

- **Mantenimiento completo:** analiza hardware (procesador, núcleos y frecuencias, pantalla, sensores), batería, almacenamiento, sistema, apps y archivos; propone un plan, aplica lo elegido y muestra el **antes y el después medido**.
- **Shizuku (opcional):** lista cerrada de comandos de ADB: `pm trim-caches`, `cmd package bg-dexopt-job` (compilación ART), escalas de animación, `am kill-all` (cerrar apps en segundo plano, con advertencia de que no acelera) y activar el modo avanzado sin PC.
- **Revisión del teléfono:** puntuación de salud con reglas medibles (espacio libre, estado térmico, ahorro de batería, escala de animaciones, fondo animado, parche de seguridad, días encendido, apps sin uso en 30 días y cachés grandes). Cada recomendación abre el ajuste exacto del sistema.
- **Modo avanzado (ADB):** con `WRITE_SECURE_SETTINGS` concedido desde una PC, cambia las escalas de animación (0x, 0,5x o 1x) desde la app y permite deshacerlo.
- **Apps sin usar y caché:** selección múltiple para desinstalar (diálogo del sistema por cada app) y borrado de la caché de todas las apps con **Shizuku** (`pm trim-caches`) o app por app con una guía. Optimo mide lo liberado.
- **Actualizaciones y novedades:** actualización dentro de la app con Google Play (In-App Updates) y pantalla con el número de versión y las novedades (`assets/novedades.json`) después de cada actualización.
- **Panel:** almacenamiento usado y libre, batería (nivel, temperatura, salud, carga y ciclos), RAM (solo informativa) e información del equipo.
- **Por categorías:** fotos, videos, audio, documentos y descargas (MediaStore).
- **Archivos grandes:** umbral configurable, vista previa y borrado con `MediaStore.createDeleteRequest` (Android 11+).
- **Fotos duplicadas y parecidas:** duplicados exactos por SHA-256 (solo entre fotos del mismo tamaño) y parecidas por **dHash** de 64 bits con un **árbol BK**. Corre en un **isolate** con progreso y se puede cancelar.
- **Capturas de pantalla y videos antiguos:** agrupados por mes.
- **Uso de apps:** tiempo de pantalla (`UsageStatsManager`) y tamaño (`StorageStatsManager`). Solo abre la página de la app en Ajustes; nunca desinstala.
- **Historial:** espacio liberado en total y por mes (fl_chart).
- Material 3 con la paleta **Menta y grafito**, tema claro y oscuro, y animaciones suaves.

## Cumplimiento de las políticas de Google Play

| Regla | Cómo la cumple Optimo |
|---|---|
| Sin `MANAGE_EXTERNAL_STORAGE` | Solo `READ_MEDIA_*` (Android 13+) o `READ_EXTERNAL_STORAGE` (≤ 12). En Android 11+ los documentos de otras apps se marcan como "vista parcial". |
| Sin `QUERY_ALL_PACKAGES` | `<queries>` con `MAIN/LAUNCHER`: solo apps con ícono. |
| Comportamiento engañoso | Sin "boost" ni alertas de urgencia. Cerrar apps en segundo plano es opcional (Shizuku), muestra la RAM medida y advierte que no hace el teléfono más rápido. Una prueba revisa que no aparezcan textos engañosos. |
| Permisos explicados | Pantallas que explican el permiso de medios y el acceso de uso antes de pedirlos. |
| Borrado | Siempre con el diálogo del sistema (Android 11+) o con confirmación propia (Android 7-10). |
| Ajustes del sistema | No toca archivos del sistema (Android no lo permite sin root). Solo escribe las escalas de animación y únicamente si el usuario concede el permiso por ADB. |
| Desinstalar | `REQUEST_DELETE_PACKAGES`: abre el diálogo del sistema por cada app elegida. Nunca desinstala por su cuenta. |
| Caché de otras apps | Android no lo permite a apps normales. Con Shizuku (opcional, el usuario lo instala y autoriza) se usa el comando oficial `pm trim-caches`. |
| Privacidad | Sin permiso de INTERNET, sin anuncios y sin analítica. |

## Arquitectura

```mermaid
flowchart TB
  subgraph presentation["presentation (Flutter + Riverpod + fl_chart)"]
    UI["Panel · Limpiar · Apps · Historial · Ajustes"]
    P["providers.dart"]
  end
  subgraph domain["domain (Dart puro)"]
    L["logica/dhash.dart · duplicados.dart (BK-tree)<br/>analizador.dart · meses.dart"]
    S["servicios.dart (contratos)"]
  end
  subgraph data["data"]
    C["canales.dart (MethodChannel)"]
    I["analisis_isolate.dart<br/>Isolate + BackgroundIsolateBinaryMessenger"]
    H["almacen_local.dart (Hive)"]
    PH["permisos.dart (permission_handler)"]
  end
  subgraph android["Android (Kotlin)"]
    K1["DispositivoHandler<br/>StatFs · BatteryManager · ActivityManager"]
    K2["MediosHandler (cola en segundo plano)<br/>MediaStore · miniaturas · SHA-256"]
    K3["AppsHandler<br/>UsageStats · StorageStats"]
    K4["MainActivity<br/>createDeleteRequest · Ajustes"]
    K5["RevisionHandler<br/>Settings.Global · PowerManager"]
  end
  UI --> P --> S
  P --> L
  C -.implementa.-> S
  I --> L
  I --> K2
  C --> K1 & K2 & K3 & K4 & K5
  H -.implementa.-> S
```

## Compilar

Requisitos: Flutter **3.50.1** (stable) y JDK 17.

```bash
flutter pub get
flutter analyze
flutter test
flutter build appbundle --release
```

`compileSdk` es 37 porque lo exige `permission_handler`; `targetSdk` es 36 y `minSdk` es 24.
Las capturas de la tienda se regeneran con `tools/capturas.sh`.

## Publicación (CI/CD)

- **CI:** `flutter analyze`, `flutter test` y compilación del AAB en cada push.
- **Release:** en cada tag `v*` compila el APK y el AAB firmados (secretos `ANDROID_KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`) y los publica como Release.
- **APK de prueba** (`.github/workflows/prueba.yml`): se lanza a mano en *Actions → APK de prueba → Run workflow* y publica un APK en *Releases* como *pre-release* para instalarlo en el teléfono. Usa la clave de subida si los secretos existen; si no, la de depuración.

---
© 2026 Miguel Ángel Martínez
