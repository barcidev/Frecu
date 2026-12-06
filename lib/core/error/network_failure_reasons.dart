/// Por qué no se pudo crear la red de la frecu (la zona Wi-Fi local que
/// crea Frecu en Android con `LocalOnlyHotspot`).
enum HotspotFailureReason {
  /// Este teléfono no puede crear la red: no es Android o es Android 7.
  unsupported,

  /// Falta el permiso de dispositivos cercanos (Android 13 o posterior).
  nearbyDenied,

  /// Falta el permiso de ubicación precisa (Android 12 o anterior).
  locationDenied,

  /// La ubicación está apagada: Android 12 o anterior la exige para crear
  /// la red.
  locationOff,

  /// La zona Wi-Fi de Ajustes está encendida y Android no deja las dos
  /// redes a la vez.
  hotspotOn,

  /// Cualquier otro fallo de Android (sin canal, bloqueada por política…).
  failed,
}

/// Por qué el teléfono no entró a la red de la frecu desde la app.
enum WifiJoinFailureReason {
  /// El teléfono no puede conectarse solo: Android 9 o anterior.
  unsupported,

  /// Se canceló el aviso del sistema (o, en Android, la red no apareció en
  /// él).
  declined,

  /// El teléfono no encontró la red o, ya en ella, no alcanza al anfitrión.
  notFound,

  /// Cualquier otro fallo del sistema.
  failed,
}

/// Por qué no se leyó o grabó la invitación por NFC.
enum NfcFailureReason {
  /// Lo que se acercó no trae una invitación de Frecu.
  notInvite,

  /// La etiqueta no se puede grabar (es de solo lectura o no es NDEF).
  readOnly,

  /// La invitación no cabe en la etiqueta.
  tooSmall,

  /// Se canceló (en iPhone, el aviso del sistema).
  cancelled,

  /// Cualquier otro fallo (se alejó antes de terminar…).
  failed,
}

/// Por qué falló algo de la cuenta de Frecu (inicio de sesión con Google o
/// Apple, sesión o compra vinculada).
enum AccountFailureReason {
  /// La persona cerró la hoja de Google o Apple: no es un error que mostrar.
  cancelled,

  /// Sin internet o no se pudo llegar al servidor.
  network,

  /// Hay internet, pero el servidor de Frecu, Google o Apple no pudieron
  /// atender (5xx, demasiadas solicitudes, tienda caída).
  unavailable,

  /// Google o Apple no dieron un token válido, o el servidor lo rechazó.
  invalidToken,

  /// La sesión ya no vale (la cuenta se borró en otro teléfono).
  noSession,

  /// La compra ya está vinculada a otra cuenta de Frecu.
  taken,

  /// La tienda no reconoce la compra.
  invalidReceipt,

  /// Falta configurar la cuenta en esta compilación o en el servidor.
  notConfigured,

  /// Cualquier otro fallo.
  failed,
}
