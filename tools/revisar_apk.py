"""Revisa que R8 no haya roto lo que se crea por reflexión. Uso: python3 tools/revisar_apk.py app.apk"""
import sys
import zipfile

z = zipfile.ZipFile(sys.argv[1])
dex = b"".join(z.read(n) for n in z.namelist() if n.startswith("classes") and n.endswith(".dex"))
faltan = [c for c in ["Landroidx/work/impl/WorkDatabase_Impl;", "Landroidx/room/RoomDatabase;",
                      "Lcom/opticxit/optimo/HistorialBateriaWorker;", "Lcom/opticxit/optimo/OptimoApp;"]
          if c.encode() not in dex]
if faltan:
    sys.exit("Faltan clases en el APK: " + ", ".join(faltan))
print("APK revisado: clases creadas por reflexión presentes")
