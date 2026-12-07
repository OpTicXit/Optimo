# Shizuku.newProcess se llama por reflexión (ShizukuHandler.kt): que R8 no lo elimine ni lo renombre.
-keep class rikka.shizuku.Shizuku { *; }
-keep class rikka.shizuku.ShizukuRemoteProcess { *; }

# WorkManager / Room (historial de batería): Room crea WorkDatabase_Impl por reflexión con su
# constructor vacío. En la 1.8.0, R8 lo quitó y la app se cerraba al arrancar.
-keep class androidx.work.** { *; }
-keep class androidx.room.** { *; }
-keep class * extends androidx.room.RoomDatabase { <init>(); }
