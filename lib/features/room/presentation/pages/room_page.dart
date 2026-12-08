import 'dart:async';
import 'dart:math' as math;

import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/motion/reduced_motion.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/core/design/widgets/fr_scaffold.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/location/presentation/providers/location_provider.dart';
import 'package:frecu/features/messages/presentation/widgets/sos_alert_layer.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/presentation/pages/room_bluetooth_invite.dart';
import 'package:frecu/features/room/presentation/pages/room_haptics.dart';
import 'package:frecu/features/room/presentation/pages/room_island_events.dart';
import 'package:frecu/features/room/presentation/pages/room_leave.dart';
import 'package:frecu/features/room/presentation/pages/room_messages.dart';
import 'package:frecu/features/room/presentation/pages/room_notification.dart';
import 'package:frecu/features/room/presentation/pages/room_proximity.dart';
import 'package:frecu/features/room/presentation/pages/room_share_notices.dart';
import 'package:frecu/features/room/presentation/pages/room_state.dart';
import 'package:frecu/features/room/presentation/pages/room_volume_ptt.dart';
import 'package:frecu/features/room/presentation/pages/room_wind_filter.dart';
import 'package:frecu/features/room/presentation/providers/host_silence_provider.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/room/presentation/widgets/audio_route_sheet.dart';
import 'package:frecu/features/room/presentation/widgets/host_silence.dart';
import 'package:frecu/features/room/presentation/widgets/invite_sheet.dart';
import 'package:frecu/features/room/presentation/widgets/mic_control_section.dart';
import 'package:frecu/features/room/presentation/widgets/room_closed_view.dart';
import 'package:frecu/features/room/presentation/widgets/room_header.dart';
import 'package:frecu/features/room/presentation/widgets/room_live_island.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_area.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_scene.dart';
import 'package:frecu/features/room/presentation/widgets/room_talk.dart';
import 'package:frecu/features/settings/presentation/providers/preferences_provider.dart';
import 'package:frecu/features/share_audio/presentation/providers/share_audio_provider.dart';
import 'package:frecu/features/share_audio/presentation/widgets/share_audio_sheet.dart';
import 'package:frecu/features/share_audio/presentation/widgets/shared_audio_strip.dart';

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

  /// Mensajes rápidos: enviar y avisar de los que llegan.
  late final RoomMessages _messages = RoomMessages(
    showEvent: _showEvent,
    colorOf: (person) => _colorOf(person.id, person.displayName),
  );

  /// Avisos de la isla: quién entra y sale, ruta, señal y reconexión.
  late final RoomIslandEvents _events = RoomIslandEvents(
    showEvent: _showEvent,
    slots: () => _slots,
    active: () => mounted && _closure == null,
  );

  /// Avisos del audio compartido: quién empieza y el fin del gratis.
  late final RoomShareNotices _share = RoomShareNotices(
    nameOf: _nameOf,
    colorOf: _colorOfId,
    people: () => _people,
    host: () => _host,
    closed: () => _closure != null,
  );

  /// Color de la firma de cada persona en la malla.
  Color _colorOf(String id, String name) => meshNodeColor(
    FrColors.dark,
    MeshNode(id: id, name: name, slot: _slots[id] ?? 0),
  );

  /// Personas de la frecu (último build).
  List<Participant> _people = const [];

  /// Nombre de una persona de la frecu por su id.
  String _nameOf(String id) =>
      _people.where((p) => p.id == id).firstOrNull?.displayName ?? '';

  /// Color de la firma de una persona de la frecu por su id.
  Color _colorOfId(String id) => _colorOf(id, _nameOf(id));

  /// Resumen del cierre; mientras no es nulo se ve la pantalla de cierre.
  RoomClosure? _closure;

  /// Salida de la frecu: hoja de salir, traspaso y cierre que llega.
  late final RoomLeave _exit;

  /// Hay frecu activa (según el último build).
  bool _inRoom = false;

  /// La persona propia es la anfitriona y cuántas más hay (último build).
  bool _host = false;
  int _others = 0;

  /// El micrófono no se pudo usar y el aviso no se cerró.
  bool _micUnavailable = false;

  /// Evento pasajero de la isla y su reloj.
  RoomIslandEvent? _event;
  Timer? _eventTimer;

  /// Nivel de voz de cada persona por id; la malla lo lee sin que la
  /// pantalla se reconstruya.
  final ValueNotifier<Map<String, double>> _levels = ValueNotifier(const {});

  @override
  void initState() {
    super.initState();
    _exit = RoomLeave(
      rooms: ref.read(roomNotifierProvider.notifier),
      location: ref.read(locationSharingProvider.notifier),
      close: _close,
      closed: () => _closure != null,
      colorOf: _colorOf,
    );
    _volume.start(ref);
    _proximity.start(ref);
    _wind.start(ref);
    _bluetooth.start(ref);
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
    _notification.stop();
    // Si la pantalla se va sin salir de la frecu, sale: nunca deja servidor,
    // anuncio, servicio ni micrófono vivos.
    if (_inRoom && !_exit.leaving && _closure == null) {
      _exit.leaving = true;
      // Después del desmontaje: salir cambia la frecu activa y avisa a
      // quienes la miran, y esta pantalla ya no puede reconstruirse.
      final rooms = _exit.rooms;
      scheduleMicrotask(() => unawaited(rooms.leaveRoom()));
    }
    // Fuera de la frecu nadie comparte su ubicación.
    final location = _exit.location;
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

  /// Confirma la salida con la hoja de salir (ver [RoomLeave.confirm]).
  Future<void> _confirmLeave({required bool host, required int others}) =>
      _exit.confirm(context, ref, host: host, others: others);

  /// Atrás (gesto de iOS o botón de Android) no saca de la frecu: abre la
  /// hoja de salir, que para el anfitrión cierra la frecu para todos.
  void _onBack(bool didPop, Object? result) {
    if (didPop || _exit.leaving || _closure != null) return;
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
    await _exit.rooms.leaveRoom();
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
    _exit.listen(context, ref, host: () => _host);
    _events.listen(context, ref);
    _haptics.listen(ref);
    _messages.listen(ref);
    _share.listen(context, ref);
    final fr = context.fr;
    final closure = _closure;
    return PopScope<Object?>(
      canPop: closure != null || _exit.leaving,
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
    final voiceState = ref.watch(voiceNotifierProvider.select(shownVoice));
    final localId = ref.watch(roomRepositoryProvider).localParticipantId;
    if (localId != null) _events.ownIds.add(localId);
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
      sharedAudioProvider.select(shareLook),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoomLiveIsland(
          talk: talk,
          event: _event,
          nameOf: _nameOf,
          colorOf: _colorOfId,
        ),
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
          child: RoomMeshArea(
            participants: participants,
            localId: localId,
            status: status,
            voice: voiceState,
            onInvite: onInvite,
            levels: _levels,
            colorOf: _colorOf,
            micUnavailable: _micUnavailable,
            onDismissMic: () => setState(() => _micUnavailable = false),
          ),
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

  /// Si abrir el micrófono falla, avisa que no está disponible; si vuelve a
  /// salir bien, quita el aviso.
  void _onTransmit(Result<void> result) {
    if (!mounted || result.isFailure == _micUnavailable) return;
    setState(() => _micUnavailable = result.isFailure);
  }
}
