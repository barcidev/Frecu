import 'dart:async';
import 'dart:math' as math;

import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/app/router/app_router.gr.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/motion/reduced_motion.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/core/design/widgets/fr_banner.dart';
import 'package:frecu/core/design/widgets/fr_scaffold.dart';
import 'package:frecu/core/design/widgets/fr_toast.dart';
import 'package:frecu/core/haptics/haptics.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/location/presentation/location_labels.dart';
import 'package:frecu/features/location/presentation/providers/location_provider.dart';
import 'package:frecu/features/location/presentation/widgets/sharing_location_tag.dart';
import 'package:frecu/features/messages/presentation/widgets/sos_alert_layer.dart';
import 'package:frecu/features/room/domain/entities/audio_route.dart';
import 'package:frecu/features/room/domain/entities/link_quality.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/entities/room_succession.dart';
import 'package:frecu/features/room/domain/entities/talk_mode.dart';
import 'package:frecu/features/room/presentation/pages/room_bluetooth_invite.dart';
import 'package:frecu/features/room/presentation/pages/room_haptics.dart';
import 'package:frecu/features/room/presentation/pages/room_messages.dart';
import 'package:frecu/features/room/presentation/pages/room_nfc_share.dart';
import 'package:frecu/features/room/presentation/pages/room_notification.dart';
import 'package:frecu/features/room/presentation/pages/room_proximity.dart';
import 'package:frecu/features/room/presentation/pages/room_state.dart';
import 'package:frecu/features/room/presentation/pages/room_volume_ptt.dart';
import 'package:frecu/features/room/presentation/pages/room_wind_filter.dart';
import 'package:frecu/features/room/presentation/providers/host_silence_provider.dart';
import 'package:frecu/features/room/presentation/providers/reconnect_countdown_provider.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/room/presentation/widgets/audio_route_sheet.dart';
import 'package:frecu/features/room/presentation/widgets/host_silence.dart';
import 'package:frecu/features/room/presentation/widgets/internet_room_tag.dart';
import 'package:frecu/features/room/presentation/widgets/invite_sheet.dart';
import 'package:frecu/features/room/presentation/widgets/leave_sheet.dart';
import 'package:frecu/features/room/presentation/widgets/mic_control_section.dart';
import 'package:frecu/features/room/presentation/widgets/room_closed_view.dart';
import 'package:frecu/features/room/presentation/widgets/room_handover.dart';
import 'package:frecu/features/room/presentation/widgets/room_header.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_scene.dart';
import 'package:frecu/features/room/presentation/widgets/room_network_notice.dart';
import 'package:frecu/features/room/presentation/widgets/room_note_chip.dart';
import 'package:frecu/features/room/presentation/widgets/room_sheets.dart';
import 'package:frecu/features/room/presentation/widgets/room_talk.dart';
import 'package:frecu/features/settings/presentation/providers/preferences_provider.dart';
import 'package:frecu/features/settings/presentation/providers/vibration_provider.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/widgets/share_audio_sheet.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_clock.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_limit_sheet.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_strip.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Pantalla de la frecu activa (comunicador de voz).
@RoutePage()
class RoomPage extends ConsumerStatefulWidget {
  /// Constructor constante.
  const RoomPage({@pathParam required this.roomId, super.key});

  /// Identificador de la sala activa.
  final String roomId;

  @override
  ConsumerState<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends ConsumerState<RoomPage> {
  /// Lugar de cada participante en la malla, con la misma secuencia que
  /// [RoomMesh], para dar a la isla y al núcleo el color de quien habla.
  Map<String, int> _slots = const {};

  /// Mayor número de personas que hubo a la vez en la malla.
  int _peak = 0;

  /// Vibración con los cambios de la frecu.
  final RoomHaptics _haptics = RoomHaptics();

  /// Botón de volumen para hablar (Android).
  final RoomVolumePtt _volume = RoomVolumePtt();

  /// Auricular al acercar el teléfono a la oreja.
  final RoomProximity _proximity = RoomProximity();

  /// Tarjeta de reproductor de la frecu (Android).
  final RoomNotification _notification = RoomNotification();

  /// Filtro de viento del micrófono.
  final RoomWindFilter _wind = RoomWindFilter();
  final RoomBluetoothInvite _bluetooth = RoomBluetoothInvite();
  final RoomNfcShare _nfc = RoomNfcShare();

  /// Mensajes rápidos: enviar y avisar de los que llegan.
  late final RoomMessages _messages = RoomMessages(
    showEvent: _showEvent,
    colorOf: (person) => _colorOf(person.id, person.displayName),
  );

  /// Color de la firma de cada persona en la malla.
  Color _colorOf(String id, String name) => meshNodeColor(
    FrColors.dark,
    MeshNode(id: id, name: name, slot: _slots[id] ?? 0),
  );

  /// Nombre de la última persona que compartió audio, para el aviso del
  /// límite (cuando llega, ya dejó de compartir).
  String _lastSharer = '';

  /// Personas de la frecu (último build).
  List<Participant> _people = const [];

  /// Nombre de una persona de la frecu por su id.
  String _nameOf(String id) =>
      _people.where((p) => p.id == id).firstOrNull?.displayName ?? '';

  /// Color de la firma de una persona de la frecu por su id.
  Color _colorOfId(String id) => _colorOf(id, _nameOf(id));

  /// Resumen del cierre; mientras no es nulo se ve la pantalla de cierre.
  RoomClosure? _closure;

  /// Gestor de la frecu, guardado para poder salir al desmontar la pantalla.
  late final RoomNotifier _rooms;

  /// Ubicación compartida, guardada para dejar de compartir al desmontar.
  late final LocationSharing _location;

  /// Hay frecu activa (según el último build).
  bool _inRoom = false;

  /// Esta pantalla ya está saliendo de la frecu.
  bool _leaving = false;

  /// La persona propia es la anfitriona y cuántas más hay (último build).
  bool _host = false;
  int _others = 0;

  /// El micrófono no se pudo usar y el aviso no se cerró.
  bool _micUnavailable = false;

  /// Evento pasajero de la isla y su reloj.
  RoomIslandEvent? _event;
  Timer? _eventTimer;

  /// Ids que fueron de la persona propia (cambian al reconectar).
  final Set<String> _ownIds = {};

  /// Nivel de voz de cada persona por id; la malla lo lee sin que la
  /// pantalla se reconstruya.
  final ValueNotifier<Map<String, double>> _levels = ValueNotifier(const {});

  @override
  void initState() {
    super.initState();
    _rooms = ref.read(roomNotifierProvider.notifier);
    _location = ref.read(locationSharingProvider.notifier);
    _volume.start(ref);
    _proximity.start(ref);
    _wind.start(ref);
    _bluetooth.start(ref);
    _nfc.start(ref);
    _notification.start(ref, onInvite: _inviteFromNotification);
    // El audio compartido se escucha desde que se entra, aunque nadie
    // comparta todavía: así no se pierde el `share_audio` ni la oferta de
    // quien ya comparte.
    ref.read(sharedAudioProvider);
    _listenForLevels();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_startVoice()),
    );
  }

  /// Lleva los niveles de voz a [_levels] sin reconstruir la pantalla; solo
  /// avisa a la malla si cambian.
  void _listenForLevels() {
    void update(Object? _, Object? _) {
      final levels = voiceLevelsOf(
        ref,
        ref.read(roomRepositoryProvider).localParticipantId,
      );
      if (!mapEquals(levels, _levels.value)) _levels.value = levels;
    }

    ref
      ..listenManual(peerVoiceLevelsProvider, update, fireImmediately: true)
      ..listenManual(localVoiceLevelProvider, update, fireImmediately: true);
  }

  @override
  void dispose() {
    _levels.dispose();
    _eventTimer?.cancel();
    _volume.stop();
    _proximity.stop();
    _wind.stop();
    _bluetooth.stop();
    _nfc.stop();
    _notification.stop();
    // Si la pantalla se va sin salir de la frecu, sale: nunca deja servidor,
    // anuncio, servicio ni micrófono vivos.
    if (_inRoom && !_leaving && _closure == null) {
      _leaving = true;
      // Después del desmontaje: salir cambia la frecu activa y avisa a
      // quienes la miran, y esta pantalla ya no puede reconstruirse.
      final rooms = _rooms;
      scheduleMicrotask(() => unawaited(rooms.leaveRoom()));
    }
    // Fuera de la frecu nadie comparte su ubicación.
    final location = _location;
    scheduleMicrotask(() => unawaited(location.stop()));
    super.dispose();
  }

  /// Prepara el audio y aplica el modo de habla por defecto de Ajustes si es
  /// distinto del actual, sin abrir el micrófono. Si el micrófono no se
  /// puede usar, lo avisa con un acceso a los ajustes.
  Future<void> _startVoice() async {
    final voice = ref.read(voiceNotifierProvider.notifier);
    final audio = await voice.initialize();
    if (!mounted) return;
    if (audio.isFailure) setState(() => _micUnavailable = true);
    final preferences = await ref.read(preferencesProvider.future);
    if (!mounted) return;
    final mode = preferences.defaultTalkMode;
    if (ref.read(voiceNotifierProvider).talkMode == mode) return;
    // El modo por defecto nunca impide quedarse en la frecu.
    try {
      await voice.setTalkMode(mode);
    } on Object catch (error, stackTrace) {
      AppLogger.w('Could not apply the default talk mode', error, stackTrace);
    }
  }

  /// La red de la frecu la crea el teléfono del anfitrión: sin él, no hay.
  bool get _hostNetwork =>
      ref.read(roomNotifierProvider)?.hostOwnsNetwork ?? false;

  /// Confirma la salida con la hoja de salir: quien no es anfitrión vuelve
  /// al inicio y el anfitrión cierra la frecu y ve la pantalla de cierre.
  Future<void> _confirmLeave({required bool host, required int others}) async {
    if (host && others > 0 && _heirs != null) {
      return _leaveWithHandover(others);
    }
    final confirmed = await LeaveSheet.show(
      context,
      host: host,
      others: others,
      hostNetwork: _hostNetwork,
    );
    if (!confirmed) return;
    await _leave(host: host);
  }

  /// Quienes pueden recibir una frecu con traspaso (por internet, o local en
  /// una Wi-Fi que no crea el teléfono del anfitrión), en orden de sucesión;
  /// nulo si no se puede pasar. Quien entró desde el navegador no está en la
  /// sucesión: con solo ellos, la frecu se cierra.
  List<RoomMember>? get _heirs {
    final room = ref.read(roomNotifierProvider);
    final succession = ref.read(roomHandoverProvider)?.succession;
    if (room == null || !room.handover) return null;
    if (succession == null || !succession.handover) return null;
    final localId = ref.read(roomRepositoryProvider).localParticipantId;
    final members = [
      for (final member in succession.members)
        if (member.id != localId) member,
    ];
    return members.isEmpty ? null : members;
  }

  /// Salir de una frecu con traspaso: «¿Qué pasa con la frecu?» y, para que
  /// siga, «¿Quién lleva la frecu?»; quien sale vuelve al inicio.
  Future<void> _leaveWithHandover(int others) async {
    final choice = await HandoverChoiceSheet.show(context, others: others);
    if (choice == null || !mounted) return;
    final members = _heirs;
    if (choice == HandoverChoice.close || members == null) {
      return _leave(host: true);
    }
    final peerId = await HandoverPickSheet.show(
      context,
      members: members,
      colorOf: _colorOf,
    );
    if (peerId != null && mounted) await _handOver(peerId);
  }

  /// Pasa la frecu a [peerId] y vuelve al inicio; si no se pudo, sigue.
  Future<void> _handOver(String peerId) async {
    if (_leaving || _closure != null) return;
    _leaving = true;
    final passed = await _rooms.handOverAndLeave(peerId);
    if (!mounted) return;
    if (passed.isFailure) {
      _leaving = false;
      return;
    }
    _exitToLobby();
  }

  /// Sale de la frecu como al confirmar la hoja de salir: el anfitrión la
  /// cierra para todos y ve el cierre; quien se unió vuelve al inicio.
  Future<void> _leave({required bool host}) async {
    if (!mounted || _leaving || _closure != null) return;
    if (host) return _close(RoomClosureKind.hostClosed);
    _leaving = true;
    await _rooms.leaveRoom();
    if (!mounted) return;
    _exitToLobby();
  }

  /// Ya fuera de la frecu, vuelve al inicio.
  void _exitToLobby() {
    // Ya fuera de la frecu: sale aunque la pantalla bloquee el Atrás.
    final router = context.router;
    if (router.canPop()) {
      router.pop();
    } else {
      unawaited(router.replaceAll([const LobbyRoute()]));
    }
  }

  /// Atrás (gesto de iOS o botón de Android) no saca de la frecu: abre la
  /// hoja de salir, que para el anfitrión cierra la frecu para todos.
  void _onBack(bool didPop, Object? result) {
    if (didPop || _leaving || _closure != null) return;
    unawaited(_confirmLeave(host: _host, others: _others));
  }

  /// Cierra las hojas abiertas, suelta la frecu y muestra la pantalla de
  /// cierre de [kind].
  Future<void> _close(RoomClosureKind kind) async {
    if (_closure != null || !mounted) return;
    _eventTimer?.cancel();
    _event = null;
    Navigator.of(context).popUntil((route) => route is! PopupRoute);
    final room = ref.read(roomNotifierProvider);
    final createdAt = room?.createdAt;
    setState(
      () => _closure = RoomClosure(
        kind: kind,
        duration: createdAt == null
            ? Duration.zero
            : DateTime.now().difference(createdAt),
        people: _peak,
        note: room?.note,
      ),
    );
    await _rooms.leaveRoom();
  }

  /// Muestra el cierre si la frecu se cierra sin que esta persona salga.
  /// «Salir» de la notificación (Android) sale sin pedir confirmación.
  void _listenForNotificationLeave() {
    ref.listen<AsyncValue<int>>(notificationLeaveRequestsProvider, (_, next) {
      if (next.hasValue) unawaited(_leave(host: _host));
    });
  }

  void _listenForClose() {
    ref.listen<AsyncValue<RoomStatus>>(roomStatusProvider, (previous, next) {
      next.value?.maybeWhen(
        closed: (reason) {
          unawaited(_location.stop());
          if (reason == 'user_left') return;
          unawaited(
            _close(
              reason != 'host_unreachable'
                  ? RoomClosureKind.closedByHost
                  : _hostNetwork
                  ? RoomClosureKind.lostHostNetwork
                  : RoomClosureKind.lostHost,
            ),
          );
        },
        orElse: () {},
      );
    });
  }

  /// Avisa en la isla quién entra y quién sale, por dónde sale el audio y
  /// cuándo vuelve la conexión (`App.event` del prototipo).
  void _listenForEvents() {
    ref
      ..listen<AsyncValue<List<Participant>>>(roomParticipantsProvider, (
        previous,
        next,
      ) {
        final before = previous?.value;
        final after = next.value;
        if (before == null || after == null || after.isEmpty) return;
        _onPeopleChanged(before, after);
      })
      ..listen<AudioRoute>(
        voiceNotifierProvider.select((voice) => voice.audioRoute),
        (previous, next) {
          if (previous == null || previous == next) return;
          final device = ref.read(voiceNotifierProvider).bluetoothName;
          _showEvent(
            RoomIslandEvent.route(
              name: audioRouteName(next, deviceName: device),
              icon: audioRouteIcon(next),
            ),
          );
        },
      )
      ..listen<Map<String, LinkQuality>>(
        voiceNotifierProvider.select((voice) => voice.peerQuality),
        (previous, next) => _onQualityChanged(previous ?? const {}, next),
      )
      ..listen<Set<String>>(
        locationSharingProvider.select((location) => location.behind),
        (previous, next) => _onBehindChanged(previous ?? const {}, next),
      )
      ..listen<AsyncValue<RoomStatus>>(roomStatusProvider, (previous, next) {
        final wasReconnecting =
            previous?.value?.maybeWhen(
              reconnecting: (_, _) => true,
              orElse: () => false,
            ) ??
            false;
        final connected =
            next.value?.maybeWhen(connected: () => true, orElse: () => false) ??
            false;
        if (wasReconnecting && connected) {
          _showEvent(const RoomIslandEvent.recovered());
        }
      });
  }

  /// «X · señal débil» cuando el enlace con alguien pasa a débil; avisa una
  /// vez por cada caída, y nada mientras sigue débil.
  void _onQualityChanged(
    Map<String, LinkQuality> before,
    Map<String, LinkQuality> after,
  ) {
    final people = ref.read(roomParticipantsProvider).value ?? const [];
    for (final MapEntry(key: id, value: quality) in after.entries) {
      if (quality != LinkQuality.weak || before[id] == LinkQuality.weak) {
        continue;
      }
      final person = people.where((p) => p.id == id).firstOrNull;
      if (person == null) continue;
      _showEvent(RoomIslandEvent.weak(name: person.displayName));
      return;
    }
  }

  /// «X se quedó atrás» (y vibra) cuando alguien más pasa a estar atrás.
  void _onBehindChanged(Set<String> before, Set<String> after) {
    final people = ref.read(roomParticipantsProvider).value ?? const [];
    final localId = ref.read(roomRepositoryProvider).localParticipantId;
    for (final id in after.difference(before)) {
      if (id == localId) continue;
      final person = people.where((p) => p.id == id).firstOrNull;
      if (person == null) continue;
      _showEvent(RoomIslandEvent.behind(name: person.displayName));
      unawaited(ref.read(vibrationProvider)(HapticPattern.alert));
      return;
    }
  }

  /// «X se unió» o «X salió»; los ids propios (que cambian al reconectar) no
  /// cuentan.
  void _onPeopleChanged(List<Participant> before, List<Participant> after) {
    final localId = ref.read(roomRepositoryProvider).localParticipantId;
    if (localId != null) _ownIds.add(localId);
    final beforeIds = {for (final p in before) p.id};
    final afterIds = {for (final p in after) p.id};
    final joined = [
      for (final p in after)
        if (!beforeIds.contains(p.id) && !_ownIds.contains(p.id)) p,
    ];
    // El anfitrión solo sale de una frecu que sigue cuando la pasa: eso lo
    // avisa el cambio de anfitrión.
    final left = [
      for (final p in before)
        if (!afterIds.contains(p.id) && !_ownIds.contains(p.id) && !p.isHost) p,
    ];
    if (joined.isNotEmpty) {
      final person = joined.last;
      if (person.web) return _showWebJoined(person);
      final slots = assignMeshSlots(
        previous: _slots,
        participants: after,
        localId: localId,
      );
      final node = MeshNode(
        id: person.id,
        name: person.displayName,
        slot: slots[person.id] ?? 0,
      );
      _showEvent(
        RoomIslandEvent.joined(
          name: person.displayName,
          color: meshNodeColor(FrColors.dark, node),
        ),
      );
    } else if (left.isNotEmpty) {
      _showEvent(RoomIslandEvent.left(name: left.last.displayName));
    }
  }

  /// «Nombre empezó a compartir audio» cuando empieza a compartir otra
  /// persona (`.sa-toast` del prototipo, sobre la malla).
  void _listenForShare() {
    ref.listen<String?>(
      sharedAudioProvider.select((share) => share.theirs?.sharerId),
      (previous, next) {
        if (next == null || next == previous || _closure != null) return;
        final name = _lastSharer = _nameOf(next);
        final size = MediaQuery.sizeOf(context);
        final padding = MediaQuery.paddingOf(context);
        showFrToast(
          context,
          FrToast.signature(
            name: name,
            color: _colorOfId(next),
            message: t.shareAudio.started(name: name),
          ),
          // A 178 px de arriba, como el prototipo; nunca más abajo que un
          // toast normal.
          bottom: math.max(
            112,
            size.height - padding.vertical - _shareToastTop - 46,
          ),
        );
      },
    );
  }

  /// Se acabó el audio compartido gratis de la frecu: a quien compartía, la
  /// hoja del límite; a quien escuchaba, un aviso corto con el porqué.
  void _listenForShareLimit() {
    ref.listen<AsyncValue<SharedAudioLimitHit>>(sharedAudioLimitProvider, (
      _,
      next,
    ) {
      final hit = next.value;
      if (hit == null || _closure != null) return;
      final hostName =
          _people.where((p) => p.isHost).firstOrNull?.displayName ?? '';
      if (hit.mine) {
        unawaited(
          SharedAudioLimitSheet.show(context, host: _host, hostName: hostName),
        );
        return;
      }
      final size = MediaQuery.sizeOf(context);
      final padding = MediaQuery.paddingOf(context);
      showFrToast(
        context,
        FrToast.drawn(
          icon: FrIcons.timer,
          message: t.shareAudio.limit.ended(name: _lastSharer),
        ),
        duration: const Duration(seconds: 4),
        bottom: math.max(
          112,
          size.height - padding.vertical - _shareToastTop - 46,
        ),
      );
    });
  }

  /// Distancia del aviso de compartir al borde de arriba.
  static const double _shareToastTop = 178;

  /// «X entró desde el navegador», con el globo, en lugar de «X se unió»:
  /// quien entra sin la app no oye con la pantalla apagada.
  void _showWebJoined(Participant person) {
    if (!mounted || _closure != null) return;
    showFrToast(
      context,
      FrToast.drawn(
        icon: FrIcons.globe,
        message: t.room.mesh.browserJoined(name: person.displayName),
      ),
    );
  }

  void _showEvent(RoomIslandEvent event) {
    if (!mounted || _closure != null) return;
    _eventTimer?.cancel();
    setState(() => _event = event);
    // La notificación también lo dice, aunque la pantalla esté apagada.
    _notification.showEvent(event);
    _eventTimer = Timer(RoomIslandEvent.duration, () {
      _notification.showEvent(null);
      if (mounted) setState(() => _event = null);
    });
  }

  /// Tocar la tarjeta de la frecu con el anfitrión solo abre el QR.
  void _inviteFromNotification() {
    final room = ref.read(roomNotifierProvider);
    if (!mounted || room == null || _closure != null) return;
    Navigator.of(context).popUntil((route) => route is! PopupRoute);
    unawaited(InviteSheet.show(context, room));
  }

  /// Estado de habla con los lugares de la malla al día.
  RoomTalk _talkOf(
    List<Participant> participants,
    String? localId,
    RoomStatus? status,
    VoiceState voice,
    HostSilence? silence,
  ) {
    _slots = assignMeshSlots(
      previous: _slots,
      participants: participants,
      localId: localId,
    );
    final talk = RoomTalk.from(
      status: status,
      mode: voice.talkMode,
      talking: voice.isTalking,
      nodes: buildMeshNodes(
        participants: participants,
        slots: _slots,
        localId: localId,
        speakingPeers: voice.speakingPeers,
        localTalking: voice.selfSpeaking,
        status: status,
      ),
      silence: silence,
    );
    _peak = math.max(_peak, talk.count);
    return talk;
  }

  @override
  Widget build(BuildContext context) {
    _listenForClose();
    _listenForNotificationLeave();
    _listenForEvents();
    _haptics.listen(ref);
    _messages.listen(ref);
    _listenForShare();
    _listenForShareLimit();
    final fr = context.fr;
    final closure = _closure;
    return PopScope<Object?>(
      canPop: closure != null || _leaving,
      onPopInvokedWithResult: _onBack,
      child: AnimatedSwitcher(
        duration: context.reduceMotion ? fr.motion.quick : fr.motion.smooth,
        child: closure == null
            ? KeyedSubtree(key: const ValueKey('room'), child: _room(context))
            : RoomClosedView(
                key: const ValueKey('closure'),
                closure: closure,
                onHome: () => unawaited(context.router.maybePop()),
              ),
      ),
    );
  }

  /// Frecu activa: isla, cabecera, malla y controles.
  Widget _room(BuildContext context) {
    final room = ref.watch(roomNotifierProvider);
    _inRoom = room != null;
    final voiceState = ref.watch(voiceNotifierProvider.select(_shownVoice));
    final localId = ref.watch(roomRepositoryProvider).localParticipantId;
    if (localId != null) _ownIds.add(localId);
    final silence = ref.watch(hostSilenceProvider);
    final (participants, status) = shownRoom(
      ref.watch(roomParticipantsProvider).value ?? const <Participant>[],
      ref.watch(roomStatusProvider).value,
      localId,
      voiceState,
      silence,
    );
    _people = participants;
    final talk = _talkOf(participants, localId, status, voiceState, silence);
    final host = participants.any((p) => p.id == localId && p.isHost);
    _host = host;
    _others = talk.count - 1;
    final onInvite = room == null
        ? null
        : () => unawaited(InviteSheet.show(context, room));

    return FrScaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: _roomColumn(
              room: room,
              participants: participants,
              localId: localId,
              status: status,
              voiceState: voiceState,
              talk: talk,
              host: host,
              onInvite: onInvite,
            ),
          ),
          // El SOS que llega tapa la frecu hasta que se atiende.
          const SosAlertLayer(),
        ],
      ),
    );
  }

  /// Isla, cabecera, malla, franja del audio compartido y controles.
  Widget _roomColumn({
    required Room? room,
    required List<Participant> participants,
    required String? localId,
    required RoomStatus? status,
    required VoiceState voiceState,
    required RoomTalk talk,
    required bool host,
    required VoidCallback? onInvite,
  }) {
    final (:supported, :look, :sharing) = ref.watch(
      sharedAudioProvider.select(_shareLook),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _island(talk),
        RoomHeader(
          room: room,
          participants: participants,
          localParticipantId: localId,
          onInvite: onInvite,
          onMessages: room == null
              ? null
              : () => unawaited(_messages.open(context, ref)),
          onLeave: () =>
              unawaited(_confirmLeave(host: host, others: talk.count - 1)),
          onShareAudio: supported && room != null
              ? () => unawaited(ShareAudioSheet.show(context, nameOf: _nameOf))
              : null,
          shareAudio: look,
        ),
        Expanded(
          child: _meshArea(participants, localId, status, voiceState, onInvite),
        ),
        SharedAudioStrip(
          nameOf: _nameOf,
          colorOf: _colorOfId,
          // Baja mientras alguien habla, propio o ajeno, como el audio.
          ducked:
              voiceState.speakingPeers.isNotEmpty || voiceState.selfSpeaking,
        ),
        _controls(voiceState, talk, compact: sharing),
      ],
    );
  }

  /// Lo que la pantalla muestra de la voz: todo menos si ya se preparó el
  /// audio y las rutas disponibles, que no se ven aquí.
  static VoiceState _shownVoice(VoiceState voice) => VoiceState(
    isTalking: voice.isTalking,
    voiceDetected: voice.voiceDetected,
    talkMode: voice.talkMode,
    audioRoute: voice.audioRoute,
    speakingPeers: voice.speakingPeers,
    mutedPeers: voice.mutedPeers,
    peerLinks: voice.peerLinks,
    peerQuality: voice.peerQuality,
    bluetoothName: voice.bluetoothName,
  );

  /// Lo que la cabecera y los controles necesitan del audio compartido: si
  /// se puede compartir, cómo se ve el botón y si hay franja.
  static ({bool supported, HeaderShareAudio look, bool sharing}) _shareLook(
    SharedAudioState share,
  ) => (
    supported: share.supported,
    look: share.mine
        ? HeaderShareAudio.mine
        : share.theirs != null
        ? HeaderShareAudio.theirs
        : HeaderShareAudio.idle,
    sharing: share.share != null,
  );

  /// Pastilla de ruta, selector de modo y núcleo PTT, al 76 % ([compact])
  /// con la franja del audio compartido.
  Widget _controls(VoiceState voice, RoomTalk talk, {required bool compact}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: MicControlSection(
          voiceState: voice,
          talk: talk,
          compact: compact,
          onRoute: () => unawaited(AudioRouteSheet.show(context)),
          micUnavailable: _micUnavailable,
          onTransmit: _onTransmit,
        ),
      );

  /// Isla de estado; solo ella se reconstruye con el reloj al aire y la
  /// cuenta atrás de la reconexión.
  Widget _island(RoomTalk talk) => Consumer(
    builder: (context, ref, _) {
      final onAirFor = ref.watch(onAirClockProvider);
      final retryIn = ref.watch(reconnectCountdownProvider);
      final silentFor = ref.watch(hostSilenceClockProvider);
      Widget island([RoomIslandShare? share]) => RoomStatusIsland(
        talk: talk,
        onAirFor: onAirFor,
        event: _event,
        retryIn: retryIn,
        silentFor: silentFor,
        share: share,
      );
      final share = ref.watch(
        sharedAudioProvider.select((audio) => audio.share),
      );
      if (share == null) return island();
      if (!share.mine) {
        return island(
          RoomIslandShare.theirs(
            name: _nameOf(share.sharerId),
            color: _colorOfId(share.sharerId),
          ),
        );
      }
      // El reloj del audio propio solo reconstruye la isla.
      return SharedAudioClock(
        startedAt: share.startedAt,
        builder: (context, time) => island(RoomIslandShare.mine(time: time)),
      );
    },
  );

  /// Malla de la frecu con quién habla, sus etiquetas de abajo y, encima,
  /// el aviso de eco (micrófono abierto con altavoz).
  Widget _meshArea(
    List<Participant> participants,
    String? localId,
    RoomStatus? status,
    VoiceState voice,
    VoidCallback? onInvite,
  ) {
    final room = ref.watch(roomNotifierProvider);
    final me = participants.where((p) => p.id == localId).firstOrNull;
    // En la red de la frecu (sin internet) no hay ruta hasta quienes
    // entraron por internet.
    final cutRemotes = room?.wifi != null && !(me?.remote ?? false);
    return Stack(
      children: [
        Positioned.fill(
          child: Center(
            child: _mesh(
              participants,
              localId,
              status,
              voice,
              onInvite,
              cutRemotes: cutRemotes,
            ),
          ),
        ),
        ..._bottomTags(room, participants),
        Positioned(
          left: 14,
          right: 14,
          top: 0,
          child: _notices(voice, onInvite),
        ),
      ],
    );
  }

  /// La malla; los niveles de voz le llegan por [_levels], sin reconstruirla.
  Widget _mesh(
    List<Participant> participants,
    String? localId,
    RoomStatus? status,
    VoiceState voice,
    VoidCallback? onInvite, {
    required bool cutRemotes,
  }) => Consumer(
    builder: (context, ref, _) {
      final location = ref.watch(locationSharingProvider);
      final share = ref.watch(
        sharedAudioProvider.select((audio) => audio.share),
      );
      return RoomMesh(
        participants: participants,
        localParticipantId: localId,
        speakingPeers: voice.speakingPeers,
        localTalking: voice.selfSpeaking,
        liveLevels: _levels,
        status: status,
        onInvite: onInvite,
        distances: {
          for (final id in location.peers.keys)
            if (location.towards(id) case final towards?)
              id: towardsLabel(towards),
        },
        behind: location.behind,
        cutRemotes: cutRemotes,
        sharingPeerId: share == null
            ? null
            : share.mine
            ? localId
            : share.sharerId,
      );
    },
  );

  /// Etiquetas bajo la malla: la tarjeta de la nota abajo a la izquierda
  /// (fuera de la cabecera, para no quitarle ancho al título) y, simétrica,
  /// «Por internet» abajo a la derecha.
  List<Widget> _bottomTags(Room? room, List<Participant> participants) {
    final internet =
        room?.internetId != null || participants.any((p) => p.remote);
    return [
      if (room?.note case final note?)
        Positioned(left: 18, bottom: 4, child: RoomNoteChip(note: note)),
      if (internet)
        const Positioned(right: 18, bottom: 4, child: InternetRoomTag()),
    ];
  }

  /// Avisos sobre la malla: ubicación compartida, red de la frecu, cambio
  /// de anfitrión, micrófono y eco.
  Widget _notices(VoiceState voice, VoidCallback? onInvite) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      // Recuerda que se comparte la ubicación, sin tapar la malla.
      const Align(alignment: Alignment.centerLeft, child: SharingLocationTag()),
      const RoomNetworkNotice(),
      HandoverNotice(onInvite: onInvite, colorOf: _colorOf),
      if (_micUnavailable) _micNotice(),
      EchoNotice(
        visible:
            voice.talkMode == TalkMode.openMic &&
            voice.audioRoute == AudioRoute.speaker,
      ),
    ],
  );

  /// Si abrir el micrófono falla, avisa que no está disponible; si vuelve a
  /// salir bien, quita el aviso.
  void _onTransmit(Result<void> result) {
    if (!mounted || result.isFailure == _micUnavailable) return;
    setState(() => _micUnavailable = result.isFailure);
  }

  /// Aviso de micrófono no disponible, con acceso a los ajustes.
  Widget _micNotice() {
    final copy = t.room.talk.mic;
    return FrBanner.drawn(
      key: const Key('mic_notice'),
      icon: FrIcons.micOff,
      tone: FrBannerTone.alert,
      title: copy.title,
      message: copy.message,
      actionLabel: copy.settings,
      onAction: () => unawaited(
        ref.read(voiceNotifierProvider.notifier).openMicrophoneSettings(),
      ),
      floating: true,
      dismissLabel: copy.dismiss,
      onDismiss: () => setState(() => _micUnavailable = false),
    );
  }
}
