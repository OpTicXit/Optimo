# Shizuku.newProcess se llama por reflexión (ShizukuHandler.kt): que R8 no lo elimine ni lo renombre.
-keep class rikka.shizuku.Shizuku { *; }
-keep class rikka.shizuku.ShizukuRemoteProcess { *; }
