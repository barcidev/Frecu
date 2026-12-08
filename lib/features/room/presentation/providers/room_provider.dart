import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/logging/diagnostic_log.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/core/usecase/usecase.dart';
import 'package:frecu/features/account/presentation/providers/account_provider.dart';
import 'package:frecu/features/network/domain/entities/wifi_credentials.dart';
import 'package:frecu/features/network/presentation/providers/local_hotspot_provider.dart';
import 'package:frecu/features/network/presentation/providers/network_provider.dart';
import 'package:frecu/features/permissions/presentation/providers/permission_provider.dart';
import 'package:frecu/features/pro/presentation/providers/pro_provider.dart';
import 'package:frecu/features/room/data/datasources/foreground_service_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/datasources/signaling_server_datasource.dart';
import 'package:frecu/features/room/data/datasources/turn_credentials_datasource.dart';
import 'package:frecu/features/room/data/repositories/room_repository_impl.dart';
import 'package:frecu/features/room/domain/entities/ice_server.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_note.dart';
import 'package:frecu/features/room/domain/entities/room_reach.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/room_succession.dart';
import 'package:frecu/features/room/domain/repositories/room_alias_source.dart';
import 'package:frecu/features/room/domain/repositories/room_handover.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/room/domain/usecases/ask_room_notifications.dart';
import 'package:frecu/features/room/domain/usecases/assign_room_note.dart';
import 'package:frecu/features/room/presentation/providers/diagnostic_sampler_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/settings/presentation/providers/preferences_provider.dart';
import 'package:frecu/i18n/strings.g.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'room_provider.g.dart';

/// Cliente de señalización WebSocket compartido.
@Riverpod(keepAlive: true)
SignalingClientDataSource signalingClient(Ref ref) {
  final client = SignalingClientDataSource();
  ref.onDispose(client.dispose);
  return client;
}

/// Punto de encuentro del modo internet; sin `FRECU_CLOUD_URL` no hay modo
/// internet.
@Riverpod(keepAlive: true)
CloudConfig cloudConfig(Ref ref) => CloudConfig.fromEnvironment;

/// Servidores STUN y TURN de las frecus por internet.
@Riverpod(keepAlive: true)
TurnCredentialsDataSource turnCredentials(Ref ref) =>
    TurnCredentialsDataSource(config: ref.watch(cloudConfigProvider));

/// Datasource del servicio en primer plano para persistencia.
@Riverpod(keepAlive: true)
ForegroundServiceDataSource foregroundServiceDataSource(Ref ref) {
  final dataSource = ForegroundServiceDataSource(texts: roomNotificationTexts);
  unawaited(dataSource.init());
  ref
    ..onDispose(dataSource.dispose)
    ..listen(preferencesProvider, (_, next) {
      final enabled = next.asData?.value.lockScreenControls;
      if (enabled != null) {
        unawaited(dataSource.setLockScreenControls(enabled: enabled));
      }
    }, fireImmediately: true);
  if (dataSource.isAvailable) {
    // Android 14+ no deja arrancarlo desde segundo plano: al volver al
    // frente se reintenta si hay frecu y no está en primer plano.
    try {
      final lifecycle = AppLifecycleListener(
        onResume: () => unawaited(dataSource.onResumed()),
      );
      ref.onDispose(lifecycle.dispose);
    } on Object {
      // Sin `WidgetsBinding`: sin reintento al volver al frente.
    }
  }
  return dataSource;
}

/// Toques en «Salir» de la tarjeta de la frecu (Android).
@riverpod
Stream<int> notificationLeaveRequests(Ref ref) =>
    ref.watch(foregroundServiceDataSourceProvider).leaveRequests;

/// Textos de arranque de la tarjeta de la frecu en el idioma actual, hasta
/// que la pantalla de la frecu manda el contenido completo.
ForegroundNotificationTexts roomNotificationTexts() {
  final copy = t.room.notification;
  return ForegroundNotificationTexts(
    channelName: copy.channelName,
    channelDescription: copy.channelDescription,
    title: copy.title,
    connected: copy.connected,
    reconnecting: copy.reconnecting,
    leave: copy.leave,
  );
}

/// Proveedor global singleton del repositorio de sala.
@Riverpod(keepAlive: true)
RoomRepository roomRepository(Ref ref) {
  // Sin Pro, el audio compartido de la frecu tiene tiempo gratis.
  final server = SignalingServerDataSource(
    unlimitedShare: () => ref.read(isProProvider),
  );
  final client = ref.watch(signalingClientProvider);
  final foregroundService = ref.watch(foregroundServiceDataSourceProvider);
  final repository = RoomRepositoryImpl(
    serverDataSource: server,
    clientDataSource: client,
    foregroundServiceDataSource: foregroundService,
    cloudConfig: ref.watch(cloudConfigProvider),
    // Con la red de Frecu al aire, su IPv4 es la de la invitación.
    preferredLanInterface: () => ref.read(localHotspotProvider.exists)
        ? ref.read(localHotspotProvider.notifier).interfaceName
        : null,
    keepReconnecting: () =>
        reconnectsInBackground(WidgetsBinding.instance.lifecycleState),
    accountSession: () => ref.read(accountRepositoryProvider).session(),
  );
  ref.onDispose(repository.dispose);
  return repository;
}

/// Si con la app en [state] el invitado sigue reconectando sin rendirse:
/// con la pantalla apagada o en segundo plano (`paused` o `hidden`), donde
/// el sistema puede dejarlo sin red un rato y nadie ve la frecu.
bool reconnectsInBackground(AppLifecycleState? state) =>
    state == AppLifecycleState.paused || state == AppLifecycleState.hidden;

/// Stream de los participantes de la sala activa.
@riverpod
Stream<List<Participant>> roomParticipants(Ref ref) {
  final repository = ref.watch(roomRepositoryProvider);
  return repository.watchParticipants();
}

/// Stream del estado de conexión de la sala.
@riverpod
Stream<RoomStatus> roomStatus(Ref ref) {
  final repository = ref.watch(roomRepositoryProvider);
  return repository.watchStatus();
}

/// Traspaso de la frecu, si el repositorio lo admite (un doble de
/// `RoomRepository` no): sin él, la frecu se sale como siempre.
@riverpod
RoomHandover? roomHandover(Ref ref) =>
    switch (ref.watch(roomRepositoryProvider)) {
      final RoomHandover handover => handover,
      _ => null,
    };

/// Sucesión, turno y estado de la frecu que mandó el anfitrión.
@riverpod
Stream<RoomSuccession?> roomSuccession(Ref ref) =>
    ref.watch(roomHandoverProvider)?.watchSuccession() ?? Stream.value(null);

/// Cada vez que otra persona (o este teléfono) toma la frecu.
@riverpod
Stream<HostChange> hostChanges(Ref ref) =>
    ref.watch(roomHandoverProvider)?.watchHostChanges() ?? const Stream.empty();

/// Dirección IP local del dispositivo.
@riverpod
Future<String?> localIp(Ref ref) {
  final repository = ref.watch(roomRepositoryProvider);
  return repository.getLocalIpAddress();
}

/// Reloj de la frecu: la hora con la que se calcula su nota si no viene dada.
///
/// Se inyecta para que las pruebas fijen la hora en lugar de leer la del
/// teléfono.
@riverpod
DateTime Function() roomClock(Ref ref) => DateTime.now;

/// Cada cuánto se renuevan las credenciales TURN de una frecu por internet:
/// el punto de encuentro las da por 15 min (`TURN_TTL_SECONDS = 900`), así
/// que se renuevan con 5 min de margen.
const Duration turnRenewalInterval = Duration(minutes: 10);

/// Alias para consistencia de nomenclatura con la clase Notifier.
RoomNotifierProvider get roomNotifierProvider => roomProvider;

/// Gestor del ciclo de vida y estado de la sala activa.
@Riverpod(keepAlive: true)
class RoomNotifier extends _$RoomNotifier {
  /// Sigue el alias de la frecu por internet que da el punto de encuentro.
  StreamSubscription<String?>? _alias;

  /// Avisa a la voz de cada cambio de primer a segundo plano, para espaciar
  /// sus sondeos ([VoiceRepository.setInBackground]).
  AppLifecycleListener? _lifecycle;

  /// Sube al empezar a unir la voz a una frecu y al salir: lo que llega
  /// tarde de la anterior (sus credenciales TURN) se descarta.
  int _voiceSession = 0;

  /// Renueva las credenciales TURN de la frecu por internet antes de que
  /// venzan ([turnRenewalInterval]).
  Timer? _turnTimer;

  /// Cada `welcome` de la frecu por internet, que también las renueva.
  StreamSubscription<RoomStatus>? _welcomes;

  @override
  Room? build() {
    ref
      ..onDispose(_stopFollowingAlias)
      ..onDispose(_stopTurnRenewal);
    _listenLifecycle();
    _sampleDiagnostics();
    return null;
  }

  /// En debug y profile escribe el estado de la frecu en el registro de
  /// diagnóstico ([DiagnosticSampler]); en release y en pruebas, nada.
  void _sampleDiagnostics() {
    if (!diagnosticLogActive) return;
    final sampler = DiagnosticSampler(ref);
    listenSelf((_, room) => sampler.onRoom(room));
    ref.onDispose(sampler.dispose);
  }

  void _listenLifecycle() {
    try {
      final listener = AppLifecycleListener(
        onStateChange: (state) {
          if (ref.read(voiceRepositoryProvider.exists)) {
            _pollVoiceFor(ref.read(voiceRepositoryProvider), state);
          }
        },
      );
      _lifecycle = listener;
      ref.onDispose(() {
        listener.dispose();
        if (identical(_lifecycle, listener)) _lifecycle = null;
      });
    } on Object catch (error, stackTrace) {
      // Sin `WidgetsBinding` (p. ej. una prueba sin él) la voz sondea al
      // ritmo de primer plano.
      AppLogger.w('Could not follow the app lifecycle', error, stackTrace);
    }
  }

  /// Ajusta los sondeos de [voice] al estado [state] de la app.
  void _pollVoiceFor(VoiceRepository voice, AppLifecycleState? state) {
    try {
      voice.setInBackground(reconnectsInBackground(state));
    } on Object catch (error, stackTrace) {
      AppLogger.w('Could not set the voice polling', error, stackTrace);
    }
  }

  /// Crea una nueva frecu como anfitrión.
  ///
  /// La frecu lleva la [note] que mostraba la nueva frecu, sin recalcularla,
  /// y el servidor la envía en `welcome` a quien se une. Sin [note], la
  /// calcula una sola vez con su hora de apertura y las [nearbyNotes] de las
  /// frecus cercanas.
  ///
  /// Con [wifi] (la red de la frecu que creó este teléfono), la invitación
  /// la lleva. [reach] dice si se une en la red local o por internet.
  Future<Result<Room>> createRoom({
    required String name,
    required String accessCode,
    String? displayName,
    Iterable<RoomNote> nearbyNotes = const [],
    RoomNote? note,
    WifiCredentials? wifi,
    RoomReach reach = RoomReach.local,
  }) async {
    final repository = ref.read(roomRepositoryProvider);
    final voice = _voiceListening();
    final resolvedNote =
        note ??
        const AssignRoomNote().assign(
          createdAt: ref.read(roomClockProvider)(),
          nearbyNotes: nearbyNotes,
        );
    final result = await repository.createRoom(
      name: name,
      accessCode: accessCode,
      displayName: displayName ?? t.room.host,
      note: resolvedNote,
      reach: reach,
    );
    switch (result) {
      case Success(:final data):
        final room = data.copyWith(
          note: resolvedNote,
          wifi: wifi,
          hosting: true,
        );
        state = room;
        _followAlias(repository);
        unawaited(_joinVoice(repository, voice, room));
        return Result.success(room);
      case FailureResult():
        return result;
    }
  }

  /// Se une a una frecu remota por IP y código de acceso.
  ///
  /// La frecu activa lleva la nota que el anfitrión envía en `welcome`, también
  /// al unirse por IP; si no la envía, la [note] que trajo la invitación (mDNS
  /// o QR), sin recalcularla, y sin ninguna de las dos queda sin nota.
  ///
  /// [wifi] es la red de la frecu que traía la invitación: quien está en la
  /// frecu la comparte al invitar. Antes de conectar, en Android la app se
  /// ata a la Wi-Fi en la que está el anfitrión: sin internet, no es la red
  /// por defecto si hay datos móviles.
  Future<Result<Room>> joinRoom({
    required String hostAddress,
    required int port,
    required String accessCode,
    required String displayName,
    RoomNote? note,
    WifiCredentials? wifi,
    String? pin,
  }) async {
    final repository = ref.read(roomRepositoryProvider);
    final voice = _voiceListening();
    await ref.read(wifiJoinRepositoryProvider).route(hostAddress);
    final result = await repository.joinRoom(
      hostAddress: hostAddress,
      port: port,
      accessCode: accessCode,
      displayName: displayName,
      pin: pin,
    );
    switch (result) {
      case Success(:final data):
        final room = data.copyWith(note: data.note ?? note, wifi: wifi);
        state = room;
        unawaited(_joinVoice(repository, voice, room));
        return Result.success(room);
      case FailureResult():
        return result;
    }
  }

  /// Se une a una frecu abierta por internet, por su [internetId] (lo trae
  /// el QR o el enlace), a través del punto de encuentro.
  ///
  /// Antes suelta cualquier Wi-Fi a la que la app se haya atado: una red sin
  /// internet no llega a la nube.
  Future<Result<Room>> joinInternetRoom({
    required String internetId,
    required String accessCode,
    required String displayName,
    RoomNote? note,
  }) async {
    final repository = ref.read(roomRepositoryProvider);
    final voice = _voiceListening();
    await ref.read(wifiJoinRepositoryProvider).release();
    final result = await repository.joinInternetRoom(
      internetId: internetId,
      accessCode: accessCode,
      displayName: displayName,
    );
    switch (result) {
      case Success(:final data):
        final room = data.copyWith(note: data.note ?? note);
        state = room;
        // Si este teléfono toma la frecu, el punto de encuentro le da el
        // alias.
        _followAlias(repository);
        unawaited(_joinVoice(repository, voice, room));
        return Result.success(room);
      case FailureResult():
        return result;
    }
  }

  /// Abandona la frecu activa: primero suelta la voz (enlaces, micrófono y
  /// sesión de audio) y después la señalización.
  Future<Result<void>> leaveRoom() async {
    // Con la app cerrándose, los repositorios ya se sueltan solos.
    if (!ref.mounted) return const Result<void>.success(null);
    Result<void> result;
    try {
      final repository = ref.read(roomRepositoryProvider);
      _leaveVoice();
      result = await repository.leaveRoom();
    } on Object catch (error, stackTrace) {
      AppLogger.e('Error leaving room', error, stackTrace);
      result = Result.failure(Failure.unexpected(error: error));
    }
    if (ref.mounted) {
      _stopFollowingAlias();
      state = null;
      _releaseNetwork();
    }
    return result;
  }

  /// El anfitrión pasa la frecu a [peerId] y sale de ella: suelta la voz y
  /// la red como al salir. Si no se pudo pasar, sigue en la frecu.
  Future<Result<void>> handOverAndLeave(String peerId) async {
    final handover = ref.read(roomHandoverProvider);
    if (handover == null) return leaveRoom();
    final result = await handover.handOver(peerId);
    if (result.isFailure || !ref.mounted) return result;
    _leaveVoice();
    _stopFollowingAlias();
    state = null;
    _releaseNetwork();
    return result;
  }

  /// Copia en la frecu por internet el alias que da el punto de encuentro a
  /// [repository] (si lo da), para el enlace corto, mientras dure la frecu.
  void _followAlias(RoomRepository repository) {
    _stopFollowingAlias();
    if (repository case final RoomAliasSource source) {
      _alias = source.watchAlias().listen(_useAlias);
    }
  }

  void _useAlias(String? alias) {
    final room = state;
    if (room == null || room.internetId == null || room.alias == alias) return;
    state = room.copyWith(alias: alias);
  }

  void _stopFollowingAlias() {
    unawaited(_alias?.cancel());
    _alias = null;
  }

  /// Otra persona (o este teléfono) lleva ahora la frecu: la invitación
  /// lleva su IP y, si la recibió este teléfono, la lleva él. Si este
  /// teléfono la cedió a un turno que gana (`outranked`), deja de llevarla.
  void applyHostChange(HostChange change) {
    final room = state;
    if (room == null) return;
    final ceded = change.reason == HostChangeReason.outranked;
    state = room.copyWith(
      hostAddress: change.hostAddress,
      port: change.port,
      tlsPin: change.pin,
      hosting: change.you || (room.hosting && !ceded),
      inherited: change.you || (room.inherited && !ceded),
    );
  }

  /// Deja de transmitir y cierra los enlaces de voz ya; soltar el micrófono
  /// y la sesión de audio termina por su cuenta.
  void _leaveVoice() {
    _newVoiceSession();
    if (!ref.read(voiceRepositoryProvider.exists)) return;
    try {
      unawaited(
        ref.read(voiceRepositoryProvider).leaveMesh().catchError((
          Object error,
          StackTrace stack,
        ) {
          AppLogger.w('Could not leave the voice mesh', error, stack);
        }),
      );
    } on Object catch (error, stackTrace) {
      AppLogger.w('Could not leave the voice mesh', error, stackTrace);
    }
  }

  /// La red de la frecu se volvió a crear: la invitación lleva la nueva red
  /// y, si cambió, la nueva IPv4 del anfitrión.
  void useNetwork(WifiCredentials wifi, {String? hostAddress}) {
    final room = state;
    if (room == null) return;
    state = room.copyWith(
      wifi: wifi,
      hostAddress: hostAddress ?? room.hostAddress,
    );
  }

  /// Sin frecu, el teléfono suelta la red de la frecu: el invitado vuelve a
  /// su Wi-Fi y el anfitrión apaga la que creó.
  void _releaseNetwork() {
    try {
      unawaited(ref.read(wifiJoinRepositoryProvider).release());
      if (ref.read(localHotspotProvider.exists)) {
        unawaited(ref.read(localHotspotProvider.notifier).stop());
      }
    } on Object catch (error, stackTrace) {
      AppLogger.w('Could not release the room network', error, stackTrace);
    }
  }

  /// Repositorio de voz, creado antes de crear o unirse para que escuche el
  /// `welcome` y las offers desde el principio.
  VoiceRepository? _voiceListening() {
    try {
      final voice = ref.read(voiceRepositoryProvider);
      if (_lifecycle != null) {
        _pollVoiceFor(voice, WidgetsBinding.instance.lifecycleState);
      }
      return voice;
    } on Object catch (error, stackTrace) {
      AppLogger.w('Voice is not available', error, stackTrace);
      return null;
    }
  }

  /// Une la voz a la malla con el id local y quienes ya estaban, aunque el
  /// `welcome` se haya consumido antes de que la voz existiera. Es
  /// idempotente: si la voz ya entró con ese id, no hace nada.
  ///
  /// En una frecu por internet, antes pide los STUN y TURN (como mucho unos
  /// segundos; si no llegan, queda el STUN público). Si mientras tanto se
  /// salió o se entró a otra frecu, la voz no entra; si se reconectó, entra
  /// con el id nuevo.
  Future<void> _joinVoice(
    RoomRepository rooms,
    VoiceRepository? voice,
    Room room,
  ) async {
    final session = _newVoiceSession();
    if (voice == null || rooms.localParticipantId == null) return;
    final internetId = room.internetId;
    final iceServers = internetId == null
        ? const <IceServer>[]
        : await ref.read(turnCredentialsProvider).fetch(internetId);
    if (!_isVoiceSession(session)) return;
    final localId = rooms.localParticipantId;
    if (localId == null) return;
    // Android muestra un permiso a la vez: el de notificaciones va después
    // del micrófono, que se pide al unirse la voz.
    unawaited(
      _joinMesh(
        rooms,
        voice,
        localId,
        iceServers,
        session,
      ).then((_) => _askNotifications(session)),
    );
    if (internetId != null) _renewTurn(rooms, voice, internetId, session);
  }

  /// Pide el permiso de notificaciones si falta, una vez por frecu ([session]
  /// es su sesión de voz): sin él, Android no muestra la tarjeta de la frecu
  /// aunque el servicio corra (p. ej. si se negó en la bienvenida o Android
  /// restauró la copia de seguridad sin los permisos). Si la persona lo
  /// concede, la tarjeta se vuelve a publicar; si lo niega, la frecu sigue
  /// igual. Sin tarjeta (iOS) no se pide.
  Future<void> _askNotifications(int session) async {
    try {
      if (!_isVoiceSession(session)) return;
      final card = ref.read(foregroundServiceDataSourceProvider);
      if (!card.isAvailable) return;
      final asked = await AskRoomNotifications(
        ref.read(permissionRepositoryProvider),
      )(const NoParams());
      if (asked.dataOrNull != RoomNotificationsAsk.granted) return;
      if (_isVoiceSession(session)) await card.refreshCard();
    } on Object catch (error, stackTrace) {
      AppLogger.w('Could not ask for notifications', error, stackTrace);
    }
  }

  /// Empieza una sesión de voz nueva: lo pendiente de la anterior caduca y
  /// su renovación de TURN se para.
  int _newVoiceSession() {
    _stopTurnRenewal();
    return ++_voiceSession;
  }

  /// Si [session] sigue siendo la sesión de voz de la frecu activa.
  bool _isVoiceSession(int session) => ref.mounted && session == _voiceSession;

  /// Mientras dure la sesión de voz [session] de la frecu por internet
  /// [internetId], pide credenciales TURN nuevas cada [turnRenewalInterval]
  /// y en cada `welcome` (al reconectar o al tomar la frecu), y se las da a
  /// [voice] para los enlaces que se creen después; los vivos siguen igual.
  /// Una respuesta sin TURN (el punto de encuentro falló) no reemplaza las
  /// que había.
  void _renewTurn(
    RoomRepository rooms,
    VoiceRepository voice,
    String internetId,
    int session,
  ) {
    Future<void> renew() async {
      try {
        final servers = await ref
            .read(turnCredentialsProvider)
            .fetch(internetId);
        if (_isVoiceSession(session) && _carriesTurn(servers)) {
          voice.useIceServers(servers);
        }
      } on Object catch (error, stackTrace) {
        AppLogger.w('Could not renew the TURN credentials', error, stackTrace);
      }
    }

    _turnTimer = Timer.periodic(turnRenewalInterval, (_) => unawaited(renew()));
    try {
      // `watchStatus` empieza con el estado actual; después, cada
      // `connected` es un `welcome`.
      _welcomes = rooms.watchStatus().skip(1).listen(
        (status) {
          if (status == const RoomStatus.connected()) unawaited(renew());
        },
        onError: (Object error) =>
            AppLogger.w('Room status error while renewing TURN: $error'),
      );
    } on Object catch (error, stackTrace) {
      AppLogger.w('Could not follow the room welcomes', error, stackTrace);
    }
  }

  void _stopTurnRenewal() {
    _turnTimer?.cancel();
    _turnTimer = null;
    unawaited(_welcomes?.cancel());
    _welcomes = null;
  }

  /// Si [servers] trae algún TURN (`turn:` o `turns:`).
  static bool _carriesTurn(List<IceServer> servers) => servers.any(
    (server) => server.urls.any(
      (url) => url.startsWith('turn:') || url.startsWith('turns:'),
    ),
  );

  Future<void> _joinMesh(
    RoomRepository rooms,
    VoiceRepository voice,
    String localId,
    List<IceServer> iceServers,
    int session,
  ) async {
    try {
      final present = await rooms.watchParticipants().first;
      if (!_isVoiceSession(session)) return;
      // Quien llega ofrece a los que ya estaban, que van antes en la lista.
      final earlier = [for (final participant in present) participant.id]
          .takeWhile((id) => id != localId)
          .toList();
      await voice.joinMesh(
        localPeerId: localId,
        peerIds: earlier,
        iceServers: iceServers,
      );
    } on Object catch (error, stackTrace) {
      AppLogger.w('Could not join the voice mesh', error, stackTrace);
    }
  }
}
