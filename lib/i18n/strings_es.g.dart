///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

part of 'strings.g.dart';

// Path: <root>
typedef TranslationsEs = Translations; // ignore: unused_element
class Translations with BaseTranslations<AppLocale, Translations> {
	/// Returns the current translations of the given [context].
	///
	/// Usage:
	/// final t = Translations.of(context);
	static Translations of(BuildContext context) => InheritedLocaleData.of<AppLocale, Translations>(context).translations;

	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	Translations({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.es,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ) {
		_meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <es>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	/// Access flat map
	dynamic operator[](String key) => _meta.getTranslation(key);

	late final Translations _root = this; // ignore: unused_field

	Translations $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => Translations(meta: meta ?? this.$meta);

	// Translations
	late final Translations$app$es app = Translations$app$es.internal(_root);
	late final Translations$lobby$es lobby = Translations$lobby$es.internal(_root);
	late final Translations$room$es room = Translations$room$es.internal(_root);
	late final Translations$permissions$es permissions = Translations$permissions$es.internal(_root);
	late final Translations$settings$es settings = Translations$settings$es.internal(_root);
	late final Translations$nfcIos$es nfcIos = Translations$nfcIos$es.internal(_root);
	late final Translations$errors$es errors = Translations$errors$es.internal(_root);
	late final Translations$splash$es splash = Translations$splash$es.internal(_root);
	late final Translations$messages$es messages = Translations$messages$es.internal(_root);
	late final Translations$location$es location = Translations$location$es.internal(_root);
	late final Translations$shareAudio$es shareAudio = Translations$shareAudio$es.internal(_root);
	late final Translations$pro$es pro = Translations$pro$es.internal(_root);
	late final Translations$ads$es ads = Translations$ads$es.internal(_root);
	late final Translations$account$es account = Translations$account$es.internal(_root);
}

// Path: app
class Translations$app$es {
	Translations$app$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Frecu'
	String get title => 'Frecu';
}

// Path: lobby
class Translations$lobby$es {
	Translations$lobby$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final Translations$lobby$nfc$es nfc = Translations$lobby$nfc$es.internal(_root);

	/// es: 'frecu'
	String get title => 'frecu';

	late final Translations$lobby$join$es join = Translations$lobby$join$es.internal(_root);

	/// es: 'Ajustes'
	String get settings => 'Ajustes';

	/// es: 'Elige tu frecu'
	String get heading => 'Elige tu frecu';

	/// es: 'Crear frecu'
	String get createRoom => 'Crear frecu';

	/// es: 'Escanear'
	String get scanQr => 'Escanear';

	/// es: 'Conectar por IP'
	String get joinRoom => 'Conectar por IP';

	/// es: 'Frecus cercanas'
	String get nearbyRooms => 'Frecus cercanas';

	/// es: 'Código de acceso'
	String get accessCode => 'Código de acceso';

	/// es: 'Frecu sin nombre'
	String get unnamedRoom => 'Frecu sin nombre';

	late final Translations$lobby$network$es network = Translations$lobby$network$es.internal(_root);
	late final Translations$lobby$tuner$es tuner = Translations$lobby$tuner$es.internal(_root);
	late final Translations$lobby$empty$es empty = Translations$lobby$empty$es.internal(_root);
	late final Translations$lobby$offline$es offline = Translations$lobby$offline$es.internal(_root);
	late final Translations$lobby$newRoom$es newRoom = Translations$lobby$newRoom$es.internal(_root);

	/// es: '—'
	String get noNote => '—';

	/// es: '$value Hz'
	String hz({required Object value}) => '${value} Hz';

	/// es: ','
	String get decimalSeparator => ',';
}

// Path: room
class Translations$room$es {
	Translations$room$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Frecu activa'
	String get title => 'Frecu activa';

	/// es: 'Salir de la frecu'
	String get leave => 'Salir de la frecu';

	/// es: 'Participantes'
	String get participants => 'Participantes';

	/// es: 'Mantén presionado para hablar'
	String get pushToTalk => 'Mantén presionado para hablar';

	/// es: 'Micrófono abierto'
	String get openMic => 'Micrófono abierto';

	/// es: 'Altavoz'
	String get speaker => 'Altavoz';

	/// es: 'Auricular'
	String get earpiece => 'Auricular';

	/// es: 'Bluetooth'
	String get bluetooth => 'Bluetooth';

	/// es: 'Hablando'
	String get speaking => 'Hablando';

	/// es: 'Silenciado'
	String get muted => 'Silenciado';

	/// es: 'Anfitrión'
	String get host => 'Anfitrión';

	/// es: 'Reconectando...'
	String get reconnecting => 'Reconectando...';

	late final Translations$room$network$es network = Translations$room$network$es.internal(_root);
	List<String> get noteNames => [
		'Do',
		'Re♭',
		'Re',
		'Mi♭',
		'Mi',
		'Fa',
		'Fa♯',
		'Sol',
		'La♭',
		'La',
		'Si♭',
		'Si',
	];
	late final Translations$room$noteChip$es noteChip = Translations$room$noteChip$es.internal(_root);
	late final Translations$room$mesh$es mesh = Translations$room$mesh$es.internal(_root);
	late final Translations$room$header$es header = Translations$room$header$es.internal(_root);
	late final Translations$room$sheets$es sheets = Translations$room$sheets$es.internal(_root);
	late final Translations$room$handover$es handover = Translations$room$handover$es.internal(_root);
	late final Translations$room$closure$es closure = Translations$room$closure$es.internal(_root);
	late final Translations$room$talk$es talk = Translations$room$talk$es.internal(_root);
	late final Translations$room$notification$es notification = Translations$room$notification$es.internal(_root);
}

// Path: permissions
class Translations$permissions$es {
	Translations$permissions$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Atrás'
	String get back => 'Atrás';

	/// es: '$current / $total'
	String stepOf({required Object current, required Object total}) => '${current} / ${total}';

	late final Translations$permissions$welcome$es welcome = Translations$permissions$welcome$es.internal(_root);
	late final Translations$permissions$name$es name = Translations$permissions$name$es.internal(_root);

	/// es: 'Tres permisos y listo.'
	String get title => 'Tres permisos y listo.';

	/// es: 'Frecu solo habla con tu red local. Tu voz nunca sale de tu grupo.'
	String get description => 'Frecu solo habla con tu red local. Tu voz nunca sale de tu grupo.';

	/// es: 'Micrófono'
	String get microphone => 'Micrófono';

	/// es: 'Para que tu grupo te escuche.'
	String get microphoneDesc => 'Para que tu grupo te escuche.';

	/// es: 'Red local y dispositivos cercanos'
	String get nearbyDevices => 'Red local y dispositivos cercanos';

	/// es: 'Para encontrar frecus y usar audífonos Bluetooth.'
	String get nearbyDevicesDesc => 'Para encontrar frecus y usar audífonos Bluetooth.';

	/// es: 'Notificaciones'
	String get notifications => 'Notificaciones';

	/// es: 'Mantienen la frecu viva con la pantalla apagada.'
	String get notificationsDesc => 'Mantienen la frecu viva con la pantalla apagada.';

	/// es: 'La cámara se pedirá solo al escanear un QR.'
	String get camera => 'La cámara se pedirá solo al escanear un QR.';

	/// es: 'Conceder permisos'
	String get grant => 'Conceder permisos';

	/// es: 'Ajustes'
	String get openSettings => 'Ajustes';

	/// es: 'Continuar'
	String get finish => 'Continuar';

	late final Translations$permissions$status$es status = Translations$permissions$status$es.internal(_root);
}

// Path: settings
class Translations$settings$es {
	Translations$settings$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Ajustes'
	String get title => 'Ajustes';

	/// es: 'Atrás'
	String get back => 'Atrás';

	/// es: 'Nombre visible'
	String get displayName => 'Nombre visible';

	/// es: 'Sin nombre'
	String get noName => 'Sin nombre';

	/// es: 'Editar'
	String get edit => 'Editar';

	late final Translations$settings$editName$es editName = Translations$settings$editName$es.internal(_root);

	/// es: 'Voz'
	String get voice => 'Voz';

	/// es: 'Modo de habla por defecto'
	String get defaultTalkMode => 'Modo de habla por defecto';

	/// es: 'Se aplica al entrar a cada frecu.'
	String get defaultTalkModeHelp => 'Se aplica al entrar a cada frecu.';

	late final Translations$settings$talkMode$es talkMode = Translations$settings$talkMode$es.internal(_root);

	/// es: 'General'
	String get general => 'General';

	late final Translations$settings$language$es language = Translations$settings$language$es.internal(_root);
	late final Translations$settings$permissions$es permissions = Translations$settings$permissions$es.internal(_root);
	late final Translations$settings$adsPrivacy$es adsPrivacy = Translations$settings$adsPrivacy$es.internal(_root);

	/// es: 'Guía del punto de acceso'
	String get hotspotGuide => 'Guía del punto de acceso';

	late final Translations$settings$windFilter$es windFilter = Translations$settings$windFilter$es.internal(_root);
	late final Translations$settings$earpieceOnRaise$es earpieceOnRaise = Translations$settings$earpieceOnRaise$es.internal(_root);
	late final Translations$settings$volumePtt$es volumePtt = Translations$settings$volumePtt$es.internal(_root);
	late final Translations$settings$lockScreenControls$es lockScreenControls = Translations$settings$lockScreenControls$es.internal(_root);
	late final Translations$settings$vibration$es vibration = Translations$settings$vibration$es.internal(_root);

	/// es: 'Licencias'
	String get licenses => 'Licencias';

	/// es: 'Apariencia'
	String get appearance => 'Apariencia';

	/// es: 'Tema'
	String get theme => 'Tema';

	/// es: 'Auto sigue al teléfono'
	String get themeHelp => 'Auto sigue al teléfono';

	late final Translations$settings$themeMode$es themeMode = Translations$settings$themeMode$es.internal(_root);

	/// es: 'No se pudo guardar'
	String get saveError => 'No se pudo guardar';

	/// es: '$app · 100% local · sin internet'
	String footer({required Object app}) => '${app} · 100% local · sin internet';

	/// es: 'Frecu $version'
	String appVersion({required Object version}) => 'Frecu ${version}';
}

// Path: nfcIos
class Translations$nfcIos$es {
	Translations$nfcIos$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Acerca el teléfono del anfitrión o la etiqueta de la frecu.'
	String get read => 'Acerca el teléfono del anfitrión o la etiqueta de la frecu.';

	/// es: 'Acerca la etiqueta NFC.'
	String get write => 'Acerca la etiqueta NFC.';

	/// es: 'Listo'
	String get done => 'Listo';

	/// es: 'No es una invitación de Frecu.'
	String get notInvite => 'No es una invitación de Frecu.';

	/// es: 'No se pudo. Inténtalo otra vez.'
	String get failed => 'No se pudo. Inténtalo otra vez.';
}

// Path: errors
class Translations$errors$es {
	Translations$errors$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Error de red local'
	String get network => 'Error de red local';

	/// es: 'Permiso denegado'
	String get permissionDenied => 'Permiso denegado';

	/// es: 'La frecu está llena (máximo 6 participantes)'
	String get roomFull => 'La frecu está llena (máximo 6 participantes)';

	/// es: 'Código de acceso inválido'
	String get invalidAccessCode => 'Código de acceso inválido';

	/// es: 'El anfitrión no responde'
	String get hostUnreachable => 'El anfitrión no responde';

	/// es: 'Esta frecu usa otra versión de Frecu'
	String get versionMismatch => 'Esta frecu usa otra versión de Frecu';

	/// es: 'Error en el subsistema de audio'
	String get audio => 'Error en el subsistema de audio';

	/// es: 'No se pudo crear la red de la frecu'
	String get hotspot => 'No se pudo crear la red de la frecu';

	/// es: 'No se pudo conectar a la red de la frecu'
	String get wifiJoin => 'No se pudo conectar a la red de la frecu';

	/// es: 'No se pudo usar NFC'
	String get nfc => 'No se pudo usar NFC';

	/// es: 'No se pudo usar tu cuenta'
	String get account => 'No se pudo usar tu cuenta';

	/// es: 'Error inesperado'
	String get unexpected => 'Error inesperado';
}

// Path: splash
class Translations$splash$es {
	Translations$splash$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'frecu'
	String get title => 'frecu';

	/// es: 'Voz de grupo. Sin internet.'
	String get tagline => 'Voz de grupo. Sin internet.';

	/// es: 'v$version'
	String version({required Object version}) => 'v${version}';

	/// es: 'Red local'
	String get localNetwork => 'Red local';

	/// es: 'Malla P2P'
	String get mesh => 'Malla P2P';

	/// es: 'Toca para entrar'
	String get skip => 'Toca para entrar';
}

// Path: messages
class Translations$messages$es {
	Translations$messages$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Mensajes'
	String get button => 'Mensajes';

	/// es: 'Para toda la frecu'
	String get kicker => 'Para toda la frecu';

	/// es: 'Mensajes rápidos'
	String get title => 'Mensajes rápidos';

	/// es: 'Llegan al instante y vibran, aunque tengan la pantalla apagada.'
	String get message => 'Llegan al instante y vibran, aunque tengan la pantalla apagada.';

	late final Translations$messages$kinds$es kinds = Translations$messages$kinds$es.internal(_root);

	/// es: 'Mantén para enviar SOS'
	String get sosHold => 'Mantén para enviar SOS';

	/// es: 'Alarma para todos hasta que alguien la atienda'
	String get sosHoldHelp => 'Alarma para todos hasta que alguien la atienda';

	/// es: 'Enviado · $text'
	String sent({required Object text}) => 'Enviado · ${text}';

	/// es: 'SOS enviado a tu grupo'
	String get sosSent => 'SOS enviado a tu grupo';

	/// es: '$name · $text'
	String received({required Object name, required Object text}) => '${name} · ${text}';

	/// es: 'No se pudo enviar: sin conexión con el anfitrión'
	String get sendError => 'No se pudo enviar: sin conexión con el anfitrión';

	late final Translations$messages$sos$es sos = Translations$messages$sos$es.internal(_root);
}

// Path: location
class Translations$location$es {
	Translations$location$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final Translations$location$share$es share = Translations$location$share$es.internal(_root);

	/// es: 'Compartes tu ubicación'
	String get sharingTag => 'Compartes tu ubicación';

	/// es: 'Sin permiso de ubicación'
	String get denied => 'Sin permiso de ubicación';

	/// es: 'Sin permiso de ubicación: actívalo en los ajustes del teléfono'
	String get deniedForever => 'Sin permiso de ubicación: actívalo en los ajustes del teléfono';

	/// es: 'No se pudo usar la ubicación'
	String get failed => 'No se pudo usar la ubicación';

	/// es: '$name se quedó atrás'
	String behind({required Object name}) => '${name} se quedó atrás';

	/// es: 'Atrás · $distance'
	String behindCaption({required Object distance}) => 'Atrás · ${distance}';

	/// es: '$distance $direction'
	String towards({required Object distance, required Object direction}) => '${distance} ${direction}';

	/// es: 'Está a $distance hacia el $direction. Avisa al grupo si vas hacia allá.'
	String sosDetail({required Object distance, required Object direction}) => 'Está a ${distance} hacia el ${direction}. Avisa al grupo si vas hacia allá.';

	/// es: '$value m'
	String meters({required Object value}) => '${value} m';

	/// es: '$value km'
	String kilometers({required Object value}) => '${value} km';

	late final Translations$location$compass$es compass = Translations$location$compass$es.internal(_root);
	late final Translations$location$compassLong$es compassLong = Translations$location$compassLong$es.internal(_root);
}

// Path: shareAudio
class Translations$shareAudio$es {
	Translations$shareAudio$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Compartir audio'
	String get button => 'Compartir audio';

	/// es: 'Detener'
	String get stop => 'Detener';

	/// es: 'No se pudo compartir el audio'
	String get failed => 'No se pudo compartir el audio';

	/// es: '$name empezó a compartir audio'
	String started({required Object name}) => '${name} empezó a compartir audio';

	late final Translations$shareAudio$sheet$es sheet = Translations$shareAudio$sheet$es.internal(_root);
	late final Translations$shareAudio$strip$es strip = Translations$shareAudio$strip$es.internal(_root);
	late final Translations$shareAudio$limit$es limit = Translations$shareAudio$limit$es.internal(_root);
	late final Translations$shareAudio$island$es island = Translations$shareAudio$island$es.internal(_root);
	late final Translations$shareAudio$mesh$es mesh = Translations$shareAudio$mesh$es.internal(_root);
}

// Path: pro
class Translations$pro$es {
	Translations$pro$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Frecu Pro'
	String get title => 'Frecu Pro';

	/// es: 'Paga quien abre la frecu. Quienes se unen siempre entran gratis.'
	String get lead => 'Paga quien abre la frecu. Quienes se unen siempre entran gratis.';

	/// es: 'Sin anuncios'
	String get noAdsTitle => 'Sin anuncios';

	/// es: 'Ni banner en el inicio ni video al abrir.'
	String get noAdsBody => 'Ni banner en el inicio ni video al abrir.';

	/// es: 'Audio compartido sin límite'
	String get audioTitle => 'Audio compartido sin límite';

	/// es: 'Para cualquiera en tus frecus, no solo para ti.'
	String get audioBody => 'Para cualquiera en tus frecus, no solo para ti.';

	/// es: 'Anual'
	String get annual => 'Anual';

	/// es: 'El mejor precio · $price al año'
	String annualSub({required Object price}) => 'El mejor precio · ${price} al año';

	/// es: 'Mensual'
	String get monthly => 'Mensual';

	/// es: 'Cancela cuando quieras'
	String get monthlySub => 'Cancela cuando quieras';

	/// es: 'Suscribirme por un año'
	String get subscribeAnnual => 'Suscribirme por un año';

	/// es: 'Suscribirme por un mes'
	String get subscribeMonthly => 'Suscribirme por un mes';

	/// es: 'Restaurar'
	String get restore => 'Restaurar';

	/// es: 'Restaurar compras'
	String get restorePurchases => 'Restaurar compras';

	/// es: 'Se renueva sola hasta que la canceles en Google Play.'
	String get legalAndroid => 'Se renueva sola hasta que la canceles en Google Play.';

	/// es: 'Se renueva sola hasta que la canceles en los ajustes de tu cuenta de Apple.'
	String get legalIos => 'Se renueva sola hasta que la canceles en los ajustes de tu cuenta de Apple.';

	/// es: 'Términos de uso'
	String get terms => 'Términos de uso';

	/// es: 'Privacidad'
	String get privacy => 'Privacidad';

	/// es: 'Buscando los planes…'
	String get loading => 'Buscando los planes…';

	/// es: 'La tienda no responde. Revisa tu conexión e intenta otra vez.'
	String get unavailable => 'La tienda no responde. Revisa tu conexión e intenta otra vez.';

	/// es: 'Reintentar'
	String get retry => 'Reintentar';

	/// es: 'No se pudo abrir la tienda. Intenta otra vez.'
	String get failed => 'No se pudo abrir la tienda. Intenta otra vez.';

	/// es: 'Listo: tienes Frecu Pro'
	String get restored => 'Listo: tienes Frecu Pro';

	/// es: 'No encontramos una suscripción activa en esta cuenta'
	String get notFound => 'No encontramos una suscripción activa en esta cuenta';

	/// es: '¡Gracias! Ya tienes Frecu Pro'
	String get thanks => '¡Gracias! Ya tienes Frecu Pro';

	/// es: 'Cerrar'
	String get close => 'Cerrar';

	/// es: 'PRO'
	String get mark => 'PRO';

	/// es: 'Sin anuncios y audio compartido sin límite para toda tu frecu.'
	String get cardBody => 'Sin anuncios y audio compartido sin límite para toda tu frecu.';

	/// es: 'Desde $price al mes.'
	String cardFrom({required Object price}) => 'Desde ${price} al mes.';

	/// es: 'Ver planes'
	String get seePlans => 'Ver planes';

	/// es: 'Frecu Pro · $plan'
	String activeTitle({required Object plan}) => 'Frecu Pro · ${plan}';

	/// es: 'Vigente hasta el $date. Sin anuncios y audio compartido sin límite en tus frecus.'
	String activeBody({required Object date}) => 'Vigente hasta el ${date}. Sin anuncios y audio compartido sin límite en tus frecus.';

	/// es: 'Gestionar suscripción'
	String get manage => 'Gestionar suscripción';
}

// Path: ads
class Translations$ads$es {
	Translations$ads$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Antes de abrir verás un anuncio corto'
	String get beforeOpen => 'Antes de abrir verás un anuncio corto';

	/// es: 'Quitar con Pro'
	String get removeWithPro => 'Quitar con Pro';
}

// Path: account
class Translations$account$es {
	Translations$account$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Opcional'
	String get kicker => 'Opcional';

	/// es: 'Lleva tu Frecu a cualquier teléfono.'
	String get stepTitle => 'Lleva tu Frecu a cualquier teléfono.';

	/// es: 'Las frecus cercanas funcionan igual sin cuenta. Con una:'
	String get stepLead => 'Las frecus cercanas funcionan igual sin cuenta. Con una:';

	/// es: 'Tu Pro te sigue'
	String get proTitle => 'Tu Pro te sigue';

	/// es: 'En iPhone y Android, aunque cambies de teléfono.'
	String get proBody => 'En iPhone y Android, aunque cambies de teléfono.';

	/// es: 'Abre frecus por internet'
	String get internetTitle => 'Abre frecus por internet';

	/// es: 'Para hablar con tu grupo aunque estén lejos.'
	String get internetBody => 'Para hablar con tu grupo aunque estén lejos.';

	/// es: 'Continuar con Google'
	String get continueWithGoogle => 'Continuar con Google';

	/// es: 'Continuar con Apple'
	String get continueWithApple => 'Continuar con Apple';

	/// es: 'Ahora no'
	String get notNow => 'Ahora no';

	/// es: 'Solo guardamos tu nombre, tu correo y tu Pro.'
	String get legal => 'Solo guardamos tu nombre, tu correo y tu Pro.';

	/// es: 'Privacidad'
	String get privacy => 'Privacidad';

	/// es: 'No se pudo entrar.'
	String get failedTitle => 'No se pudo entrar.';

	/// es: 'Intenta otra vez o sigue sin cuenta.'
	String get failedBody => 'Intenta otra vez o sigue sin cuenta.';

	/// es: 'Sin internet.'
	String get noInternetTitle => 'Sin internet.';

	/// es: 'Para entrar necesitas conexión. Sigue sin cuenta y entra cuando tengas internet.'
	String get noInternetBody => 'Para entrar necesitas conexión. Sigue sin cuenta y entra cuando tengas internet.';

	/// es: 'Frecu no responde.'
	String get unavailableTitle => 'Frecu no responde.';

	/// es: 'Intenta en unos minutos o sigue sin cuenta.'
	String get unavailableBody => 'Intenta en unos minutos o sigue sin cuenta.';

	/// es: 'Lo tomamos de tu cuenta de $provider. Puedes cambiarlo aquí o en Ajustes.'
	String nameFromAccount({required Object provider}) => 'Lo tomamos de tu cuenta de ${provider}. Puedes cambiarlo aquí o en Ajustes.';

	/// es: 'Google'
	String get providerGoogle => 'Google';

	/// es: 'Apple'
	String get providerApple => 'Apple';

	/// es: 'iPhone'
	String get iphone => 'iPhone';

	/// es: 'Android'
	String get android => 'Android';

	/// es: 'Que tu Pro te siga'
	String get proChipTitle => 'Que tu Pro te siga';

	/// es: 'Entra y valdrá en iPhone y Android'
	String get proChipBody => 'Entra y valdrá en iPhone y Android';

	/// es: 'Entrar'
	String get signIn => 'Entrar';

	/// es: 'Cambiar'
	String get change => 'Cambiar';

	/// es: 'Pro quedará en esta cuenta'
	String get proHere => 'Pro quedará en esta cuenta';

	/// es: 'Con tu cuenta, la suscripción vale en iPhone y Android, aunque cambies de teléfono. Sin cuenta, queda solo en $store.'
	String proSheetBody({required Object store}) => 'Con tu cuenta, la suscripción vale en iPhone y Android, aunque cambies de teléfono. Sin cuenta, queda solo en ${store}.';

	/// es: 'tu cuenta de Apple'
	String get storeApple => 'tu cuenta de Apple';

	/// es: 'Google Play'
	String get storePlay => 'Google Play';

	/// es: 'Por internet'
	String get netKicker => 'Por internet';

	/// es: 'Entra para abrir por internet'
	String get netTitle => 'Entra para abrir por internet';

	/// es: 'Las frecus por internet pasan por nuestro servidor y necesitan una cuenta del anfitrión. Quienes se unen no necesitan cuenta.'
	String get netBody => 'Las frecus por internet pasan por nuestro servidor y necesitan una cuenta del anfitrión. Quienes se unen no necesitan cuenta.';

	/// es: 'Frecu Pro'
	String get takenKicker => 'Frecu Pro';

	/// es: 'Este Pro es de otra cuenta'
	String get takenTitle => 'Este Pro es de otra cuenta';

	/// es: 'La suscripción de esta tienda ya está en la cuenta de Frecu $hint. Entra con esa cuenta para usarla aquí.'
	String takenBody({required Object hint}) => 'La suscripción de esta tienda ya está en la cuenta de Frecu ${hint}. Entra con esa cuenta para usarla aquí.';

	/// es: 'La suscripción de esta tienda ya está en otra cuenta de Frecu. Entra con esa cuenta para usarla aquí.'
	String get takenBodyNoHint => 'La suscripción de esta tienda ya está en otra cuenta de Frecu. Entra con esa cuenta para usarla aquí.';

	/// es: 'Entrar con otra cuenta'
	String get otherAccount => 'Entrar con otra cuenta';

	/// es: 'Entendido'
	String get understood => 'Entendido';

	/// es: 'Cuenta'
	String get section => 'Cuenta';

	/// es: 'Entrar con tu cuenta'
	String get signInRow => 'Entrar con tu cuenta';

	/// es: 'Opcional · para Pro en todos tus teléfonos y frecus por internet'
	String get signInRowBody => 'Opcional · para Pro en todos tus teléfonos y frecus por internet';

	/// es: 'Cerrar sesión'
	String get signOut => 'Cerrar sesión';

	/// es: 'Tu Pro sigue en la cuenta; vuelve a entrar para usarlo.'
	String get signOutBody => 'Tu Pro sigue en la cuenta; vuelve a entrar para usarlo.';

	/// es: 'Borrar cuenta'
	String get delete => 'Borrar cuenta';

	/// es: 'Borra tu cuenta de Frecu y lo que guardamos de ti.'
	String get deleteBody => 'Borra tu cuenta de Frecu y lo que guardamos de ti.';

	/// es: 'Borrar cuenta'
	String get deleteKicker => 'Borrar cuenta';

	/// es: '¿Borrar tu cuenta de Frecu?'
	String get deleteTitle => '¿Borrar tu cuenta de Frecu?';

	/// es: 'Borramos tu nombre, tu correo y el vínculo con tu Pro. No se puede deshacer. Tu suscripción no se cancela sola: cancélala en $store para que no se cobre otra vez.'
	String deleteSheetBody({required Object store}) => 'Borramos tu nombre, tu correo y el vínculo con tu Pro. No se puede deshacer. Tu suscripción no se cancela sola: cancélala en ${store} para que no se cobre otra vez.';

	/// es: 'Borrar mi cuenta'
	String get deleteConfirm => 'Borrar mi cuenta';

	/// es: 'Cancelar'
	String get cancel => 'Cancelar';

	/// es: 'Borramos tu cuenta'
	String get deleted => 'Borramos tu cuenta';

	/// es: 'No se pudo borrar la cuenta. Revisa tu conexión e intenta otra vez.'
	String get deleteFailed => 'No se pudo borrar la cuenta. Revisa tu conexión e intenta otra vez.';

	/// es: 'Entraste con tu cuenta'
	String get signedIn => 'Entraste con tu cuenta';

	/// es: 'Cerraste sesión'
	String get signedOut => 'Cerraste sesión';

	/// es: 'Listo: tu Pro de la cuenta está activo'
	String get proLinked => 'Listo: tu Pro de la cuenta está activo';

	/// es: 'Vale en todos tus teléfonos con esta cuenta.'
	String get proOnAccount => 'Vale en todos tus teléfonos con esta cuenta.';

	/// es: 'Comprado en $store. Para cancelarlo o cambiar de plan, entra a $where.'
	String proFromOtherStore({required Object store, required Object where}) => 'Comprado en ${store}. Para cancelarlo o cambiar de plan, entra a ${where}.';

	/// es: 'el App Store'
	String get storeNameApple => 'el App Store';

	/// es: 'Google Play'
	String get storeNamePlay => 'Google Play';

	/// es: 'tu cuenta de Apple en un iPhone'
	String get whereApple => 'tu cuenta de Apple en un iPhone';

	/// es: 'Google Play en un Android'
	String get wherePlay => 'Google Play en un Android';

	/// es: 'Frecu Pro'
	String get signInSheetKicker => 'Frecu Pro';
}

// Path: lobby.nfc
class Translations$lobby$nfc$es {
	Translations$lobby$nfc$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Por IP'
	String get byIp => 'Por IP';

	/// es: 'Por NFC'
	String get button => 'Por NFC';

	/// es: 'Unirse por NFC'
	String get kicker => 'Unirse por NFC';

	/// es: 'Acerca tu teléfono'
	String get title => 'Acerca tu teléfono';

	/// es: 'Junta el dorso de tu teléfono con el del anfitrión, o con una etiqueta de la frecu.'
	String get message => 'Junta el dorso de tu teléfono con el del anfitrión, o con una etiqueta de la frecu.';

	/// es: 'En iPhone, mantén la parte de arriba del teléfono junto al otro.'
	String get iphoneHint => 'En iPhone, mantén la parte de arriba del teléfono junto al otro.';

	/// es: 'Frecu encontrada'
	String get foundTitle => 'Frecu encontrada';

	/// es: 'Leímos la invitación. Ya trae el código.'
	String get foundMessage => 'Leímos la invitación. Ya trae el código.';

	/// es: 'Eso no trae una invitación de Frecu.'
	String get notInvite => 'Eso no trae una invitación de Frecu.';

	/// es: 'No se pudo leer. Vuelve a acercarlo.'
	String get failed => 'No se pudo leer. Vuelve a acercarlo.';

	/// es: 'Reintentar'
	String get retry => 'Reintentar';
}

// Path: lobby.join
class Translations$lobby$join$es {
	Translations$lobby$join$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final Translations$lobby$join$bluetooth$es bluetooth = Translations$lobby$join$bluetooth$es.internal(_root);

	/// es: 'Cerrar'
	String get close => 'Cerrar';

	late final Translations$lobby$join$link$es link = Translations$lobby$join$link$es.internal(_root);

	/// es: 'Por internet'
	String get internet => 'Por internet';

	/// es: 'Revisa que tengas internet y que la frecu siga abierta.'
	String get internetUnreachableHint => 'Revisa que tengas internet y que la frecu siga abierta.';

	/// es: 'No tienes internet'
	String get noInternet => 'No tienes internet';

	/// es: 'Activa tus datos móviles o conéctate a una Wi-Fi con internet.'
	String get noInternetHint => 'Activa tus datos móviles o conéctate a una Wi-Fi con internet.';

	/// es: 'Puerto $port'
	String port({required Object port}) => 'Puerto ${port}';

	/// es: 'Código incorrecto. Revisa e intenta otra vez.'
	String get wrongCode => 'Código incorrecto. Revisa e intenta otra vez.';

	/// es: 'Podrás entrar cuando alguien salga.'
	String get roomFullHint => 'Podrás entrar cuando alguien salga.';

	/// es: 'Revisa que estés en su misma red Wi-Fi.'
	String get unreachableHint => 'Revisa que estés en su misma red Wi-Fi.';

	/// es: 'Participante'
	String get defaultName => 'Participante';

	/// es: 'Esta frecu está llena ($max/$max).'
	String full({required Object max}) => 'Esta frecu está llena (${max}/${max}).';

	/// es: 'El anfitrión no responde.'
	String get unreachable => 'El anfitrión no responde.';

	/// es: 'No se pudo entrar a la frecu.'
	String get failed => 'No se pudo entrar a la frecu.';

	/// es: 'Revisa que estés en su misma red Wi-Fi e intenta otra vez.'
	String get failedHint => 'Revisa que estés en su misma red Wi-Fi e intenta otra vez.';

	/// es: 'Esta frecu usa otra versión de Frecu.'
	String get versionMismatch => 'Esta frecu usa otra versión de Frecu.';

	/// es: 'Actualiza Frecu en los dos teléfonos.'
	String get versionMismatchHint => 'Actualiza Frecu en los dos teléfonos.';

	late final Translations$lobby$join$wifi$es wifi = Translations$lobby$join$wifi$es.internal(_root);
	late final Translations$lobby$join$pin$es pin = Translations$lobby$join$pin$es.internal(_root);
	late final Translations$lobby$join$ip$es ip = Translations$lobby$join$ip$es.internal(_root);
	late final Translations$lobby$join$scan$es scan = Translations$lobby$join$scan$es.internal(_root);
}

// Path: lobby.network
class Translations$lobby$network$es {
	Translations$lobby$network$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Buscando red'
	String get checking => 'Buscando red';

	/// es: 'Red · $ip'
	String connected({required Object ip}) => 'Red · ${ip}';

	/// es: 'Sin Wi-Fi'
	String get offline => 'Sin Wi-Fi';
}

// Path: lobby.tuner
class Translations$lobby$tuner$es {
	Translations$lobby$tuner$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Escaneando · _frecu._tcp'
	String get scanning => 'Escaneando · _frecu._tcp';

	/// es: 'Búsqueda en pausa'
	String get paused => 'Búsqueda en pausa';

	/// es: '(one) {$n señal} (other) {$n señales}'
	String signals({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('es'))(n,
		one: '${n} señal',
		other: '${n} señales',
	);
}

// Path: lobby.empty
class Translations$lobby$empty$es {
	Translations$lobby$empty$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Sin señales por ahora'
	String get title => 'Sin señales por ahora';

	/// es: 'Conéctate a la Wi-Fi del anfitrión o pídele que te muestre su QR.'
	String get message => 'Conéctate a la Wi-Fi del anfitrión o pídele que te muestre su QR.';

	/// es: 'La búsqueda sigue activa'
	String get searching => 'La búsqueda sigue activa';

	/// es: 'La búsqueda falló · reintentando'
	String get failed => 'La búsqueda falló · reintentando';
}

// Path: lobby.offline
class Translations$lobby$offline$es {
	Translations$lobby$offline$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Sin Wi-Fi por ahora'
	String get title => 'Sin Wi-Fi por ahora';

	/// es: 'Las frecus cercanas aparecen al conectarte a una Wi-Fi. Por internet, escanea el QR del anfitrión.'
	String get message => 'Las frecus cercanas aparecen al conectarte a una Wi-Fi. Por internet, escanea el QR del anfitrión.';

	/// es: 'Abrir ajustes de Wi-Fi'
	String get openSettings => 'Abrir ajustes de Wi-Fi';
}

// Path: lobby.newRoom
class Translations$lobby$newRoom$es {
	Translations$lobby$newRoom$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Atrás'
	String get back => 'Atrás';

	/// es: 'Paso $current de $total'
	String step({required Object current, required Object total}) => 'Paso ${current} de ${total}';

	late final Translations$lobby$newRoom$reach$es reach = Translations$lobby$newRoom$reach$es.internal(_root);
	late final Translations$lobby$newRoom$guide$es guide = Translations$lobby$newRoom$guide$es.internal(_root);
	late final Translations$lobby$newRoom$network$es network = Translations$lobby$newRoom$network$es.internal(_root);

	/// es: 'Nueva frecu'
	String get title => 'Nueva frecu';

	/// es: 'Tu frecu suena en'
	String get soundsIn => 'Tu frecu suena en';

	/// es: 'Abierta a las $time'
	String openedAt({required Object time}) => 'Abierta a las ${time}';

	/// es: 'Nombre de la frecu'
	String get name => 'Nombre de la frecu';

	/// es: 'Ej. Ruta del domingo'
	String get nameHint => 'Ej. Ruta del domingo';

	/// es: 'Frecu de $name'
	String defaultName({required Object name}) => 'Frecu de ${name}';

	/// es: 'Mi frecu'
	String get untitled => 'Mi frecu';

	/// es: 'Código de acceso'
	String get code => 'Código de acceso';

	/// es: '4 dígitos'
	String get codeDigits => '4 dígitos';

	/// es: 'Generar otro'
	String get regenerate => 'Generar otro';

	/// es: 'Compártelo solo con tu grupo: evita que se unan desconocidos de la misma red.'
	String get codeHelp => 'Compártelo solo con tu grupo: evita que se unan desconocidos de la misma red.';

	/// es: 'El enlace y el QR ya lo incluyen: compártelos solo con tu grupo.'
	String get codeHelpInternet => 'El enlace y el QR ya lo incluyen: compártelos solo con tu grupo.';

	/// es: 'Abrir frecu'
	String get open => 'Abrir frecu';

	/// es: 'Reloj de quintas: $time, $note'
	String clockLabel({required Object time, required Object note}) => 'Reloj de quintas: ${time}, ${note}';
}

// Path: room.network
class Translations$room$network$es {
	Translations$room$network$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'La red de la frecu se apagó.'
	String get lostTitle => 'La red de la frecu se apagó.';

	/// es: 'Tu grupo se desconectó. Créala de nuevo y vuelve a mostrar el QR.'
	String get lostMessage => 'Tu grupo se desconectó. Créala de nuevo y vuelve a mostrar el QR.';

	/// es: 'Crear la red de nuevo'
	String get recreate => 'Crear la red de nuevo';

	/// es: 'Creando la red…'
	String get recreating => 'Creando la red…';

	/// es: 'No se pudo crear la red.'
	String get failedTitle => 'No se pudo crear la red.';

	/// es: 'Apaga tu zona Wi-Fi si está encendida y vuelve a intentarlo.'
	String get failedMessage => 'Apaga tu zona Wi-Fi si está encendida y vuelve a intentarlo.';
}

// Path: room.noteChip
class Translations$room$noteChip$es {
	Translations$room$noteChip$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: '$value Hz'
	String hz({required Object value}) => '${value} Hz';

	/// es: 'Nota $note, $hz Hz'
	String label({required Object note, required Object hz}) => 'Nota ${note}, ${hz} Hz';
}

// Path: room.mesh
class Translations$room$mesh$es {
	Translations$room$mesh$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Tú'
	String get you => 'Tú';

	/// es: 'Tú · anfitrión'
	String get youHost => 'Tú · anfitrión';

	/// es: 'Al aire'
	String get onAir => 'Al aire';

	/// es: 'Conectando'
	String get connecting => 'Conectando';

	/// es: 'Reconectando'
	String get reconnecting => 'Reconectando';

	/// es: 'Señal débil'
	String get weak => 'Señal débil';

	/// es: 'Por internet'
	String get internet => 'Por internet';

	/// es: 'Sin audio'
	String get noAudio => 'Sin audio';

	/// es: 'Navegador'
	String get browser => 'Navegador';

	/// es: '$name entró desde el navegador'
	String browserJoined({required Object name}) => '${name} entró desde el navegador';

	/// es: 'Libre'
	String get free => 'Libre';

	/// es: 'Invitar'
	String get invite => 'Invitar';
}

// Path: room.header
class Translations$room$header$es {
	Translations$room$header$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Eres el anfitrión'
	String get youAreHost => 'Eres el anfitrión';

	/// es: 'Llevas la frecu'
	String get carrying => 'Llevas la frecu';

	/// es: 'Por internet'
	String get internetTag => 'Por internet';

	/// es: 'Anfitrión · $name'
	String hostedBy({required Object name}) => 'Anfitrión · ${name}';

	/// es: 'Invitar'
	String get invite => 'Invitar';
}

// Path: room.sheets
class Translations$room$sheets$es {
	Translations$room$sheets$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Cerrar'
	String get close => 'Cerrar';

	late final Translations$room$sheets$invite$es invite = Translations$room$sheets$invite$es.internal(_root);
	late final Translations$room$sheets$route$es route = Translations$room$sheets$route$es.internal(_root);
	late final Translations$room$sheets$leave$es leave = Translations$room$sheets$leave$es.internal(_root);
}

// Path: room.handover
class Translations$room$handover$es {
	Translations$room$handover$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: '¿Qué pasa con la frecu?'
	String get leaveTitle => '¿Qué pasa con la frecu?';

	/// es: 'Llevas la frecu y hay una persona más.'
	String get leaveOne => 'Llevas la frecu y hay una persona más.';

	/// es: 'Llevas la frecu y hay $count personas más.'
	String leaveMany({required Object count}) => 'Llevas la frecu y hay ${count} personas más.';

	/// es: 'Que siga sin mí'
	String get keep => 'Que siga sin mí';

	/// es: 'Pasas la frecu a otra persona y sales. Los demás siguen hablando.'
	String get keepDetail => 'Pasas la frecu a otra persona y sales. Los demás siguen hablando.';

	/// es: 'Cerrarla para todos'
	String get close => 'Cerrarla para todos';

	/// es: 'La frecu se cierra y todos salen.'
	String get closeDetail => 'La frecu se cierra y todos salen.';

	/// es: 'Seguir'
	String get next => 'Seguir';

	/// es: 'Cancelar'
	String get cancel => 'Cancelar';

	/// es: '¿Quién lleva la frecu?'
	String get pickTitle => '¿Quién lleva la frecu?';

	/// es: 'Esa persona muestra el QR y decide cuándo cerrarla.'
	String get pickMessage => 'Esa persona muestra el QR y decide cuándo cerrarla.';

	/// es: 'Lleva más tiempo · sugerida'
	String get suggested => 'Lleva más tiempo · sugerida';

	/// es: 'Desde las $time'
	String since({required Object time}) => 'Desde las ${time}';

	/// es: 'Pasar a $name y salir'
	String pass({required Object name}) => 'Pasar a ${name} y salir';

	/// es: '$previous salió · $name lleva ahora la frecu'
	String left({required Object previous, required Object name}) => '${previous} salió · ${name} lleva ahora la frecu';

	/// es: '$previous se desconectó · $name lleva ahora la frecu'
	String lost({required Object previous, required Object name}) => '${previous} se desconectó · ${name} lleva ahora la frecu';

	/// es: '$name lleva ahora la frecu'
	String taken({required Object name}) => '${name} lleva ahora la frecu';

	/// es: 'Volviste como invitado · $name lleva la frecu'
	String backAsGuest({required Object name}) => 'Volviste como invitado · ${name} lleva la frecu';

	/// es: 'Ahora llevas la frecu.'
	String get heirTitle => 'Ahora llevas la frecu.';

	/// es: '$name te la pasó al salir.'
	String heirLeft({required Object name}) => '${name} te la pasó al salir.';

	/// es: '$name se desconectó.'
	String heirLost({required Object name}) => '${name} se desconectó.';

	/// es: 'Mostrar el QR'
	String get showQr => 'Mostrar el QR';

	/// es: 'Cerrar aviso'
	String get dismiss => 'Cerrar aviso';
}

// Path: room.closure
class Translations$room$closure$es {
	Translations$room$closure$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Fuera del aire'
	String get offAir => 'Fuera del aire';

	/// es: '$note · fuera del aire'
	String noteOffAir({required Object note}) => '${note} · fuera del aire';

	/// es: 'Fin de la transmisión'
	String get title => 'Fin de la transmisión';

	/// es: 'Cerraste la frecu. Todos los participantes fueron desconectados.'
	String get host => 'Cerraste la frecu. Todos los participantes fueron desconectados.';

	/// es: 'El anfitrión cerró la frecu. Puedes unirte a otra cuando quieras.'
	String get peer => 'El anfitrión cerró la frecu. Puedes unirte a otra cuando quieras.';

	/// es: 'Se perdió la señal del anfitrión. Puedes unirte a otra cuando quieras.'
	String get lost => 'Se perdió la señal del anfitrión. Puedes unirte a otra cuando quieras.';

	/// es: 'Se perdió la red del anfitrión y no volvió. Puedes unirte a otra cuando quieras.'
	String get lostNetwork => 'Se perdió la red del anfitrión y no volvió. Puedes unirte a otra cuando quieras.';

	/// es: 'Duración'
	String get duration => 'Duración';

	/// es: 'Personas'
	String get people => 'Personas';

	/// es: 'Nota'
	String get note => 'Nota';

	/// es: 'Volver al inicio'
	String get home => 'Volver al inicio';
}

// Path: room.talk
class Translations$room$talk$es {
	Translations$room$talk$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'PTT'
	String get modePtt => 'PTT';

	/// es: 'Abierto'
	String get modeOpen => 'Abierto';

	late final Translations$room$talk$core$es core = Translations$room$talk$core$es.internal(_root);
	late final Translations$room$talk$hint$es hint = Translations$room$talk$hint$es.internal(_root);
	late final Translations$room$talk$island$es island = Translations$room$talk$island$es.internal(_root);
	late final Translations$room$talk$echo$es echo = Translations$room$talk$echo$es.internal(_root);
	late final Translations$room$talk$mic$es mic = Translations$room$talk$mic$es.internal(_root);
}

// Path: room.notification
class Translations$room$notification$es {
	Translations$room$notification$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Frecu en segundo plano'
	String get channelName => 'Frecu en segundo plano';

	/// es: 'Mantiene activa la conexión de Frecu con la pantalla apagada.'
	String get channelDescription => 'Mantiene activa la conexión de Frecu con la pantalla apagada.';

	/// es: 'Frecu activa'
	String get title => 'Frecu activa';

	/// es: 'Conectado'
	String get connected => 'Conectado';

	/// es: 'Reconectando…'
	String get reconnecting => 'Reconectando…';

	/// es: 'Salir de la frecu'
	String get leave => 'Salir de la frecu';

	/// es: 'Cerrar la frecu'
	String get close => 'Cerrar la frecu';

	/// es: 'Hablar'
	String get talk => 'Hablar';

	/// es: 'Cortar'
	String get cut => 'Cortar';

	/// es: 'Silenciarme'
	String get mute => 'Silenciarme';

	/// es: 'Activar micrófono'
	String get unmute => 'Activar micrófono';

	/// es: 'Salida de audio: $route'
	String route({required Object route}) => 'Salida de audio: ${route}';

	/// es: 'SOS · $where'
	String sos({required Object where}) => 'SOS · ${where}';

	/// es: '$distance hacia el $direction'
	String towards({required Object distance, required Object direction}) => '${distance} hacia el ${direction}';

	/// es: 'Voy en camino'
	String get sosGo => 'Voy en camino';

	/// es: 'Entendido'
	String get sosAck => 'Entendido';
}

// Path: permissions.welcome
class Translations$permissions$welcome$es {
	Translations$permissions$welcome$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Sin internet · sin cobertura'
	String get kicker => 'Sin internet · sin cobertura';

	/// es: 'Todo tu grupo en la misma frecu.'
	String get title => 'Todo tu grupo en la misma frecu.';

	/// es: 'Habla en tiempo real con hasta 6 personas cerca de ti. Solo necesitan compartir una red Wi-Fi.'
	String get message => 'Habla en tiempo real con hasta 6 personas cerca de ti. Solo necesitan compartir una red Wi-Fi.';

	/// es: 'Empezar'
	String get start => 'Empezar';
}

// Path: permissions.name
class Translations$permissions$name$es {
	Translations$permissions$name$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: '¿Cómo te llamamos?'
	String get title => '¿Cómo te llamamos?';

	/// es: 'Así te verán y escucharán en cada frecu.'
	String get message => 'Así te verán y escucharán en cada frecu.';

	/// es: 'Tu firma de señal · nace de tu nombre'
	String get signature => 'Tu firma de señal · nace de tu nombre';

	/// es: 'Nombre visible'
	String get label => 'Nombre visible';

	/// es: 'Tu nombre'
	String get hint => 'Tu nombre';

	/// es: 'Puedes cambiarlo cuando quieras en Ajustes.'
	String get help => 'Puedes cambiarlo cuando quieras en Ajustes.';

	/// es: 'Usa como máximo $max caracteres.'
	String tooLong({required Object max}) => 'Usa como máximo ${max} caracteres.';

	/// es: 'No se pudo guardar tu nombre. Inténtalo de nuevo.'
	String get saveError => 'No se pudo guardar tu nombre. Inténtalo de nuevo.';

	/// es: 'Continuar'
	String get next => 'Continuar';
}

// Path: permissions.status
class Translations$permissions$status$es {
	Translations$permissions$status$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Pendiente'
	String get pending => 'Pendiente';

	/// es: 'Concedido'
	String get granted => 'Concedido';

	/// es: 'Denegado'
	String get denied => 'Denegado';
}

// Path: settings.editName
class Translations$settings$editName$es {
	Translations$settings$editName$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Tu nombre'
	String get title => 'Tu nombre';

	/// es: 'Así te verán y escucharán en cada frecu.'
	String get message => 'Así te verán y escucharán en cada frecu.';

	/// es: 'Escribe tu nombre'
	String get hint => 'Escribe tu nombre';

	/// es: 'Guardar'
	String get save => 'Guardar';

	/// es: 'Usa como máximo $max caracteres.'
	String tooLong({required Object max}) => 'Usa como máximo ${max} caracteres.';

	/// es: 'No se pudo guardar el nombre. Intenta otra vez.'
	String get saveError => 'No se pudo guardar el nombre. Intenta otra vez.';
}

// Path: settings.talkMode
class Translations$settings$talkMode$es {
	Translations$settings$talkMode$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'PTT'
	String get pushToTalk => 'PTT';

	/// es: 'Abierto'
	String get openMic => 'Abierto';
}

// Path: settings.language
class Translations$settings$language$es {
	Translations$settings$language$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Idioma'
	String get title => 'Idioma';

	/// es: 'Auto usa el idioma del teléfono.'
	String get message => 'Auto usa el idioma del teléfono.';

	/// es: 'Auto'
	String get auto => 'Auto';

	/// es: 'Sigue al teléfono'
	String get autoHelp => 'Sigue al teléfono';

	/// es: 'Auto · $language'
	String autoValue({required Object language}) => 'Auto · ${language}';

	/// es: 'Español'
	String get es => 'Español';

	/// es: 'English'
	String get en => 'English';
}

// Path: settings.permissions
class Translations$settings$permissions$es {
	Translations$settings$permissions$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Permisos'
	String get title => 'Permisos';

	/// es: 'Micrófono, red local, notificaciones'
	String get subtitle => 'Micrófono, red local, notificaciones';

	/// es: '$granted/$total'
	String count({required Object granted, required Object total}) => '${granted}/${total}';
}

// Path: settings.adsPrivacy
class Translations$settings$adsPrivacy$es {
	Translations$settings$adsPrivacy$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Privacidad de anuncios'
	String get title => 'Privacidad de anuncios';

	/// es: 'Cambia lo que aceptaste sobre los anuncios.'
	String get subtitle => 'Cambia lo que aceptaste sobre los anuncios.';
}

// Path: settings.windFilter
class Translations$settings$windFilter$es {
	Translations$settings$windFilter$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Filtro de viento'
	String get title => 'Filtro de viento';

	/// es: 'Quita el retumbo del viento y del motor en moto o bici.'
	String get subtitle => 'Quita el retumbo del viento y del motor en moto o bici.';
}

// Path: settings.earpieceOnRaise
class Translations$settings$earpieceOnRaise$es {
	Translations$settings$earpieceOnRaise$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Auricular al acercar'
	String get title => 'Auricular al acercar';

	/// es: 'Si te llevas el teléfono a la oreja, el audio pasa al auricular.'
	String get subtitle => 'Si te llevas el teléfono a la oreja, el audio pasa al auricular.';
}

// Path: settings.volumePtt
class Translations$settings$volumePtt$es {
	Translations$settings$volumePtt$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Hablar con el botón de volumen'
	String get title => 'Hablar con el botón de volumen';

	/// es: 'Mantén pulsado para hablar. Con la pantalla apagada, pulsa para empezar y otra vez para terminar.'
	String get subtitle => 'Mantén pulsado para hablar. Con la pantalla apagada, pulsa para empezar y otra vez para terminar.';
}

// Path: settings.lockScreenControls
class Translations$settings$lockScreenControls$es {
	Translations$settings$lockScreenControls$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Controles en pantalla bloqueada'
	String get title => 'Controles en pantalla bloqueada';

	/// es: 'Permite hablar y silenciar sin desbloquear el teléfono.'
	String get subtitle => 'Permite hablar y silenciar sin desbloquear el teléfono.';
}

// Path: settings.vibration
class Translations$settings$vibration$es {
	Translations$settings$vibration$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Vibración'
	String get title => 'Vibración';

	/// es: 'Al transmitir, cuando alguien empieza a hablar y si se pierde la conexión.'
	String get subtitle => 'Al transmitir, cuando alguien empieza a hablar y si se pierde la conexión.';
}

// Path: settings.themeMode
class Translations$settings$themeMode$es {
	Translations$settings$themeMode$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Auto'
	String get auto => 'Auto';

	/// es: 'Claro'
	String get light => 'Claro';

	/// es: 'Oscuro'
	String get dark => 'Oscuro';
}

// Path: messages.kinds
class Translations$messages$kinds$es {
	Translations$messages$kinds$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Me quedé atrás'
	String get behind => 'Me quedé atrás';

	/// es: 'Parada en la próxima'
	String get stop => 'Parada en la próxima';

	/// es: 'Necesito combustible'
	String get fuel => 'Necesito combustible';

	/// es: 'Todo bien'
	String get ok => 'Todo bien';

	/// es: 'Voy en camino'
	String get onMyWay => 'Voy en camino';

	/// es: 'SOS'
	String get sos => 'SOS';
}

// Path: messages.sos
class Translations$messages$sos$es {
	Translations$messages$sos$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'SOS'
	String get kicker => 'SOS';

	/// es: '$name necesita ayuda'
	String title({required Object name}) => '${name} necesita ayuda';

	/// es: 'Avisa al grupo si vas hacia allá. La alarma sigue hasta que la atiendas.'
	String get body => 'Avisa al grupo si vas hacia allá. La alarma sigue hasta que la atiendas.';

	/// es: 'Voy en camino'
	String get onMyWay => 'Voy en camino';

	/// es: 'Entendido'
	String get dismiss => 'Entendido';
}

// Path: location.share
class Translations$location$share$es {
	Translations$location$share$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Compartir mi ubicación'
	String get title => 'Compartir mi ubicación';

	/// es: 'Tu grupo ve a qué distancia y hacia dónde estás.'
	String get on => 'Tu grupo ve a qué distancia y hacia dónde estás.';

	/// es: 'Apagado. Tu grupo no ve dónde estás.'
	String get off => 'Apagado. Tu grupo no ve dónde estás.';
}

// Path: location.compass
class Translations$location$compass$es {
	Translations$location$compass$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'N'
	String get n => 'N';

	/// es: 'NE'
	String get ne => 'NE';

	/// es: 'E'
	String get e => 'E';

	/// es: 'SE'
	String get se => 'SE';

	/// es: 'S'
	String get s => 'S';

	/// es: 'SO'
	String get sw => 'SO';

	/// es: 'O'
	String get w => 'O';

	/// es: 'NO'
	String get nw => 'NO';
}

// Path: location.compassLong
class Translations$location$compassLong$es {
	Translations$location$compassLong$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'norte'
	String get n => 'norte';

	/// es: 'noreste'
	String get ne => 'noreste';

	/// es: 'este'
	String get e => 'este';

	/// es: 'sureste'
	String get se => 'sureste';

	/// es: 'sur'
	String get s => 'sur';

	/// es: 'suroeste'
	String get sw => 'suroeste';

	/// es: 'oeste'
	String get w => 'oeste';

	/// es: 'noroeste'
	String get nw => 'noroeste';
}

// Path: shareAudio.sheet
class Translations$shareAudio$sheet$es {
	Translations$shareAudio$sheet$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Para toda la frecu'
	String get kicker => 'Para toda la frecu';

	/// es: 'Compartir audio'
	String get title => 'Compartir audio';

	/// es: 'Tu grupo oye lo que suena en tu teléfono, como el navegador o un video. Tu voz sigue igual, con el botón.'
	String get message => 'Tu grupo oye lo que suena en tu teléfono, como el navegador o un video. Tu voz sigue igual, con el botón.';

	/// es: 'Navegador, videos, juegos y la mayoría de apps'
	String get shared => 'Navegador, videos, juegos y la mayoría de apps';

	/// es: 'Apps que lo bloquean, como Spotify o Netflix: llegan en silencio'
	String get blocked => 'Apps que lo bloquean, como Spotify o Netflix: llegan en silencio';

	/// es: 'Llamadas, notificaciones y las voces de la frecu'
	String get notShared => 'Llamadas, notificaciones y las voces de la frecu';

	/// es: 'Compartir audio'
	String get start => 'Compartir audio';

	/// es: 'Android te pedirá permiso cada vez'
	String get permission => 'Android te pedirá permiso cada vez';

	/// es: '$name ya está compartiendo audio.'
	String busyTitle({required Object name}) => '${name} ya está compartiendo audio.';

	/// es: 'Cuando termine podrás compartir el tuyo.'
	String get busyMessage => 'Cuando termine podrás compartir el tuyo.';
}

// Path: shareAudio.strip
class Translations$shareAudio$strip$es {
	Translations$shareAudio$strip$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Compartes el audio'
	String get mine => 'Compartes el audio';

	/// es: '$time · 1 persona'
	String mineOne({required Object time}) => '${time} · 1 persona';

	/// es: '$time · $count personas'
	String mineMany({required Object time, required Object count}) => '${time} · ${count} personas';

	/// es: 'Baja mientras alguien habla'
	String get ducked => 'Baja mientras alguien habla';

	/// es: 'Audio de $name'
	String theirs({required Object name}) => 'Audio de ${name}';

	/// es: 'Volumen del audio de $name'
	String volume({required Object name}) => 'Volumen del audio de ${name}';

	/// es: 'Silenciar'
	String get mute => 'Silenciar';

	/// es: 'Activar'
	String get unmute => 'Activar';

	/// es: 'Gratis · quedan $time'
	String freeLeft({required Object time}) => 'Gratis · quedan ${time}';

	/// es: 'Quedan $time de 30 min'
	String freeLow({required Object time}) => 'Quedan ${time} de 30 min';
}

// Path: shareAudio.limit
class Translations$shareAudio$limit$es {
	Translations$shareAudio$limit$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Compartir audio'
	String get kicker => 'Compartir audio';

	/// es: 'Se acabaron los 30 min gratis'
	String get title => 'Se acabaron los 30 min gratis';

	/// es: 'El audio compartido de esta frecu llegó al límite gratis. Con Pro lo compartes sin límite, y también quien esté en tus frecus.'
	String get host => 'El audio compartido de esta frecu llegó al límite gratis. Con Pro lo compartes sin límite, y también quien esté en tus frecus.';

	/// es: 'El audio compartido de esta frecu llegó al límite gratis. Si $name, quien abrió la frecu, tiene Pro, no hay límite para nadie.'
	String guest({required Object name}) => 'El audio compartido de esta frecu llegó al límite gratis. Si ${name}, quien abrió la frecu, tiene Pro, no hay límite para nadie.';

	/// es: 'Ver Frecu Pro'
	String get seePro => 'Ver Frecu Pro';

	/// es: 'Ahora no'
	String get notNow => 'Ahora no';

	/// es: 'Entendido'
	String get ok => 'Entendido';

	/// es: 'El audio de $name terminó: llegó a los 30 min gratis de esta frecu'
	String ended({required Object name}) => 'El audio de ${name} terminó: llegó a los 30 min gratis de esta frecu';
}

// Path: shareAudio.island
class Translations$shareAudio$island$es {
	Translations$shareAudio$island$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Compartes audio · $time'
	String mine({required Object time}) => 'Compartes audio · ${time}';

	/// es: '$name comparte audio'
	String theirs({required Object name}) => '${name} comparte audio';
}

// Path: shareAudio.mesh
class Translations$shareAudio$mesh$es {
	Translations$shareAudio$mesh$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Tú · compartes audio'
	String get mine => 'Tú · compartes audio';

	/// es: 'Comparte audio'
	String get theirs => 'Comparte audio';
}

// Path: lobby.join.bluetooth
class Translations$lobby$join$bluetooth$es {
	Translations$lobby$join$bluetooth$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Por Bluetooth'
	String get via => 'Por Bluetooth';

	/// es: 'Aún no estás en su Wi-Fi: al poner el código te conectamos.'
	String get hint => 'Aún no estás en su Wi-Fi: al poner el código te conectamos.';

	/// es: 'El anfitrión no responde por Bluetooth.'
	String get unreachable => 'El anfitrión no responde por Bluetooth.';

	/// es: 'Acércate a su teléfono e intenta otra vez.'
	String get unreachableHint => 'Acércate a su teléfono e intenta otra vez.';
}

// Path: lobby.join.link
class Translations$lobby$join$link$es {
	Translations$lobby$join$link$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Esa frecu ya no está al aire.'
	String get offAir => 'Esa frecu ya no está al aire.';

	/// es: 'No se pudo abrir el enlace. Revisa que tengas internet.'
	String get unreachable => 'No se pudo abrir el enlace. Revisa que tengas internet.';

	/// es: 'Al enlace le falta el código de la frecu.'
	String get missingCode => 'Al enlace le falta el código de la frecu.';
}

// Path: lobby.join.wifi
class Translations$lobby$join$wifi$es {
	Translations$lobby$join$wifi$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Red $ssid'
	String network({required Object ssid}) => 'Red ${ssid}';

	/// es: 'Primero conectamos tu teléfono a la red de la frecu.'
	String get message => 'Primero conectamos tu teléfono a la red de la frecu.';

	/// es: 'Para entrar a esta frecu, tu teléfono tiene que estar en su red.'
	String get needed => 'Para entrar a esta frecu, tu teléfono tiene que estar en su red.';

	/// es: 'Conectando a la Wi-Fi «$ssid»…'
	String connecting({required Object ssid}) => 'Conectando a la Wi-Fi «${ssid}»…';

	/// es: 'Tu teléfono te pedirá confirmar la red.'
	String get confirmHint => 'Tu teléfono te pedirá confirmar la red.';

	/// es: 'No te conectaste a la red.'
	String get declinedTitle => 'No te conectaste a la red.';

	/// es: 'Se canceló el aviso del sistema.'
	String get declinedMessage => 'Se canceló el aviso del sistema.';

	/// es: 'No encontramos la red «$ssid».'
	String notFoundTitle({required Object ssid}) => 'No encontramos la red «${ssid}».';

	/// es: 'Acércate al anfitrión y revisa que la frecu siga abierta.'
	String get notFoundMessage => 'Acércate al anfitrión y revisa que la frecu siga abierta.';

	/// es: 'No pudimos conectarte a la red.'
	String get failedTitle => 'No pudimos conectarte a la red.';

	/// es: 'Vuelve a intentarlo o conéctate a mano.'
	String get failedMessage => 'Vuelve a intentarlo o conéctate a mano.';

	/// es: 'Abre Ajustes › Wi-Fi, elige esta red y escribe la clave. Luego vuelve a Frecu.'
	String get manualMessage => 'Abre Ajustes › Wi-Fi, elige esta red y escribe la clave. Luego vuelve a Frecu.';

	/// es: 'Este teléfono no se conecta solo a la red. Hazlo desde Ajustes › Wi-Fi con estos datos y vuelve a Frecu.'
	String get manualOld => 'Este teléfono no se conecta solo a la red. Hazlo desde Ajustes › Wi-Fi con estos datos y vuelve a Frecu.';

	/// es: 'Red'
	String get networkLabel => 'Red';

	/// es: 'Clave'
	String get keyLabel => 'Clave';

	/// es: 'Red abierta, sin clave'
	String get noKey => 'Red abierta, sin clave';

	/// es: 'Copiar'
	String get copy => 'Copiar';

	/// es: 'Clave copiada'
	String get copied => 'Clave copiada';

	/// es: 'Reintentar'
	String get retry => 'Reintentar';

	/// es: 'Conectarme a mano'
	String get manual => 'Conectarme a mano';

	/// es: 'Abrir Wi-Fi'
	String get openWifi => 'Abrir Wi-Fi';

	/// es: 'Ya me conecté'
	String get done => 'Ya me conecté';
}

// Path: lobby.join.pin
class Translations$lobby$join$pin$es {
	Translations$lobby$join$pin$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Ingresa el código de acceso. Pídeselo al anfitrión.'
	String get message => 'Ingresa el código de acceso. Pídeselo al anfitrión.';

	/// es: 'Se envía al completar los 4 dígitos'
	String get autoSend => 'Se envía al completar los 4 dígitos';

	/// es: 'Verificando con el anfitrión…'
	String get checking => 'Verificando con el anfitrión…';

	/// es: 'Código correcto · entrando'
	String get correct => 'Código correcto · entrando';

	/// es: 'Borrar'
	String get delete => 'Borrar';

	/// es: 'Entrarás como'
	String get joiningAs => 'Entrarás como';
}

// Path: lobby.join.ip
class Translations$lobby$join$ip$es {
	Translations$lobby$join$ip$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Conexión manual'
	String get kicker => 'Conexión manual';

	/// es: 'Úsalo si la frecu no aparece en la lista.'
	String get message => 'Úsalo si la frecu no aparece en la lista.';

	/// es: 'IP del anfitrión'
	String get host => 'IP del anfitrión';

	/// es: 'Sin respuesta en el puerto $port'
	String noAnswer({required Object port}) => 'Sin respuesta en el puerto ${port}';

	/// es: 'Escribe una IP como $ip.'
	String invalid({required Object ip}) => 'Escribe una IP como ${ip}.';

	/// es: 'Conectar'
	String get connect => 'Conectar';
}

// Path: lobby.join.scan
class Translations$lobby$join$scan$es {
	Translations$lobby$join$scan$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Escanear invitación'
	String get title => 'Escanear invitación';

	/// es: 'QR de la frecu'
	String get subtitle => 'QR de la frecu';

	/// es: 'Atrás'
	String get back => 'Atrás';

	/// es: 'Linterna'
	String get torch => 'Linterna';

	/// es: 'Apunta al QR que muestra el anfitrión en su teléfono.'
	String get hint => 'Apunta al QR que muestra el anfitrión en su teléfono.';

	/// es: 'Este QR no es una invitación de Frecu.'
	String get invalid => 'Este QR no es una invitación de Frecu.';

	/// es: 'Elegir imagen'
	String get pickImage => 'Elegir imagen';

	/// es: 'No hay ningún QR en esa imagen.'
	String get noQrInImage => 'No hay ningún QR en esa imagen.';

	/// es: 'No se pudo leer la imagen.'
	String get imageUnreadable => 'No se pudo leer la imagen.';

	/// es: 'Frecu encontrada'
	String get found => 'Frecu encontrada';

	/// es: 'Frecu encontrada · por internet'
	String get foundInternet => 'Frecu encontrada · por internet';

	/// es: 'Frecu sin nota'
	String get noNote => 'Frecu sin nota';

	/// es: 'Unirme'
	String get join => 'Unirme';

	/// es: 'Escanear otro QR'
	String get another => 'Escanear otro QR';

	late final Translations$lobby$join$scan$camera$es camera = Translations$lobby$join$scan$camera$es.internal(_root);
}

// Path: lobby.newRoom.reach
class Translations$lobby$newRoom$reach$es {
	Translations$lobby$newRoom$reach$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: '¿Cómo se une tu grupo?'
	String get title => '¿Cómo se une tu grupo?';

	/// es: 'Se elige una vez. La frecu no mezcla las dos formas.'
	String get message => 'Se elige una vez. La frecu no mezcla las dos formas.';

	/// es: 'Local'
	String get local => 'Local';

	/// es: 'Todos conectados a la misma Wi-Fi: la que crea tu teléfono o una que ya tengan, como la de la casa o la oficina. Sin internet y sin gastar datos.'
	String get localDetail => 'Todos conectados a la misma Wi-Fi: la que crea tu teléfono o una que ya tengan, como la de la casa o la oficina. Sin internet y sin gastar datos.';

	/// es: 'Por internet'
	String get internet => 'Por internet';

	/// es: 'Desde cualquier lugar, con el QR o el enlace. Usa datos móviles.'
	String get internetDetail => 'Desde cualquier lugar, con el QR o el enlace. Usa datos móviles.';

	/// es: 'Necesitas internet para crearla. Conéctate a una Wi-Fi con internet o activa tus datos.'
	String get internetOffline => 'Necesitas internet para crearla. Conéctate a una Wi-Fi con internet o activa tus datos.';

	/// es: 'Esta versión de Frecu no crea frecus por internet.'
	String get internetUnavailable => 'Esta versión de Frecu no crea frecus por internet.';

	/// es: 'Seguir'
	String get kContinue => 'Seguir';
}

// Path: lobby.newRoom.guide
class Translations$lobby$newRoom$guide$es {
	Translations$lobby$newRoom$guide$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Guardarla para invitar por Bluetooth'
	String get saveForBluetooth => 'Guardarla para invitar por Bluetooth';

	/// es: 'Zona Wi-Fi guardada · editar'
	String get savedForBluetooth => 'Zona Wi-Fi guardada · editar';

	late final Translations$lobby$newRoom$guide$hotspotSheet$es hotspotSheet = Translations$lobby$newRoom$guide$hotspotSheet$es.internal(_root);

	/// es: 'Prepara la red'
	String get title => 'Prepara la red';

	/// es: 'Activa tu punto de acceso'
	String get heading => 'Activa tu punto de acceso';

	/// es: 'Tu teléfono será la antena del grupo.'
	String get message => 'Tu teléfono será la antena del grupo.';

	/// es: 'Android'
	String get android => 'Android';

	/// es: 'iPhone'
	String get iphone => 'iPhone';

	List<HotspotStep> get androidSteps => [
		Translations$lobby$newRoom$guide$androidSteps$0$es.internal(_root),
		Translations$lobby$newRoom$guide$androidSteps$1$es.internal(_root),
		Translations$lobby$newRoom$guide$androidSteps$2$es.internal(_root),
	];
	List<HotspotStep> get iphoneSteps => [
		Translations$lobby$newRoom$guide$iphoneSteps$0$es.internal(_root),
		Translations$lobby$newRoom$guide$iphoneSteps$1$es.internal(_root),
		Translations$lobby$newRoom$guide$iphoneSteps$2$es.internal(_root),
	];

	/// es: 'Ya está activo'
	String get ready => 'Ya está activo';

	/// es: 'Ya estamos en la misma Wi-Fi'
	String get sameWifi => 'Ya estamos en la misma Wi-Fi';

	/// es: 'Abrir ajustes de zona Wi-Fi'
	String get openSettings => 'Abrir ajustes de zona Wi-Fi';

	/// es: 'Abrir Ajustes'
	String get openSettingsIphone => 'Abrir Ajustes';
}

// Path: lobby.newRoom.network
class Translations$lobby$newRoom$network$es {
	Translations$lobby$newRoom$network$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Frecu crea la red'
	String get heading => 'Frecu crea la red';

	/// es: 'Tu teléfono será la antena del grupo. Sin internet y sin gastar tus datos.'
	String get message => 'Tu teléfono será la antena del grupo. Sin internet y sin gastar tus datos.';

	/// es: 'Tu red está al aire'
	String get readyHeading => 'Tu red está al aire';

	/// es: 'Ahora ponle nombre y código a tu frecu.'
	String get readyMessage => 'Ahora ponle nombre y código a tu frecu.';

	List<HotspotStep> get steps => [
		Translations$lobby$newRoom$network$steps$0$es.internal(_root),
		Translations$lobby$newRoom$network$steps$1$es.internal(_root),
		Translations$lobby$newRoom$network$steps$2$es.internal(_root),
	];

	/// es: 'Crear la red'
	String get create => 'Crear la red';

	/// es: 'Creando la red…'
	String get creating => 'Creando la red…';

	/// es: 'Tarda unos segundos.'
	String get creatingHint => 'Tarda unos segundos.';

	/// es: 'Cancelar'
	String get cancel => 'Cancelar';

	/// es: 'Prefiero mi zona Wi-Fi'
	String get useHotspot => 'Prefiero mi zona Wi-Fi';

	/// es: 'Seguir con mi zona Wi-Fi'
	String get keepHotspot => 'Seguir con mi zona Wi-Fi';

	/// es: 'Seguir'
	String get kContinue => 'Seguir';

	/// es: 'Reintentar'
	String get retry => 'Reintentar';

	/// es: 'Red de la frecu'
	String get label => 'Red de la frecu';

	/// es: 'La clave viaja en el QR'
	String get keyInQr => 'La clave viaja en el QR';

	/// es: 'Al aire'
	String get onAir => 'Al aire';

	/// es: 'Tu zona Wi-Fi está encendida.'
	String get hotspotOnTitle => 'Tu zona Wi-Fi está encendida.';

	/// es: 'Android no deja crear otra red a la vez. Apágala y reintenta, o sigue con ella: tu grupo se une a tu zona Wi-Fi como hoy.'
	String get hotspotOnMessage => 'Android no deja crear otra red a la vez. Apágala y reintenta, o sigue con ella: tu grupo se une a tu zona Wi-Fi como hoy.';

	/// es: 'Abrir ajustes de la zona Wi-Fi'
	String get hotspotOnAction => 'Abrir ajustes de la zona Wi-Fi';

	/// es: 'Falta el permiso de dispositivos cercanos.'
	String get nearbyDeniedTitle => 'Falta el permiso de dispositivos cercanos.';

	/// es: 'Android lo exige para crear la red.'
	String get nearbyDeniedMessage => 'Android lo exige para crear la red.';

	/// es: 'Falta el permiso de ubicación precisa.'
	String get locationDeniedTitle => 'Falta el permiso de ubicación precisa.';

	/// es: 'En Android 12 o anterior, Android lo exige para crear la red.'
	String get locationDeniedMessage => 'En Android 12 o anterior, Android lo exige para crear la red.';

	/// es: 'Abrir ajustes de Frecu'
	String get permissionAction => 'Abrir ajustes de Frecu';

	/// es: 'La ubicación está apagada.'
	String get locationOffTitle => 'La ubicación está apagada.';

	/// es: 'En Android 12 o anterior, Android la exige para crear la red.'
	String get locationOffMessage => 'En Android 12 o anterior, Android la exige para crear la red.';

	/// es: 'Abrir ajustes de ubicación'
	String get locationOffAction => 'Abrir ajustes de ubicación';

	/// es: 'No se pudo crear la red.'
	String get failedTitle => 'No se pudo crear la red.';

	/// es: 'Reintenta en unos segundos o usa tu zona Wi-Fi.'
	String get failedMessage => 'Reintenta en unos segundos o usa tu zona Wi-Fi.';

	/// es: 'Este teléfono no puede crear la red.'
	String get unsupportedTitle => 'Este teléfono no puede crear la red.';

	/// es: 'Hace falta Android 8 o posterior. Usa tu zona Wi-Fi.'
	String get unsupportedMessage => 'Hace falta Android 8 o posterior. Usa tu zona Wi-Fi.';
}

// Path: room.sheets.invite
class Translations$room$sheets$invite$es {
	Translations$room$sheets$invite$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final Translations$room$sheets$invite$internet$es internet = Translations$room$sheets$invite$internet$es.internal(_root);

	/// es: 'También por NFC'
	String get nfcTitle => 'También por NFC';

	/// es: 'Acerca otro teléfono al tuyo'
	String get nfcMessage => 'Acerca otro teléfono al tuyo';

	/// es: 'Grábala en una etiqueta NFC'
	String get nfcMessageTag => 'Grábala en una etiqueta NFC';

	/// es: 'Grabar etiqueta'
	String get nfcWrite => 'Grabar etiqueta';

	late final Translations$room$sheets$invite$nfcSheet$es nfcSheet = Translations$room$sheets$invite$nfcSheet$es.internal(_root);

	/// es: 'Invitar a la frecu'
	String get kicker => 'Invitar a la frecu';

	/// es: 'Escanea para unirte'
	String get title => 'Escanea para unirte';

	/// es: 'Desde Frecu › Escanear. El QR ya incluye el código.'
	String get message => 'Desde Frecu › Escanear. El QR ya incluye el código.';

	/// es: 'Nota'
	String get note => 'Nota';

	/// es: 'Código'
	String get code => 'Código';

	/// es: 'Anfitrión'
	String get host => 'Anfitrión';

	/// es: 'Puerto $port'
	String port({required Object port}) => 'Puerto ${port}';

	/// es: 'También aparece en “$list” para quien esté en tu red.'
	String footer({required Object list}) => 'También aparece en “${list}” para quien esté en tu red.';

	/// es: 'Código QR de invitación'
	String get qr => 'Código QR de invitación';

	/// es: 'El QR se oculta mientras se graba o se duplica la pantalla.'
	String get qrHidden => 'El QR se oculta mientras se graba o se duplica la pantalla.';

	/// es: 'Desde Frecu › Escanear. El QR ya lleva la red, su clave y el código.'
	String get messageWifi => 'Desde Frecu › Escanear. El QR ya lleva la red, su clave y el código.';

	/// es: 'Clave $key'
	String wifiKey({required Object key}) => 'Clave ${key}';

	/// es: 'Red abierta, sin clave'
	String get wifiOpen => 'Red abierta, sin clave';

	/// es: 'A mano'
	String get byHand => 'A mano';
}

// Path: room.sheets.route
class Translations$room$sheets$route$es {
	Translations$room$sheets$route$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Salida de audio'
	String get kicker => 'Salida de audio';

	/// es: '¿Dónde escuchas?'
	String get title => '¿Dónde escuchas?';

	/// es: 'Al conectar audífonos, el audio cambia solo.'
	String get message => 'Al conectar audífonos, el audio cambia solo.';

	/// es: 'Manos libres'
	String get speakerSub => 'Manos libres';

	/// es: 'Teléfono en la oreja'
	String get earpieceSub => 'Teléfono en la oreja';

	/// es: 'Conectado'
	String get bluetoothOn => 'Conectado';

	/// es: 'Sin dispositivo'
	String get bluetoothOff => 'Sin dispositivo';

	/// es: 'Bluetooth · conectado'
	String get bluetoothDevice => 'Bluetooth · conectado';

	/// es: 'Salida de audio: $route'
	String label({required Object route}) => 'Salida de audio: ${route}';
}

// Path: room.sheets.leave
class Translations$room$sheets$leave$es {
	Translations$room$sheets$leave$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: '¿Salir de la frecu?'
	String get peerTitle => '¿Salir de la frecu?';

	/// es: 'Podrás volver a unirte con el código de acceso.'
	String get peerMessage => 'Podrás volver a unirte con el código de acceso.';

	/// es: 'Salir de la frecu'
	String get peerConfirm => 'Salir de la frecu';

	/// es: 'Cerrar la frecu para todos'
	String get hostTitle => 'Cerrar la frecu para todos';

	/// es: 'Eres el anfitrión. Si sales, la frecu se cierra.'
	String get hostAlone => 'Eres el anfitrión. Si sales, la frecu se cierra.';

	/// es: 'Eres el anfitrión. Si sales, la frecu se cierra para la otra persona.'
	String get hostOne => 'Eres el anfitrión. Si sales, la frecu se cierra para la otra persona.';

	/// es: 'Eres el anfitrión. Si sales, la frecu se cierra para las otras $count personas.'
	String hostMany({required Object count}) => 'Eres el anfitrión. Si sales, la frecu se cierra para las otras ${count} personas.';

	/// es: 'Tu teléfono es la red de la frecu. Si sales, la frecu se cierra.'
	String get networkAlone => 'Tu teléfono es la red de la frecu. Si sales, la frecu se cierra.';

	/// es: 'Tu teléfono es la red de la frecu. Si sales, la frecu se cierra para la otra persona.'
	String get networkOne => 'Tu teléfono es la red de la frecu. Si sales, la frecu se cierra para la otra persona.';

	/// es: 'Tu teléfono es la red de la frecu. Si sales, la frecu se cierra para las otras $count personas.'
	String networkMany({required Object count}) => 'Tu teléfono es la red de la frecu. Si sales, la frecu se cierra para las otras ${count} personas.';

	/// es: 'Cerrar frecu'
	String get hostConfirm => 'Cerrar frecu';

	/// es: 'Cancelar'
	String get cancel => 'Cancelar';
}

// Path: room.talk.core
class Translations$room$talk$core$es {
	Translations$room$talk$core$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Mantén'
	String get hold => 'Mantén';

	/// es: 'Al aire'
	String get onAir => 'Al aire';

	/// es: 'Abierto'
	String get open => 'Abierto';

	/// es: 'Silencio'
	String get silence => 'Silencio';

	/// es: 'En espera'
	String get standby => 'En espera';

	/// es: 'Hablar'
	String get talk => 'Hablar';
}

// Path: room.talk.hint
class Translations$room$talk$hint$es {
	Translations$room$talk$hint$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Mantén para hablar'
	String get idle => 'Mantén para hablar';

	/// es: 'Muestra el QR para que tu grupo se una'
	String get alone => 'Muestra el QR para que tu grupo se una';

	/// es: '$name está hablando · puedes responder'
	String receiving({required Object name}) => '${name} está hablando · puedes responder';

	/// es: 'Suelta para escuchar'
	String get onAir => 'Suelta para escuchar';

	/// es: 'Toca para silenciarte'
	String get open => 'Toca para silenciarte';

	/// es: 'Toca para activar tu micrófono'
	String get muted => 'Toca para activar tu micrófono';

	/// es: 'Conectando con el anfitrión…'
	String get connecting => 'Conectando con el anfitrión…';

	/// es: 'Recuperando la conexión…'
	String get reconnecting => 'Recuperando la conexión…';

	/// es: 'Siguen hablando · si no vuelve, $name toma la frecu'
	String hostSilent({required Object name}) => 'Siguen hablando · si no vuelve, ${name} toma la frecu';

	/// es: 'Siguen hablando · si no vuelve, tomas la frecu'
	String get hostSilentYou => 'Siguen hablando · si no vuelve, tomas la frecu';
}

// Path: room.talk.island
class Translations$room$talk$island$es {
	Translations$room$talk$island$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'En línea · $count/$max'
	String online({required Object count, required Object max}) => 'En línea · ${count}/${max}';

	/// es: 'Micrófono abierto · $count/$max'
	String openMic({required Object count, required Object max}) => 'Micrófono abierto · ${count}/${max}';

	/// es: 'Silenciado · $count/$max'
	String muted({required Object count, required Object max}) => 'Silenciado · ${count}/${max}';

	/// es: 'Al aire · $time'
	String onAir({required Object time}) => 'Al aire · ${time}';

	/// es: '$name · hablando'
	String receiving({required Object name}) => '${name} · hablando';

	/// es: 'Al aire · esperando a tu grupo'
	String get waiting => 'Al aire · esperando a tu grupo';

	/// es: 'Conectando…'
	String get connecting => 'Conectando…';

	/// es: 'Reconectando…'
	String get reconnecting => 'Reconectando…';

	/// es: 'Reconectando · $seconds s'
	String reconnectingIn({required Object seconds}) => 'Reconectando · ${seconds} s';

	/// es: '$name no responde'
	String hostSilent({required Object name}) => '${name} no responde';

	/// es: '$name no responde · $seconds s'
	String hostSilentFor({required Object name, required Object seconds}) => '${name} no responde · ${seconds} s';

	/// es: '$name se unió'
	String joined({required Object name}) => '${name} se unió';

	/// es: '$name salió'
	String left({required Object name}) => '${name} salió';

	/// es: 'Audio por $route'
	String route({required Object route}) => 'Audio por ${route}';

	/// es: 'Conexión recuperada'
	String get recovered => 'Conexión recuperada';

	/// es: '$name · señal débil'
	String weak({required Object name}) => '${name} · señal débil';
}

// Path: room.talk.echo
class Translations$room$talk$echo$es {
	Translations$room$talk$echo$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Micrófono abierto con altavoz.'
	String get title => 'Micrófono abierto con altavoz.';

	/// es: 'Usa audífonos para evitar eco.'
	String get message => 'Usa audífonos para evitar eco.';

	/// es: 'Cerrar aviso'
	String get dismiss => 'Cerrar aviso';
}

// Path: room.talk.mic
class Translations$room$talk$mic$es {
	Translations$room$talk$mic$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Tu micrófono no está disponible.'
	String get title => 'Tu micrófono no está disponible.';

	/// es: 'Escuchas a tu grupo, pero nadie te oye. Revisa el permiso en Ajustes.'
	String get message => 'Escuchas a tu grupo, pero nadie te oye. Revisa el permiso en Ajustes.';

	/// es: 'Abrir ajustes'
	String get settings => 'Abrir ajustes';

	/// es: 'Cerrar aviso'
	String get dismiss => 'Cerrar aviso';
}

// Path: lobby.join.scan.camera
class Translations$lobby$join$scan$camera$es {
	Translations$lobby$join$scan$camera$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Frecu no tiene acceso a la cámara.'
	String get deniedTitle => 'Frecu no tiene acceso a la cámara.';

	/// es: 'Permítela en Ajustes para escanear la invitación, o conéctate por IP.'
	String get deniedMessage => 'Permítela en Ajustes para escanear la invitación, o conéctate por IP.';

	/// es: 'La cámara no está disponible.'
	String get unavailableTitle => 'La cámara no está disponible.';

	/// es: 'Puedes unirte con la IP del anfitrión.'
	String get unavailableMessage => 'Puedes unirte con la IP del anfitrión.';

	/// es: 'Abrir ajustes'
	String get openSettings => 'Abrir ajustes';
}

// Path: lobby.newRoom.guide.hotspotSheet
class Translations$lobby$newRoom$guide$hotspotSheet$es {
	Translations$lobby$newRoom$guide$hotspotSheet$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Invitar por Bluetooth · opcional'
	String get kicker => 'Invitar por Bluetooth · opcional';

	/// es: 'Tu zona Wi-Fi'
	String get title => 'Tu zona Wi-Fi';

	/// es: 'Quien esté cerca y tenga el código de la frecu se conecta a tu red sin buscarla. Se guarda solo en tu teléfono.'
	String get message => 'Quien esté cerca y tenga el código de la frecu se conecta a tu red sin buscarla. Se guarda solo en tu teléfono.';

	/// es: 'Nombre de la zona Wi-Fi'
	String get ssid => 'Nombre de la zona Wi-Fi';

	/// es: 'Tal como aparece en Ajustes'
	String get ssidHint => 'Tal como aparece en Ajustes';

	/// es: 'Contraseña'
	String get key => 'Contraseña';

	/// es: 'Android no deja que las apps la lean: escríbela tal como está en Ajustes › Zona Wi-Fi.'
	String get keyHelp => 'Android no deja que las apps la lean: escríbela tal como está en Ajustes › Zona Wi-Fi.';

	/// es: 'Guardar'
	String get save => 'Guardar';

	/// es: 'Olvidarla'
	String get forget => 'Olvidarla';
}

// Path: lobby.newRoom.guide.androidSteps.0
class Translations$lobby$newRoom$guide$androidSteps$0$es with HotspotStep {
	Translations$lobby$newRoom$guide$androidSteps$0$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Abre Ajustes › Zona Wi-Fi'
	@override String get lead => 'Abre Ajustes › Zona Wi-Fi';

	/// es: ' (el nombre cambia según la marca).'
	@override String get rest => ' (el nombre cambia según la marca).';
}

// Path: lobby.newRoom.guide.androidSteps.1
class Translations$lobby$newRoom$guide$androidSteps$1$es with HotspotStep {
	Translations$lobby$newRoom$guide$androidSteps$1$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Actívala'
	@override String get lead => 'Actívala';

	/// es: ' y comparte el nombre y la contraseña con tu grupo.'
	@override String get rest => ' y comparte el nombre y la contraseña con tu grupo.';
}

// Path: lobby.newRoom.guide.androidSteps.2
class Translations$lobby$newRoom$guide$androidSteps$2$es with HotspotStep {
	Translations$lobby$newRoom$guide$androidSteps$2$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Vuelve a Frecu'
	@override String get lead => 'Vuelve a Frecu';

	/// es: ' y abre tu frecu. No usa tus datos móviles.'
	@override String get rest => ' y abre tu frecu. No usa tus datos móviles.';
}

// Path: lobby.newRoom.guide.iphoneSteps.0
class Translations$lobby$newRoom$guide$iphoneSteps$0$es with HotspotStep {
	Translations$lobby$newRoom$guide$iphoneSteps$0$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Abre Ajustes › Punto de acceso personal'
	@override String get lead => 'Abre Ajustes › Punto de acceso personal';

	/// es: ' y activa «Permitir a otros conectarse».'
	@override String get rest => ' y activa «Permitir a otros conectarse».';
}

// Path: lobby.newRoom.guide.iphoneSteps.1
class Translations$lobby$newRoom$guide$iphoneSteps$1$es with HotspotStep {
	Translations$lobby$newRoom$guide$iphoneSteps$1$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Comparte la contraseña'
	@override String get lead => 'Comparte la contraseña';

	/// es: ' con tu grupo y que se unan a tu red.'
	@override String get rest => ' con tu grupo y que se unan a tu red.';
}

// Path: lobby.newRoom.guide.iphoneSteps.2
class Translations$lobby$newRoom$guide$iphoneSteps$2$es with HotspotStep {
	Translations$lobby$newRoom$guide$iphoneSteps$2$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Mantén Frecu abierta'
	@override String get lead => 'Mantén Frecu abierta';

	/// es: ' mientras se unen. En iPhone recomendamos que el anfitrión use Android.'
	@override String get rest => ' mientras se unen. En iPhone recomendamos que el anfitrión use Android.';
}

// Path: lobby.newRoom.network.steps.0
class Translations$lobby$newRoom$network$steps$0$es with HotspotStep {
	Translations$lobby$newRoom$network$steps$0$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Toca «Crear la red».'
	@override String get lead => 'Toca «Crear la red».';

	/// es: ' La primera vez, Android te pide el permiso de dispositivos cercanos.'
	@override String get rest => ' La primera vez, Android te pide el permiso de dispositivos cercanos.';
}

// Path: lobby.newRoom.network.steps.1
class Translations$lobby$newRoom$network$steps$1$es with HotspotStep {
	Translations$lobby$newRoom$network$steps$1$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Abre tu frecu y muestra el QR.'
	@override String get lead => 'Abre tu frecu y muestra el QR.';

	/// es: ' Ya lleva la red y su clave: tu grupo entra con un solo escaneo.'
	@override String get rest => ' Ya lleva la red y su clave: tu grupo entra con un solo escaneo.';
}

// Path: lobby.newRoom.network.steps.2
class Translations$lobby$newRoom$network$steps$2$es with HotspotStep {
	Translations$lobby$newRoom$network$steps$2$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Al cerrar la frecu, la red se apaga.'
	@override String get lead => 'Al cerrar la frecu, la red se apaga.';

	/// es: ' La próxima tendrá otro nombre y otra clave.'
	@override String get rest => ' La próxima tendrá otro nombre y otra clave.';
}

// Path: room.sheets.invite.internet
class Translations$room$sheets$invite$internet$es {
	Translations$room$sheets$invite$internet$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Invitar · por internet'
	String get kicker => 'Invitar · por internet';

	/// es: 'Escanea o comparte'
	String get title => 'Escanea o comparte';

	/// es: 'Sirven desde cualquier lugar y ya incluyen el código.'
	String get message => 'Sirven desde cualquier lugar y ya incluyen el código.';

	/// es: 'Conexión'
	String get connection => 'Conexión';

	/// es: 'Internet'
	String get internet => 'Internet';

	/// es: 'Compartir enlace'
	String get share => 'Compartir enlace';
}

// Path: room.sheets.invite.nfcSheet
class Translations$room$sheets$invite$nfcSheet$es {
	Translations$room$sheets$invite$nfcSheet$es.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// es: 'Grabar invitación'
	String get kicker => 'Grabar invitación';

	/// es: 'Acerca una etiqueta'
	String get title => 'Acerca una etiqueta';

	/// es: 'Junta una etiqueta NFC con el dorso de tu teléfono. Sirve mientras esta frecu siga abierta.'
	String get message => 'Junta una etiqueta NFC con el dorso de tu teléfono. Sirve mientras esta frecu siga abierta.';

	/// es: 'Invitación grabada'
	String get done => 'Invitación grabada';

	/// es: 'Esa etiqueta no se puede grabar.'
	String get readOnly => 'Esa etiqueta no se puede grabar.';

	/// es: 'La invitación no cabe en esa etiqueta.'
	String get tooSmall => 'La invitación no cabe en esa etiqueta.';

	/// es: 'No se pudo grabar. Vuelve a acercarla.'
	String get failed => 'No se pudo grabar. Vuelve a acercarla.';

	/// es: 'Reintentar'
	String get retry => 'Reintentar';
}

/// The flat map containing all translations for locale <es>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on Translations {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'app.title' => 'Frecu',
			'lobby.nfc.byIp' => 'Por IP',
			'lobby.nfc.button' => 'Por NFC',
			'lobby.nfc.kicker' => 'Unirse por NFC',
			'lobby.nfc.title' => 'Acerca tu teléfono',
			'lobby.nfc.message' => 'Junta el dorso de tu teléfono con el del anfitrión, o con una etiqueta de la frecu.',
			'lobby.nfc.iphoneHint' => 'En iPhone, mantén la parte de arriba del teléfono junto al otro.',
			'lobby.nfc.foundTitle' => 'Frecu encontrada',
			'lobby.nfc.foundMessage' => 'Leímos la invitación. Ya trae el código.',
			'lobby.nfc.notInvite' => 'Eso no trae una invitación de Frecu.',
			'lobby.nfc.failed' => 'No se pudo leer. Vuelve a acercarlo.',
			'lobby.nfc.retry' => 'Reintentar',
			'lobby.title' => 'frecu',
			'lobby.join.bluetooth.via' => 'Por Bluetooth',
			'lobby.join.bluetooth.hint' => 'Aún no estás en su Wi-Fi: al poner el código te conectamos.',
			'lobby.join.bluetooth.unreachable' => 'El anfitrión no responde por Bluetooth.',
			'lobby.join.bluetooth.unreachableHint' => 'Acércate a su teléfono e intenta otra vez.',
			'lobby.join.close' => 'Cerrar',
			'lobby.join.link.offAir' => 'Esa frecu ya no está al aire.',
			'lobby.join.link.unreachable' => 'No se pudo abrir el enlace. Revisa que tengas internet.',
			'lobby.join.link.missingCode' => 'Al enlace le falta el código de la frecu.',
			'lobby.join.internet' => 'Por internet',
			'lobby.join.internetUnreachableHint' => 'Revisa que tengas internet y que la frecu siga abierta.',
			'lobby.join.noInternet' => 'No tienes internet',
			'lobby.join.noInternetHint' => 'Activa tus datos móviles o conéctate a una Wi-Fi con internet.',
			'lobby.join.port' => ({required Object port}) => 'Puerto ${port}',
			'lobby.join.wrongCode' => 'Código incorrecto. Revisa e intenta otra vez.',
			'lobby.join.roomFullHint' => 'Podrás entrar cuando alguien salga.',
			'lobby.join.unreachableHint' => 'Revisa que estés en su misma red Wi-Fi.',
			'lobby.join.defaultName' => 'Participante',
			'lobby.join.full' => ({required Object max}) => 'Esta frecu está llena (${max}/${max}).',
			'lobby.join.unreachable' => 'El anfitrión no responde.',
			'lobby.join.failed' => 'No se pudo entrar a la frecu.',
			'lobby.join.failedHint' => 'Revisa que estés en su misma red Wi-Fi e intenta otra vez.',
			'lobby.join.versionMismatch' => 'Esta frecu usa otra versión de Frecu.',
			'lobby.join.versionMismatchHint' => 'Actualiza Frecu en los dos teléfonos.',
			'lobby.join.wifi.network' => ({required Object ssid}) => 'Red ${ssid}',
			'lobby.join.wifi.message' => 'Primero conectamos tu teléfono a la red de la frecu.',
			'lobby.join.wifi.needed' => 'Para entrar a esta frecu, tu teléfono tiene que estar en su red.',
			'lobby.join.wifi.connecting' => ({required Object ssid}) => 'Conectando a la Wi-Fi «${ssid}»…',
			'lobby.join.wifi.confirmHint' => 'Tu teléfono te pedirá confirmar la red.',
			'lobby.join.wifi.declinedTitle' => 'No te conectaste a la red.',
			'lobby.join.wifi.declinedMessage' => 'Se canceló el aviso del sistema.',
			'lobby.join.wifi.notFoundTitle' => ({required Object ssid}) => 'No encontramos la red «${ssid}».',
			'lobby.join.wifi.notFoundMessage' => 'Acércate al anfitrión y revisa que la frecu siga abierta.',
			'lobby.join.wifi.failedTitle' => 'No pudimos conectarte a la red.',
			'lobby.join.wifi.failedMessage' => 'Vuelve a intentarlo o conéctate a mano.',
			'lobby.join.wifi.manualMessage' => 'Abre Ajustes › Wi-Fi, elige esta red y escribe la clave. Luego vuelve a Frecu.',
			'lobby.join.wifi.manualOld' => 'Este teléfono no se conecta solo a la red. Hazlo desde Ajustes › Wi-Fi con estos datos y vuelve a Frecu.',
			'lobby.join.wifi.networkLabel' => 'Red',
			'lobby.join.wifi.keyLabel' => 'Clave',
			'lobby.join.wifi.noKey' => 'Red abierta, sin clave',
			'lobby.join.wifi.copy' => 'Copiar',
			'lobby.join.wifi.copied' => 'Clave copiada',
			'lobby.join.wifi.retry' => 'Reintentar',
			'lobby.join.wifi.manual' => 'Conectarme a mano',
			'lobby.join.wifi.openWifi' => 'Abrir Wi-Fi',
			'lobby.join.wifi.done' => 'Ya me conecté',
			'lobby.join.pin.message' => 'Ingresa el código de acceso. Pídeselo al anfitrión.',
			'lobby.join.pin.autoSend' => 'Se envía al completar los 4 dígitos',
			'lobby.join.pin.checking' => 'Verificando con el anfitrión…',
			'lobby.join.pin.correct' => 'Código correcto · entrando',
			'lobby.join.pin.delete' => 'Borrar',
			'lobby.join.pin.joiningAs' => 'Entrarás como',
			'lobby.join.ip.kicker' => 'Conexión manual',
			'lobby.join.ip.message' => 'Úsalo si la frecu no aparece en la lista.',
			'lobby.join.ip.host' => 'IP del anfitrión',
			'lobby.join.ip.noAnswer' => ({required Object port}) => 'Sin respuesta en el puerto ${port}',
			'lobby.join.ip.invalid' => ({required Object ip}) => 'Escribe una IP como ${ip}.',
			'lobby.join.ip.connect' => 'Conectar',
			'lobby.join.scan.title' => 'Escanear invitación',
			'lobby.join.scan.subtitle' => 'QR de la frecu',
			'lobby.join.scan.back' => 'Atrás',
			'lobby.join.scan.torch' => 'Linterna',
			'lobby.join.scan.hint' => 'Apunta al QR que muestra el anfitrión en su teléfono.',
			'lobby.join.scan.invalid' => 'Este QR no es una invitación de Frecu.',
			'lobby.join.scan.pickImage' => 'Elegir imagen',
			'lobby.join.scan.noQrInImage' => 'No hay ningún QR en esa imagen.',
			'lobby.join.scan.imageUnreadable' => 'No se pudo leer la imagen.',
			'lobby.join.scan.found' => 'Frecu encontrada',
			'lobby.join.scan.foundInternet' => 'Frecu encontrada · por internet',
			'lobby.join.scan.noNote' => 'Frecu sin nota',
			'lobby.join.scan.join' => 'Unirme',
			'lobby.join.scan.another' => 'Escanear otro QR',
			'lobby.join.scan.camera.deniedTitle' => 'Frecu no tiene acceso a la cámara.',
			'lobby.join.scan.camera.deniedMessage' => 'Permítela en Ajustes para escanear la invitación, o conéctate por IP.',
			'lobby.join.scan.camera.unavailableTitle' => 'La cámara no está disponible.',
			'lobby.join.scan.camera.unavailableMessage' => 'Puedes unirte con la IP del anfitrión.',
			'lobby.join.scan.camera.openSettings' => 'Abrir ajustes',
			'lobby.settings' => 'Ajustes',
			'lobby.heading' => 'Elige tu frecu',
			'lobby.createRoom' => 'Crear frecu',
			'lobby.scanQr' => 'Escanear',
			'lobby.joinRoom' => 'Conectar por IP',
			'lobby.nearbyRooms' => 'Frecus cercanas',
			'lobby.accessCode' => 'Código de acceso',
			'lobby.unnamedRoom' => 'Frecu sin nombre',
			'lobby.network.checking' => 'Buscando red',
			'lobby.network.connected' => ({required Object ip}) => 'Red · ${ip}',
			'lobby.network.offline' => 'Sin Wi-Fi',
			'lobby.tuner.scanning' => 'Escaneando · _frecu._tcp',
			'lobby.tuner.paused' => 'Búsqueda en pausa',
			'lobby.tuner.signals' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('es'))(n, one: '${n} señal', other: '${n} señales', ), 
			'lobby.empty.title' => 'Sin señales por ahora',
			'lobby.empty.message' => 'Conéctate a la Wi-Fi del anfitrión o pídele que te muestre su QR.',
			'lobby.empty.searching' => 'La búsqueda sigue activa',
			'lobby.empty.failed' => 'La búsqueda falló · reintentando',
			'lobby.offline.title' => 'Sin Wi-Fi por ahora',
			'lobby.offline.message' => 'Las frecus cercanas aparecen al conectarte a una Wi-Fi. Por internet, escanea el QR del anfitrión.',
			'lobby.offline.openSettings' => 'Abrir ajustes de Wi-Fi',
			'lobby.newRoom.back' => 'Atrás',
			'lobby.newRoom.step' => ({required Object current, required Object total}) => 'Paso ${current} de ${total}',
			'lobby.newRoom.reach.title' => '¿Cómo se une tu grupo?',
			'lobby.newRoom.reach.message' => 'Se elige una vez. La frecu no mezcla las dos formas.',
			'lobby.newRoom.reach.local' => 'Local',
			'lobby.newRoom.reach.localDetail' => 'Todos conectados a la misma Wi-Fi: la que crea tu teléfono o una que ya tengan, como la de la casa o la oficina. Sin internet y sin gastar datos.',
			'lobby.newRoom.reach.internet' => 'Por internet',
			'lobby.newRoom.reach.internetDetail' => 'Desde cualquier lugar, con el QR o el enlace. Usa datos móviles.',
			'lobby.newRoom.reach.internetOffline' => 'Necesitas internet para crearla. Conéctate a una Wi-Fi con internet o activa tus datos.',
			'lobby.newRoom.reach.internetUnavailable' => 'Esta versión de Frecu no crea frecus por internet.',
			'lobby.newRoom.reach.kContinue' => 'Seguir',
			'lobby.newRoom.guide.saveForBluetooth' => 'Guardarla para invitar por Bluetooth',
			'lobby.newRoom.guide.savedForBluetooth' => 'Zona Wi-Fi guardada · editar',
			'lobby.newRoom.guide.hotspotSheet.kicker' => 'Invitar por Bluetooth · opcional',
			'lobby.newRoom.guide.hotspotSheet.title' => 'Tu zona Wi-Fi',
			'lobby.newRoom.guide.hotspotSheet.message' => 'Quien esté cerca y tenga el código de la frecu se conecta a tu red sin buscarla. Se guarda solo en tu teléfono.',
			'lobby.newRoom.guide.hotspotSheet.ssid' => 'Nombre de la zona Wi-Fi',
			'lobby.newRoom.guide.hotspotSheet.ssidHint' => 'Tal como aparece en Ajustes',
			'lobby.newRoom.guide.hotspotSheet.key' => 'Contraseña',
			'lobby.newRoom.guide.hotspotSheet.keyHelp' => 'Android no deja que las apps la lean: escríbela tal como está en Ajustes › Zona Wi-Fi.',
			'lobby.newRoom.guide.hotspotSheet.save' => 'Guardar',
			'lobby.newRoom.guide.hotspotSheet.forget' => 'Olvidarla',
			'lobby.newRoom.guide.title' => 'Prepara la red',
			'lobby.newRoom.guide.heading' => 'Activa tu punto de acceso',
			'lobby.newRoom.guide.message' => 'Tu teléfono será la antena del grupo.',
			'lobby.newRoom.guide.android' => 'Android',
			'lobby.newRoom.guide.iphone' => 'iPhone',
			'lobby.newRoom.guide.androidSteps.0.lead' => 'Abre Ajustes › Zona Wi-Fi',
			'lobby.newRoom.guide.androidSteps.0.rest' => ' (el nombre cambia según la marca).',
			'lobby.newRoom.guide.androidSteps.1.lead' => 'Actívala',
			'lobby.newRoom.guide.androidSteps.1.rest' => ' y comparte el nombre y la contraseña con tu grupo.',
			'lobby.newRoom.guide.androidSteps.2.lead' => 'Vuelve a Frecu',
			'lobby.newRoom.guide.androidSteps.2.rest' => ' y abre tu frecu. No usa tus datos móviles.',
			'lobby.newRoom.guide.iphoneSteps.0.lead' => 'Abre Ajustes › Punto de acceso personal',
			'lobby.newRoom.guide.iphoneSteps.0.rest' => ' y activa «Permitir a otros conectarse».',
			'lobby.newRoom.guide.iphoneSteps.1.lead' => 'Comparte la contraseña',
			'lobby.newRoom.guide.iphoneSteps.1.rest' => ' con tu grupo y que se unan a tu red.',
			'lobby.newRoom.guide.iphoneSteps.2.lead' => 'Mantén Frecu abierta',
			'lobby.newRoom.guide.iphoneSteps.2.rest' => ' mientras se unen. En iPhone recomendamos que el anfitrión use Android.',
			'lobby.newRoom.guide.ready' => 'Ya está activo',
			'lobby.newRoom.guide.sameWifi' => 'Ya estamos en la misma Wi-Fi',
			'lobby.newRoom.guide.openSettings' => 'Abrir ajustes de zona Wi-Fi',
			'lobby.newRoom.guide.openSettingsIphone' => 'Abrir Ajustes',
			'lobby.newRoom.network.heading' => 'Frecu crea la red',
			'lobby.newRoom.network.message' => 'Tu teléfono será la antena del grupo. Sin internet y sin gastar tus datos.',
			'lobby.newRoom.network.readyHeading' => 'Tu red está al aire',
			'lobby.newRoom.network.readyMessage' => 'Ahora ponle nombre y código a tu frecu.',
			'lobby.newRoom.network.steps.0.lead' => 'Toca «Crear la red».',
			'lobby.newRoom.network.steps.0.rest' => ' La primera vez, Android te pide el permiso de dispositivos cercanos.',
			'lobby.newRoom.network.steps.1.lead' => 'Abre tu frecu y muestra el QR.',
			'lobby.newRoom.network.steps.1.rest' => ' Ya lleva la red y su clave: tu grupo entra con un solo escaneo.',
			'lobby.newRoom.network.steps.2.lead' => 'Al cerrar la frecu, la red se apaga.',
			'lobby.newRoom.network.steps.2.rest' => ' La próxima tendrá otro nombre y otra clave.',
			'lobby.newRoom.network.create' => 'Crear la red',
			'lobby.newRoom.network.creating' => 'Creando la red…',
			'lobby.newRoom.network.creatingHint' => 'Tarda unos segundos.',
			'lobby.newRoom.network.cancel' => 'Cancelar',
			'lobby.newRoom.network.useHotspot' => 'Prefiero mi zona Wi-Fi',
			'lobby.newRoom.network.keepHotspot' => 'Seguir con mi zona Wi-Fi',
			'lobby.newRoom.network.kContinue' => 'Seguir',
			'lobby.newRoom.network.retry' => 'Reintentar',
			'lobby.newRoom.network.label' => 'Red de la frecu',
			'lobby.newRoom.network.keyInQr' => 'La clave viaja en el QR',
			'lobby.newRoom.network.onAir' => 'Al aire',
			'lobby.newRoom.network.hotspotOnTitle' => 'Tu zona Wi-Fi está encendida.',
			'lobby.newRoom.network.hotspotOnMessage' => 'Android no deja crear otra red a la vez. Apágala y reintenta, o sigue con ella: tu grupo se une a tu zona Wi-Fi como hoy.',
			'lobby.newRoom.network.hotspotOnAction' => 'Abrir ajustes de la zona Wi-Fi',
			'lobby.newRoom.network.nearbyDeniedTitle' => 'Falta el permiso de dispositivos cercanos.',
			'lobby.newRoom.network.nearbyDeniedMessage' => 'Android lo exige para crear la red.',
			'lobby.newRoom.network.locationDeniedTitle' => 'Falta el permiso de ubicación precisa.',
			'lobby.newRoom.network.locationDeniedMessage' => 'En Android 12 o anterior, Android lo exige para crear la red.',
			'lobby.newRoom.network.permissionAction' => 'Abrir ajustes de Frecu',
			'lobby.newRoom.network.locationOffTitle' => 'La ubicación está apagada.',
			'lobby.newRoom.network.locationOffMessage' => 'En Android 12 o anterior, Android la exige para crear la red.',
			'lobby.newRoom.network.locationOffAction' => 'Abrir ajustes de ubicación',
			'lobby.newRoom.network.failedTitle' => 'No se pudo crear la red.',
			'lobby.newRoom.network.failedMessage' => 'Reintenta en unos segundos o usa tu zona Wi-Fi.',
			'lobby.newRoom.network.unsupportedTitle' => 'Este teléfono no puede crear la red.',
			'lobby.newRoom.network.unsupportedMessage' => 'Hace falta Android 8 o posterior. Usa tu zona Wi-Fi.',
			'lobby.newRoom.title' => 'Nueva frecu',
			'lobby.newRoom.soundsIn' => 'Tu frecu suena en',
			'lobby.newRoom.openedAt' => ({required Object time}) => 'Abierta a las ${time}',
			'lobby.newRoom.name' => 'Nombre de la frecu',
			'lobby.newRoom.nameHint' => 'Ej. Ruta del domingo',
			'lobby.newRoom.defaultName' => ({required Object name}) => 'Frecu de ${name}',
			'lobby.newRoom.untitled' => 'Mi frecu',
			'lobby.newRoom.code' => 'Código de acceso',
			'lobby.newRoom.codeDigits' => '4 dígitos',
			'lobby.newRoom.regenerate' => 'Generar otro',
			'lobby.newRoom.codeHelp' => 'Compártelo solo con tu grupo: evita que se unan desconocidos de la misma red.',
			'lobby.newRoom.codeHelpInternet' => 'El enlace y el QR ya lo incluyen: compártelos solo con tu grupo.',
			'lobby.newRoom.open' => 'Abrir frecu',
			'lobby.newRoom.clockLabel' => ({required Object time, required Object note}) => 'Reloj de quintas: ${time}, ${note}',
			'lobby.noNote' => '—',
			'lobby.hz' => ({required Object value}) => '${value} Hz',
			'lobby.decimalSeparator' => ',',
			'room.title' => 'Frecu activa',
			'room.leave' => 'Salir de la frecu',
			'room.participants' => 'Participantes',
			'room.pushToTalk' => 'Mantén presionado para hablar',
			'room.openMic' => 'Micrófono abierto',
			'room.speaker' => 'Altavoz',
			'room.earpiece' => 'Auricular',
			'room.bluetooth' => 'Bluetooth',
			'room.speaking' => 'Hablando',
			'room.muted' => 'Silenciado',
			'room.host' => 'Anfitrión',
			'room.reconnecting' => 'Reconectando...',
			'room.network.lostTitle' => 'La red de la frecu se apagó.',
			'room.network.lostMessage' => 'Tu grupo se desconectó. Créala de nuevo y vuelve a mostrar el QR.',
			'room.network.recreate' => 'Crear la red de nuevo',
			'room.network.recreating' => 'Creando la red…',
			'room.network.failedTitle' => 'No se pudo crear la red.',
			'room.network.failedMessage' => 'Apaga tu zona Wi-Fi si está encendida y vuelve a intentarlo.',
			'room.noteNames.0' => 'Do',
			'room.noteNames.1' => 'Re♭',
			'room.noteNames.2' => 'Re',
			'room.noteNames.3' => 'Mi♭',
			'room.noteNames.4' => 'Mi',
			'room.noteNames.5' => 'Fa',
			'room.noteNames.6' => 'Fa♯',
			'room.noteNames.7' => 'Sol',
			'room.noteNames.8' => 'La♭',
			'room.noteNames.9' => 'La',
			'room.noteNames.10' => 'Si♭',
			'room.noteNames.11' => 'Si',
			'room.noteChip.hz' => ({required Object value}) => '${value} Hz',
			'room.noteChip.label' => ({required Object note, required Object hz}) => 'Nota ${note}, ${hz} Hz',
			'room.mesh.you' => 'Tú',
			'room.mesh.youHost' => 'Tú · anfitrión',
			'room.mesh.onAir' => 'Al aire',
			'room.mesh.connecting' => 'Conectando',
			'room.mesh.reconnecting' => 'Reconectando',
			'room.mesh.weak' => 'Señal débil',
			'room.mesh.internet' => 'Por internet',
			'room.mesh.noAudio' => 'Sin audio',
			'room.mesh.browser' => 'Navegador',
			'room.mesh.browserJoined' => ({required Object name}) => '${name} entró desde el navegador',
			'room.mesh.free' => 'Libre',
			'room.mesh.invite' => 'Invitar',
			'room.header.youAreHost' => 'Eres el anfitrión',
			'room.header.carrying' => 'Llevas la frecu',
			'room.header.internetTag' => 'Por internet',
			'room.header.hostedBy' => ({required Object name}) => 'Anfitrión · ${name}',
			'room.header.invite' => 'Invitar',
			'room.sheets.close' => 'Cerrar',
			'room.sheets.invite.internet.kicker' => 'Invitar · por internet',
			'room.sheets.invite.internet.title' => 'Escanea o comparte',
			'room.sheets.invite.internet.message' => 'Sirven desde cualquier lugar y ya incluyen el código.',
			'room.sheets.invite.internet.connection' => 'Conexión',
			'room.sheets.invite.internet.internet' => 'Internet',
			'room.sheets.invite.internet.share' => 'Compartir enlace',
			'room.sheets.invite.nfcTitle' => 'También por NFC',
			'room.sheets.invite.nfcMessage' => 'Acerca otro teléfono al tuyo',
			'room.sheets.invite.nfcMessageTag' => 'Grábala en una etiqueta NFC',
			'room.sheets.invite.nfcWrite' => 'Grabar etiqueta',
			'room.sheets.invite.nfcSheet.kicker' => 'Grabar invitación',
			'room.sheets.invite.nfcSheet.title' => 'Acerca una etiqueta',
			'room.sheets.invite.nfcSheet.message' => 'Junta una etiqueta NFC con el dorso de tu teléfono. Sirve mientras esta frecu siga abierta.',
			'room.sheets.invite.nfcSheet.done' => 'Invitación grabada',
			'room.sheets.invite.nfcSheet.readOnly' => 'Esa etiqueta no se puede grabar.',
			'room.sheets.invite.nfcSheet.tooSmall' => 'La invitación no cabe en esa etiqueta.',
			'room.sheets.invite.nfcSheet.failed' => 'No se pudo grabar. Vuelve a acercarla.',
			'room.sheets.invite.nfcSheet.retry' => 'Reintentar',
			'room.sheets.invite.kicker' => 'Invitar a la frecu',
			'room.sheets.invite.title' => 'Escanea para unirte',
			'room.sheets.invite.message' => 'Desde Frecu › Escanear. El QR ya incluye el código.',
			'room.sheets.invite.note' => 'Nota',
			'room.sheets.invite.code' => 'Código',
			'room.sheets.invite.host' => 'Anfitrión',
			'room.sheets.invite.port' => ({required Object port}) => 'Puerto ${port}',
			'room.sheets.invite.footer' => ({required Object list}) => 'También aparece en “${list}” para quien esté en tu red.',
			'room.sheets.invite.qr' => 'Código QR de invitación',
			'room.sheets.invite.qrHidden' => 'El QR se oculta mientras se graba o se duplica la pantalla.',
			'room.sheets.invite.messageWifi' => 'Desde Frecu › Escanear. El QR ya lleva la red, su clave y el código.',
			'room.sheets.invite.wifiKey' => ({required Object key}) => 'Clave ${key}',
			'room.sheets.invite.wifiOpen' => 'Red abierta, sin clave',
			'room.sheets.invite.byHand' => 'A mano',
			'room.sheets.route.kicker' => 'Salida de audio',
			'room.sheets.route.title' => '¿Dónde escuchas?',
			'room.sheets.route.message' => 'Al conectar audífonos, el audio cambia solo.',
			'room.sheets.route.speakerSub' => 'Manos libres',
			'room.sheets.route.earpieceSub' => 'Teléfono en la oreja',
			'room.sheets.route.bluetoothOn' => 'Conectado',
			'room.sheets.route.bluetoothOff' => 'Sin dispositivo',
			'room.sheets.route.bluetoothDevice' => 'Bluetooth · conectado',
			'room.sheets.route.label' => ({required Object route}) => 'Salida de audio: ${route}',
			'room.sheets.leave.peerTitle' => '¿Salir de la frecu?',
			'room.sheets.leave.peerMessage' => 'Podrás volver a unirte con el código de acceso.',
			'room.sheets.leave.peerConfirm' => 'Salir de la frecu',
			'room.sheets.leave.hostTitle' => 'Cerrar la frecu para todos',
			'room.sheets.leave.hostAlone' => 'Eres el anfitrión. Si sales, la frecu se cierra.',
			'room.sheets.leave.hostOne' => 'Eres el anfitrión. Si sales, la frecu se cierra para la otra persona.',
			'room.sheets.leave.hostMany' => ({required Object count}) => 'Eres el anfitrión. Si sales, la frecu se cierra para las otras ${count} personas.',
			'room.sheets.leave.networkAlone' => 'Tu teléfono es la red de la frecu. Si sales, la frecu se cierra.',
			'room.sheets.leave.networkOne' => 'Tu teléfono es la red de la frecu. Si sales, la frecu se cierra para la otra persona.',
			'room.sheets.leave.networkMany' => ({required Object count}) => 'Tu teléfono es la red de la frecu. Si sales, la frecu se cierra para las otras ${count} personas.',
			'room.sheets.leave.hostConfirm' => 'Cerrar frecu',
			'room.sheets.leave.cancel' => 'Cancelar',
			'room.handover.leaveTitle' => '¿Qué pasa con la frecu?',
			'room.handover.leaveOne' => 'Llevas la frecu y hay una persona más.',
			'room.handover.leaveMany' => ({required Object count}) => 'Llevas la frecu y hay ${count} personas más.',
			'room.handover.keep' => 'Que siga sin mí',
			'room.handover.keepDetail' => 'Pasas la frecu a otra persona y sales. Los demás siguen hablando.',
			'room.handover.close' => 'Cerrarla para todos',
			'room.handover.closeDetail' => 'La frecu se cierra y todos salen.',
			'room.handover.next' => 'Seguir',
			'room.handover.cancel' => 'Cancelar',
			'room.handover.pickTitle' => '¿Quién lleva la frecu?',
			'room.handover.pickMessage' => 'Esa persona muestra el QR y decide cuándo cerrarla.',
			'room.handover.suggested' => 'Lleva más tiempo · sugerida',
			'room.handover.since' => ({required Object time}) => 'Desde las ${time}',
			'room.handover.pass' => ({required Object name}) => 'Pasar a ${name} y salir',
			'room.handover.left' => ({required Object previous, required Object name}) => '${previous} salió · ${name} lleva ahora la frecu',
			'room.handover.lost' => ({required Object previous, required Object name}) => '${previous} se desconectó · ${name} lleva ahora la frecu',
			'room.handover.taken' => ({required Object name}) => '${name} lleva ahora la frecu',
			'room.handover.backAsGuest' => ({required Object name}) => 'Volviste como invitado · ${name} lleva la frecu',
			'room.handover.heirTitle' => 'Ahora llevas la frecu.',
			'room.handover.heirLeft' => ({required Object name}) => '${name} te la pasó al salir.',
			'room.handover.heirLost' => ({required Object name}) => '${name} se desconectó.',
			'room.handover.showQr' => 'Mostrar el QR',
			'room.handover.dismiss' => 'Cerrar aviso',
			'room.closure.offAir' => 'Fuera del aire',
			'room.closure.noteOffAir' => ({required Object note}) => '${note} · fuera del aire',
			'room.closure.title' => 'Fin de la transmisión',
			'room.closure.host' => 'Cerraste la frecu. Todos los participantes fueron desconectados.',
			'room.closure.peer' => 'El anfitrión cerró la frecu. Puedes unirte a otra cuando quieras.',
			'room.closure.lost' => 'Se perdió la señal del anfitrión. Puedes unirte a otra cuando quieras.',
			'room.closure.lostNetwork' => 'Se perdió la red del anfitrión y no volvió. Puedes unirte a otra cuando quieras.',
			'room.closure.duration' => 'Duración',
			'room.closure.people' => 'Personas',
			'room.closure.note' => 'Nota',
			'room.closure.home' => 'Volver al inicio',
			'room.talk.modePtt' => 'PTT',
			'room.talk.modeOpen' => 'Abierto',
			'room.talk.core.hold' => 'Mantén',
			'room.talk.core.onAir' => 'Al aire',
			'room.talk.core.open' => 'Abierto',
			'room.talk.core.silence' => 'Silencio',
			'room.talk.core.standby' => 'En espera',
			'room.talk.core.talk' => 'Hablar',
			'room.talk.hint.idle' => 'Mantén para hablar',
			'room.talk.hint.alone' => 'Muestra el QR para que tu grupo se una',
			'room.talk.hint.receiving' => ({required Object name}) => '${name} está hablando · puedes responder',
			'room.talk.hint.onAir' => 'Suelta para escuchar',
			'room.talk.hint.open' => 'Toca para silenciarte',
			'room.talk.hint.muted' => 'Toca para activar tu micrófono',
			'room.talk.hint.connecting' => 'Conectando con el anfitrión…',
			'room.talk.hint.reconnecting' => 'Recuperando la conexión…',
			'room.talk.hint.hostSilent' => ({required Object name}) => 'Siguen hablando · si no vuelve, ${name} toma la frecu',
			'room.talk.hint.hostSilentYou' => 'Siguen hablando · si no vuelve, tomas la frecu',
			'room.talk.island.online' => ({required Object count, required Object max}) => 'En línea · ${count}/${max}',
			'room.talk.island.openMic' => ({required Object count, required Object max}) => 'Micrófono abierto · ${count}/${max}',
			'room.talk.island.muted' => ({required Object count, required Object max}) => 'Silenciado · ${count}/${max}',
			'room.talk.island.onAir' => ({required Object time}) => 'Al aire · ${time}',
			'room.talk.island.receiving' => ({required Object name}) => '${name} · hablando',
			'room.talk.island.waiting' => 'Al aire · esperando a tu grupo',
			'room.talk.island.connecting' => 'Conectando…',
			'room.talk.island.reconnecting' => 'Reconectando…',
			'room.talk.island.reconnectingIn' => ({required Object seconds}) => 'Reconectando · ${seconds} s',
			'room.talk.island.hostSilent' => ({required Object name}) => '${name} no responde',
			'room.talk.island.hostSilentFor' => ({required Object name, required Object seconds}) => '${name} no responde · ${seconds} s',
			'room.talk.island.joined' => ({required Object name}) => '${name} se unió',
			'room.talk.island.left' => ({required Object name}) => '${name} salió',
			'room.talk.island.route' => ({required Object route}) => 'Audio por ${route}',
			'room.talk.island.recovered' => 'Conexión recuperada',
			'room.talk.island.weak' => ({required Object name}) => '${name} · señal débil',
			'room.talk.echo.title' => 'Micrófono abierto con altavoz.',
			'room.talk.echo.message' => 'Usa audífonos para evitar eco.',
			'room.talk.echo.dismiss' => 'Cerrar aviso',
			'room.talk.mic.title' => 'Tu micrófono no está disponible.',
			'room.talk.mic.message' => 'Escuchas a tu grupo, pero nadie te oye. Revisa el permiso en Ajustes.',
			'room.talk.mic.settings' => 'Abrir ajustes',
			'room.talk.mic.dismiss' => 'Cerrar aviso',
			'room.notification.channelName' => 'Frecu en segundo plano',
			'room.notification.channelDescription' => 'Mantiene activa la conexión de Frecu con la pantalla apagada.',
			'room.notification.title' => 'Frecu activa',
			'room.notification.connected' => 'Conectado',
			'room.notification.reconnecting' => 'Reconectando…',
			'room.notification.leave' => 'Salir de la frecu',
			'room.notification.close' => 'Cerrar la frecu',
			'room.notification.talk' => 'Hablar',
			'room.notification.cut' => 'Cortar',
			'room.notification.mute' => 'Silenciarme',
			'room.notification.unmute' => 'Activar micrófono',
			'room.notification.route' => ({required Object route}) => 'Salida de audio: ${route}',
			'room.notification.sos' => ({required Object where}) => 'SOS · ${where}',
			'room.notification.towards' => ({required Object distance, required Object direction}) => '${distance} hacia el ${direction}',
			'room.notification.sosGo' => 'Voy en camino',
			'room.notification.sosAck' => 'Entendido',
			'permissions.back' => 'Atrás',
			'permissions.stepOf' => ({required Object current, required Object total}) => '${current} / ${total}',
			'permissions.welcome.kicker' => 'Sin internet · sin cobertura',
			'permissions.welcome.title' => 'Todo tu grupo en la misma frecu.',
			'permissions.welcome.message' => 'Habla en tiempo real con hasta 6 personas cerca de ti. Solo necesitan compartir una red Wi-Fi.',
			'permissions.welcome.start' => 'Empezar',
			'permissions.name.title' => '¿Cómo te llamamos?',
			'permissions.name.message' => 'Así te verán y escucharán en cada frecu.',
			'permissions.name.signature' => 'Tu firma de señal · nace de tu nombre',
			'permissions.name.label' => 'Nombre visible',
			'permissions.name.hint' => 'Tu nombre',
			'permissions.name.help' => 'Puedes cambiarlo cuando quieras en Ajustes.',
			'permissions.name.tooLong' => ({required Object max}) => 'Usa como máximo ${max} caracteres.',
			'permissions.name.saveError' => 'No se pudo guardar tu nombre. Inténtalo de nuevo.',
			'permissions.name.next' => 'Continuar',
			'permissions.title' => 'Tres permisos y listo.',
			'permissions.description' => 'Frecu solo habla con tu red local. Tu voz nunca sale de tu grupo.',
			'permissions.microphone' => 'Micrófono',
			'permissions.microphoneDesc' => 'Para que tu grupo te escuche.',
			'permissions.nearbyDevices' => 'Red local y dispositivos cercanos',
			'permissions.nearbyDevicesDesc' => 'Para encontrar frecus y usar audífonos Bluetooth.',
			'permissions.notifications' => 'Notificaciones',
			'permissions.notificationsDesc' => 'Mantienen la frecu viva con la pantalla apagada.',
			'permissions.camera' => 'La cámara se pedirá solo al escanear un QR.',
			'permissions.grant' => 'Conceder permisos',
			'permissions.openSettings' => 'Ajustes',
			'permissions.finish' => 'Continuar',
			'permissions.status.pending' => 'Pendiente',
			'permissions.status.granted' => 'Concedido',
			'permissions.status.denied' => 'Denegado',
			'settings.title' => 'Ajustes',
			'settings.back' => 'Atrás',
			'settings.displayName' => 'Nombre visible',
			'settings.noName' => 'Sin nombre',
			'settings.edit' => 'Editar',
			'settings.editName.title' => 'Tu nombre',
			'settings.editName.message' => 'Así te verán y escucharán en cada frecu.',
			'settings.editName.hint' => 'Escribe tu nombre',
			'settings.editName.save' => 'Guardar',
			'settings.editName.tooLong' => ({required Object max}) => 'Usa como máximo ${max} caracteres.',
			'settings.editName.saveError' => 'No se pudo guardar el nombre. Intenta otra vez.',
			'settings.voice' => 'Voz',
			'settings.defaultTalkMode' => 'Modo de habla por defecto',
			'settings.defaultTalkModeHelp' => 'Se aplica al entrar a cada frecu.',
			'settings.talkMode.pushToTalk' => 'PTT',
			'settings.talkMode.openMic' => 'Abierto',
			'settings.general' => 'General',
			'settings.language.title' => 'Idioma',
			'settings.language.message' => 'Auto usa el idioma del teléfono.',
			'settings.language.auto' => 'Auto',
			'settings.language.autoHelp' => 'Sigue al teléfono',
			'settings.language.autoValue' => ({required Object language}) => 'Auto · ${language}',
			'settings.language.es' => 'Español',
			'settings.language.en' => 'English',
			'settings.permissions.title' => 'Permisos',
			'settings.permissions.subtitle' => 'Micrófono, red local, notificaciones',
			'settings.permissions.count' => ({required Object granted, required Object total}) => '${granted}/${total}',
			'settings.adsPrivacy.title' => 'Privacidad de anuncios',
			'settings.adsPrivacy.subtitle' => 'Cambia lo que aceptaste sobre los anuncios.',
			'settings.hotspotGuide' => 'Guía del punto de acceso',
			'settings.windFilter.title' => 'Filtro de viento',
			'settings.windFilter.subtitle' => 'Quita el retumbo del viento y del motor en moto o bici.',
			'settings.earpieceOnRaise.title' => 'Auricular al acercar',
			'settings.earpieceOnRaise.subtitle' => 'Si te llevas el teléfono a la oreja, el audio pasa al auricular.',
			'settings.volumePtt.title' => 'Hablar con el botón de volumen',
			'settings.volumePtt.subtitle' => 'Mantén pulsado para hablar. Con la pantalla apagada, pulsa para empezar y otra vez para terminar.',
			'settings.lockScreenControls.title' => 'Controles en pantalla bloqueada',
			'settings.lockScreenControls.subtitle' => 'Permite hablar y silenciar sin desbloquear el teléfono.',
			'settings.vibration.title' => 'Vibración',
			'settings.vibration.subtitle' => 'Al transmitir, cuando alguien empieza a hablar y si se pierde la conexión.',
			'settings.licenses' => 'Licencias',
			'settings.appearance' => 'Apariencia',
			'settings.theme' => 'Tema',
			'settings.themeHelp' => 'Auto sigue al teléfono',
			'settings.themeMode.auto' => 'Auto',
			'settings.themeMode.light' => 'Claro',
			'settings.themeMode.dark' => 'Oscuro',
			'settings.saveError' => 'No se pudo guardar',
			'settings.footer' => ({required Object app}) => '${app} · 100% local · sin internet',
			'settings.appVersion' => ({required Object version}) => 'Frecu ${version}',
			'nfcIos.read' => 'Acerca el teléfono del anfitrión o la etiqueta de la frecu.',
			'nfcIos.write' => 'Acerca la etiqueta NFC.',
			'nfcIos.done' => 'Listo',
			'nfcIos.notInvite' => 'No es una invitación de Frecu.',
			'nfcIos.failed' => 'No se pudo. Inténtalo otra vez.',
			'errors.network' => 'Error de red local',
			'errors.permissionDenied' => 'Permiso denegado',
			'errors.roomFull' => 'La frecu está llena (máximo 6 participantes)',
			'errors.invalidAccessCode' => 'Código de acceso inválido',
			'errors.hostUnreachable' => 'El anfitrión no responde',
			'errors.versionMismatch' => 'Esta frecu usa otra versión de Frecu',
			'errors.audio' => 'Error en el subsistema de audio',
			'errors.hotspot' => 'No se pudo crear la red de la frecu',
			'errors.wifiJoin' => 'No se pudo conectar a la red de la frecu',
			'errors.nfc' => 'No se pudo usar NFC',
			'errors.account' => 'No se pudo usar tu cuenta',
			'errors.unexpected' => 'Error inesperado',
			'splash.title' => 'frecu',
			'splash.tagline' => 'Voz de grupo. Sin internet.',
			'splash.version' => ({required Object version}) => 'v${version}',
			'splash.localNetwork' => 'Red local',
			'splash.mesh' => 'Malla P2P',
			'splash.skip' => 'Toca para entrar',
			'messages.button' => 'Mensajes',
			'messages.kicker' => 'Para toda la frecu',
			'messages.title' => 'Mensajes rápidos',
			'messages.message' => 'Llegan al instante y vibran, aunque tengan la pantalla apagada.',
			'messages.kinds.behind' => 'Me quedé atrás',
			'messages.kinds.stop' => 'Parada en la próxima',
			'messages.kinds.fuel' => 'Necesito combustible',
			'messages.kinds.ok' => 'Todo bien',
			'messages.kinds.onMyWay' => 'Voy en camino',
			_ => null,
		} ?? switch (path) {
			'messages.kinds.sos' => 'SOS',
			'messages.sosHold' => 'Mantén para enviar SOS',
			'messages.sosHoldHelp' => 'Alarma para todos hasta que alguien la atienda',
			'messages.sent' => ({required Object text}) => 'Enviado · ${text}',
			'messages.sosSent' => 'SOS enviado a tu grupo',
			'messages.received' => ({required Object name, required Object text}) => '${name} · ${text}',
			'messages.sendError' => 'No se pudo enviar: sin conexión con el anfitrión',
			'messages.sos.kicker' => 'SOS',
			'messages.sos.title' => ({required Object name}) => '${name} necesita ayuda',
			'messages.sos.body' => 'Avisa al grupo si vas hacia allá. La alarma sigue hasta que la atiendas.',
			'messages.sos.onMyWay' => 'Voy en camino',
			'messages.sos.dismiss' => 'Entendido',
			'location.share.title' => 'Compartir mi ubicación',
			'location.share.on' => 'Tu grupo ve a qué distancia y hacia dónde estás.',
			'location.share.off' => 'Apagado. Tu grupo no ve dónde estás.',
			'location.sharingTag' => 'Compartes tu ubicación',
			'location.denied' => 'Sin permiso de ubicación',
			'location.deniedForever' => 'Sin permiso de ubicación: actívalo en los ajustes del teléfono',
			'location.failed' => 'No se pudo usar la ubicación',
			'location.behind' => ({required Object name}) => '${name} se quedó atrás',
			'location.behindCaption' => ({required Object distance}) => 'Atrás · ${distance}',
			'location.towards' => ({required Object distance, required Object direction}) => '${distance} ${direction}',
			'location.sosDetail' => ({required Object distance, required Object direction}) => 'Está a ${distance} hacia el ${direction}. Avisa al grupo si vas hacia allá.',
			'location.meters' => ({required Object value}) => '${value} m',
			'location.kilometers' => ({required Object value}) => '${value} km',
			'location.compass.n' => 'N',
			'location.compass.ne' => 'NE',
			'location.compass.e' => 'E',
			'location.compass.se' => 'SE',
			'location.compass.s' => 'S',
			'location.compass.sw' => 'SO',
			'location.compass.w' => 'O',
			'location.compass.nw' => 'NO',
			'location.compassLong.n' => 'norte',
			'location.compassLong.ne' => 'noreste',
			'location.compassLong.e' => 'este',
			'location.compassLong.se' => 'sureste',
			'location.compassLong.s' => 'sur',
			'location.compassLong.sw' => 'suroeste',
			'location.compassLong.w' => 'oeste',
			'location.compassLong.nw' => 'noroeste',
			'shareAudio.button' => 'Compartir audio',
			'shareAudio.stop' => 'Detener',
			'shareAudio.failed' => 'No se pudo compartir el audio',
			'shareAudio.started' => ({required Object name}) => '${name} empezó a compartir audio',
			'shareAudio.sheet.kicker' => 'Para toda la frecu',
			'shareAudio.sheet.title' => 'Compartir audio',
			'shareAudio.sheet.message' => 'Tu grupo oye lo que suena en tu teléfono, como el navegador o un video. Tu voz sigue igual, con el botón.',
			'shareAudio.sheet.shared' => 'Navegador, videos, juegos y la mayoría de apps',
			'shareAudio.sheet.blocked' => 'Apps que lo bloquean, como Spotify o Netflix: llegan en silencio',
			'shareAudio.sheet.notShared' => 'Llamadas, notificaciones y las voces de la frecu',
			'shareAudio.sheet.start' => 'Compartir audio',
			'shareAudio.sheet.permission' => 'Android te pedirá permiso cada vez',
			'shareAudio.sheet.busyTitle' => ({required Object name}) => '${name} ya está compartiendo audio.',
			'shareAudio.sheet.busyMessage' => 'Cuando termine podrás compartir el tuyo.',
			'shareAudio.strip.mine' => 'Compartes el audio',
			'shareAudio.strip.mineOne' => ({required Object time}) => '${time} · 1 persona',
			'shareAudio.strip.mineMany' => ({required Object time, required Object count}) => '${time} · ${count} personas',
			'shareAudio.strip.ducked' => 'Baja mientras alguien habla',
			'shareAudio.strip.theirs' => ({required Object name}) => 'Audio de ${name}',
			'shareAudio.strip.volume' => ({required Object name}) => 'Volumen del audio de ${name}',
			'shareAudio.strip.mute' => 'Silenciar',
			'shareAudio.strip.unmute' => 'Activar',
			'shareAudio.strip.freeLeft' => ({required Object time}) => 'Gratis · quedan ${time}',
			'shareAudio.strip.freeLow' => ({required Object time}) => 'Quedan ${time} de 30 min',
			'shareAudio.limit.kicker' => 'Compartir audio',
			'shareAudio.limit.title' => 'Se acabaron los 30 min gratis',
			'shareAudio.limit.host' => 'El audio compartido de esta frecu llegó al límite gratis. Con Pro lo compartes sin límite, y también quien esté en tus frecus.',
			'shareAudio.limit.guest' => ({required Object name}) => 'El audio compartido de esta frecu llegó al límite gratis. Si ${name}, quien abrió la frecu, tiene Pro, no hay límite para nadie.',
			'shareAudio.limit.seePro' => 'Ver Frecu Pro',
			'shareAudio.limit.notNow' => 'Ahora no',
			'shareAudio.limit.ok' => 'Entendido',
			'shareAudio.limit.ended' => ({required Object name}) => 'El audio de ${name} terminó: llegó a los 30 min gratis de esta frecu',
			'shareAudio.island.mine' => ({required Object time}) => 'Compartes audio · ${time}',
			'shareAudio.island.theirs' => ({required Object name}) => '${name} comparte audio',
			'shareAudio.mesh.mine' => 'Tú · compartes audio',
			'shareAudio.mesh.theirs' => 'Comparte audio',
			'pro.title' => 'Frecu Pro',
			'pro.lead' => 'Paga quien abre la frecu. Quienes se unen siempre entran gratis.',
			'pro.noAdsTitle' => 'Sin anuncios',
			'pro.noAdsBody' => 'Ni banner en el inicio ni video al abrir.',
			'pro.audioTitle' => 'Audio compartido sin límite',
			'pro.audioBody' => 'Para cualquiera en tus frecus, no solo para ti.',
			'pro.annual' => 'Anual',
			'pro.annualSub' => ({required Object price}) => 'El mejor precio · ${price} al año',
			'pro.monthly' => 'Mensual',
			'pro.monthlySub' => 'Cancela cuando quieras',
			'pro.subscribeAnnual' => 'Suscribirme por un año',
			'pro.subscribeMonthly' => 'Suscribirme por un mes',
			'pro.restore' => 'Restaurar',
			'pro.restorePurchases' => 'Restaurar compras',
			'pro.legalAndroid' => 'Se renueva sola hasta que la canceles en Google Play.',
			'pro.legalIos' => 'Se renueva sola hasta que la canceles en los ajustes de tu cuenta de Apple.',
			'pro.terms' => 'Términos de uso',
			'pro.privacy' => 'Privacidad',
			'pro.loading' => 'Buscando los planes…',
			'pro.unavailable' => 'La tienda no responde. Revisa tu conexión e intenta otra vez.',
			'pro.retry' => 'Reintentar',
			'pro.failed' => 'No se pudo abrir la tienda. Intenta otra vez.',
			'pro.restored' => 'Listo: tienes Frecu Pro',
			'pro.notFound' => 'No encontramos una suscripción activa en esta cuenta',
			'pro.thanks' => '¡Gracias! Ya tienes Frecu Pro',
			'pro.close' => 'Cerrar',
			'pro.mark' => 'PRO',
			'pro.cardBody' => 'Sin anuncios y audio compartido sin límite para toda tu frecu.',
			'pro.cardFrom' => ({required Object price}) => 'Desde ${price} al mes.',
			'pro.seePlans' => 'Ver planes',
			'pro.activeTitle' => ({required Object plan}) => 'Frecu Pro · ${plan}',
			'pro.activeBody' => ({required Object date}) => 'Vigente hasta el ${date}. Sin anuncios y audio compartido sin límite en tus frecus.',
			'pro.manage' => 'Gestionar suscripción',
			'ads.beforeOpen' => 'Antes de abrir verás un anuncio corto',
			'ads.removeWithPro' => 'Quitar con Pro',
			'account.kicker' => 'Opcional',
			'account.stepTitle' => 'Lleva tu Frecu a cualquier teléfono.',
			'account.stepLead' => 'Las frecus cercanas funcionan igual sin cuenta. Con una:',
			'account.proTitle' => 'Tu Pro te sigue',
			'account.proBody' => 'En iPhone y Android, aunque cambies de teléfono.',
			'account.internetTitle' => 'Abre frecus por internet',
			'account.internetBody' => 'Para hablar con tu grupo aunque estén lejos.',
			'account.continueWithGoogle' => 'Continuar con Google',
			'account.continueWithApple' => 'Continuar con Apple',
			'account.notNow' => 'Ahora no',
			'account.legal' => 'Solo guardamos tu nombre, tu correo y tu Pro.',
			'account.privacy' => 'Privacidad',
			'account.failedTitle' => 'No se pudo entrar.',
			'account.failedBody' => 'Intenta otra vez o sigue sin cuenta.',
			'account.noInternetTitle' => 'Sin internet.',
			'account.noInternetBody' => 'Para entrar necesitas conexión. Sigue sin cuenta y entra cuando tengas internet.',
			'account.unavailableTitle' => 'Frecu no responde.',
			'account.unavailableBody' => 'Intenta en unos minutos o sigue sin cuenta.',
			'account.nameFromAccount' => ({required Object provider}) => 'Lo tomamos de tu cuenta de ${provider}. Puedes cambiarlo aquí o en Ajustes.',
			'account.providerGoogle' => 'Google',
			'account.providerApple' => 'Apple',
			'account.iphone' => 'iPhone',
			'account.android' => 'Android',
			'account.proChipTitle' => 'Que tu Pro te siga',
			'account.proChipBody' => 'Entra y valdrá en iPhone y Android',
			'account.signIn' => 'Entrar',
			'account.change' => 'Cambiar',
			'account.proHere' => 'Pro quedará en esta cuenta',
			'account.proSheetBody' => ({required Object store}) => 'Con tu cuenta, la suscripción vale en iPhone y Android, aunque cambies de teléfono. Sin cuenta, queda solo en ${store}.',
			'account.storeApple' => 'tu cuenta de Apple',
			'account.storePlay' => 'Google Play',
			'account.netKicker' => 'Por internet',
			'account.netTitle' => 'Entra para abrir por internet',
			'account.netBody' => 'Las frecus por internet pasan por nuestro servidor y necesitan una cuenta del anfitrión. Quienes se unen no necesitan cuenta.',
			'account.takenKicker' => 'Frecu Pro',
			'account.takenTitle' => 'Este Pro es de otra cuenta',
			'account.takenBody' => ({required Object hint}) => 'La suscripción de esta tienda ya está en la cuenta de Frecu ${hint}. Entra con esa cuenta para usarla aquí.',
			'account.takenBodyNoHint' => 'La suscripción de esta tienda ya está en otra cuenta de Frecu. Entra con esa cuenta para usarla aquí.',
			'account.otherAccount' => 'Entrar con otra cuenta',
			'account.understood' => 'Entendido',
			'account.section' => 'Cuenta',
			'account.signInRow' => 'Entrar con tu cuenta',
			'account.signInRowBody' => 'Opcional · para Pro en todos tus teléfonos y frecus por internet',
			'account.signOut' => 'Cerrar sesión',
			'account.signOutBody' => 'Tu Pro sigue en la cuenta; vuelve a entrar para usarlo.',
			'account.delete' => 'Borrar cuenta',
			'account.deleteBody' => 'Borra tu cuenta de Frecu y lo que guardamos de ti.',
			'account.deleteKicker' => 'Borrar cuenta',
			'account.deleteTitle' => '¿Borrar tu cuenta de Frecu?',
			'account.deleteSheetBody' => ({required Object store}) => 'Borramos tu nombre, tu correo y el vínculo con tu Pro. No se puede deshacer. Tu suscripción no se cancela sola: cancélala en ${store} para que no se cobre otra vez.',
			'account.deleteConfirm' => 'Borrar mi cuenta',
			'account.cancel' => 'Cancelar',
			'account.deleted' => 'Borramos tu cuenta',
			'account.deleteFailed' => 'No se pudo borrar la cuenta. Revisa tu conexión e intenta otra vez.',
			'account.signedIn' => 'Entraste con tu cuenta',
			'account.signedOut' => 'Cerraste sesión',
			'account.proLinked' => 'Listo: tu Pro de la cuenta está activo',
			'account.proOnAccount' => 'Vale en todos tus teléfonos con esta cuenta.',
			'account.proFromOtherStore' => ({required Object store, required Object where}) => 'Comprado en ${store}. Para cancelarlo o cambiar de plan, entra a ${where}.',
			'account.storeNameApple' => 'el App Store',
			'account.storeNamePlay' => 'Google Play',
			'account.whereApple' => 'tu cuenta de Apple en un iPhone',
			'account.wherePlay' => 'Google Play en un Android',
			'account.signInSheetKicker' => 'Frecu Pro',
			_ => null,
		};
	}
}
