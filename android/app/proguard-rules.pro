# Reglas propias de R8 para la compilación release.

# Room crea la base de datos por reflexión con el constructor sin argumentos de
# la clase generada (<Nombre>_Impl). play-services-ads trae work-runtime 2.7.0
# con room-runtime 2.2.5, cuya regla conserva la clase pero no el constructor:
# R8 lo borra y la app se cierra al abrir porque WorkManager no puede crear
# WorkDatabase. Las versiones nuevas de Room ya traen esta misma regla.
-keep class * extends androidx.room.RoomDatabase {
    <init>();
}
