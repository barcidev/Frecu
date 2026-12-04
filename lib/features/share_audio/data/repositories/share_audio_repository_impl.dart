import 'dart:async';

import 'package:frecu/core/error/failure.dart';
import 'package:frecu/core/logging/app_logger.dart';
import 'package:frecu/core/result/result.dart';
import 'package:frecu/features/room/data/datasources/opus_sdp.dart';
import 'package:frecu/features/room/data/datasources/signaling_client_datasource.dart';
import 'package:frecu/features/room/data/models/signaling_message.dart';
import 'package:frecu/features/room/data/repositories/current_then.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/domain/repositories/room_repository.dart';
import 'package:frecu/features/room/domain/repositories/voice_repository.dart';
import 'package:frecu/features/share_audio/data/datasources/share_audio_capture_datasource.dart';
import 'package:frecu/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart';
import 'package:frecu/features/share_audio/data/models/share_audio_event.dart';
import 'package:frecu/features/share_audio/data/repositories/shared_audio_playback.dart';
import 'package:frecu/features/share_audio/domain/entities/audio_share.dart';
import 'package:frecu/features/share_audio/domain/repositories/share_audio_repository.dart';
import 'package:frecu/features/share_audio/domain/usecases/shared_audio_volume.dart';

/// Audio compartido sobre la señalización de la frecu (`share_audio`,
/// `share_offer`, `share_answer`, `share_ice`) y el canal nativo
/// `frecu/share_audio`, en enlaces aparte de la voz.
///
/// Quien comparte ofrece a cada persona un enlace de solo envío; quien lo oye
/// responde desde la fábrica de recepción nativa. Una persona a la vez: el
/// anfitrión arbitra y, si devuelve el `share_audio` de otra, se deja de
/// captar. El volumen y la curva de lo que suena viven en
/// [SharedAudioPlayback].
class ShareAudioRepositoryImpl implements ShareAudioRepository {
  /// Crea el repositorio y escucha la frecu desde ya.
  ///
  /// `iceServers` son los STUN y TURN de la voz, como mapas `{urls,
  /// username?, credential?}`. `fadeOver` y `fadeStep` fijan la entrada
  /// suave.
  ShareAudioRepositoryImpl({
    required this._capture,
    required this._receiver,
    required Stream<ShareAudioEvent> events,
    required SignalingClientDataSource signaling,
    required RoomRepository rooms,
    required VoiceRepository voice,
    required this._iceServers,
    DateTime Function()? clock,
    Duration fadeOver = sharedAudioFadeIn,
    Duration fadeStep = sharedAudioFadeStep,
  }) : _signaling = signaling,
       _rooms = rooms,
       _clock = clock ?? DateTime.now {
    _localId = rooms.localParticipantId;
    _playback = SharedAudioPlayback(
      capture: _capture,
      receiver: _receiver,
      voice: voice,
      clock: _clock,
      fadeOver: fadeOver,
      fadeStep: fadeStep,
    );
    _subscriptions.addAll([
      signaling.messages.listen(_onMessage),
      events.listen(_onEvent),
      rooms.watchStatus().listen(_onStatus),
    ]);
  }

  final ShareAudioCaptureDataSource _capture;
  final SharedAudioReceiverDataSource _receiver;
  final SignalingClientDataSource _signaling;
  final RoomRepository _rooms;
  final List<Map<String, Object?>> Function() _iceServers;
  final DateTime Function() _clock;
  late final SharedAudioPlayback _playback;

  final List<StreamSubscription<Object?>> _subscriptions = [];
  final StreamController<AudioShare?> _shareController =
      StreamController<AudioShare?>.broadcast();
  final StreamController<double> _levelController =
      StreamController<double>.broadcast();
  final StreamController<int> _listenersController =
      StreamController<int>.broadcast();
  final StreamController<bool> _limitController =
      StreamController<bool>.broadcast();

  /// Id propio del último `welcome` (o el de la frecu al crear el
  /// repositorio).
  String? _localId;
  AudioShare? _share;

  // Envío.
  bool _capturing = false;
  bool _starting = false;
  int _sendEpoch = 0;

  /// Sube con cada [stop], también sin captura: un permiso concedido
  /// después (la frecu ya se cerró) no empieza a compartir.
  int _stops = 0;
  final Set<String> _senders = {};
  final Set<String> _answered = {};

  // Recepción.
  String? _receiving;
  int _receiveEpoch = 0;

  /// Enlaces (de envío o de recepción) con su descripción ya puesta: sus
  /// candidatos van directo; los demás esperan en [_pendingIce].
  final Set<String> _ready = {};
  final Map<String, List<SignalingShareIceMessage>> _pendingIce = {};

  @override
  Future<bool> isSupported() => _capture.supported();

  @override
  Stream<AudioShare?> watchShare() =>
      currentThen(() => _share, _shareController.stream);

  @override
  Stream<double> watchLevel() => _levelController.stream;

  @override
  Stream<bool> watchLimitReached() => _limitController.stream;

  @override
  Stream<int> watchListeners() =>
      currentThen(() => _answered.length, _listenersController.stream);

  String get _from => _rooms.localParticipantId ?? _localId ?? '';

  // ---- Compartir ----

  @override
  Future<Result<void>> start() async {
    if (_capturing) return const Result.success(null);
    if (_starting) return const Result.failure(Failure.audio(message: 'busy'));
    if (_othersShare) {
      return const Result.failure(Failure.audio(message: 'busy'));
    }
    if (!_signaling.isConnected) {
      return const Result.failure(Failure.network());
    }
    _starting = true;
    try {
      return await _begin();
    } on Object catch (e) {
      return Result.failure(Failure.audio(message: '$e'));
    } finally {
      _starting = false;
    }
  }

  bool get _othersShare => _share != null && !_share!.mine;

  Future<Result<void>> _begin() async {
    final stops = _stops;
    if (!await _capture.supported()) {
      return const Result.failure(Failure.audio(message: 'unsupported'));
    }
    if (!await _capture.start()) {
      return const Result.failure(
        Failure.permissionDenied(permission: 'mediaProjection'),
      );
    }
    // Mientras se pedía el permiso se cerró la frecu (o se salió de ella):
    // sin soltar la captura, la frecu siguiente compartiría sin pedirlo.
    if (stops != _stops || !_signaling.isConnected) {
      await _capture.stop();
      return const Result.failure(Failure.network());
    }
    // Mientras se pedía el permiso empezó a compartir otra persona.
    if (_othersShare) {
      await _capture.stop();
      return const Result.failure(Failure.audio(message: 'busy'));
    }
    _capturing = true;
    _sendEpoch++;
    _setShare(AudioShare(sharerId: _from, mine: true, startedAt: _clock()));
    _announce();
    final participants = await _rooms.watchParticipants().first;
    _offerAll([for (final p in participants) p.id]);
    return const Result.success(null);
  }

  /// Avisa a la frecu que este teléfono comparte.
  void _announce() {
    if (!_signaling.isConnected) return;
    _signaling.send(SignalingMessage.shareAudio(peerId: _from, active: true));
  }

  /// Ofrece de nuevo a cada uno de [peerIds] (salvo el propio), cerrando el
  /// enlace anterior si lo había.
  void _offerAll(Iterable<String> peerIds, {String? skip}) {
    for (final peerId in peerIds) {
      if (peerId == _localId || peerId == skip || peerId == _from) continue;
      unawaited(_offer(peerId));
    }
  }

  Future<void> _offer(String peerId) async {
    final epoch = _sendEpoch;
    if (_senders.contains(peerId)) _dropSender(peerId);
    _senders.add(peerId);
    try {
      final raw = await _capture.createOffer(peerId, _iceServers());
      if (epoch != _sendEpoch || !_senders.contains(peerId)) return;
      final sdp = tuneOpusMusic(raw);
      await _capture.setLocalOffer(peerId, sdp);
      if (epoch != _sendEpoch || !_signaling.isConnected) return;
      _signaling.send(
        SignalingMessage.shareOffer(from: _from, to: peerId, sdp: sdp),
      );
    } on Object catch (e, st) {
      AppLogger.w('Could not offer the shared audio to $peerId', e, st);
    }
  }

  void _dropSender(String peerId) {
    _senders.remove(peerId);
    _forgetIce(peerId);
    if (_answered.remove(peerId)) _listenersChanged();
    unawaited(quietly(() => _capture.closePeer(peerId)));
  }

  Future<void> _onShareAnswer(String from, String sdp) async {
    if (!_capturing || !_senders.contains(from)) return;
    final epoch = _sendEpoch;
    try {
      await _capture.setRemoteAnswer(from, sdp);
    } on Object catch (e, st) {
      AppLogger.w('Could not set the shared audio answer of $from', e, st);
      return;
    }
    if (epoch != _sendEpoch || !_senders.contains(from)) return;
    _answered.add(from);
    _listenersChanged();
    _markReady(from);
  }

  @override
  Future<void> stop() async {
    _stops++;
    if (!_capturing) return;
    if (_signaling.isConnected) {
      _signaling.send(
        SignalingMessage.shareAudio(peerId: _from, active: false),
      );
    }
    await _releaseCapture();
    if (_share?.mine ?? false) _setShare(null);
  }

  /// Deja de captar y cierra los enlaces de envío, sin avisar a la frecu.
  Future<void> _releaseCapture() async {
    _capturing = false;
    _sendEpoch++;
    for (final peerId in _senders) {
      _forgetIce(peerId);
    }
    _senders.clear();
    if (_answered.isNotEmpty) {
      _answered.clear();
      _listenersChanged();
    }
    await quietly(_capture.stop);
  }

  // ---- Oír ----

  Future<void> _onShareOffer(String from, String sdp) async {
    if (_capturing || from == _localId) return;
    final share = _share;
    // Una oferta de quien no comparte: alguien a quien el anfitrión no dejó.
    if (share != null && share.sharerId != from) return;
    if (share == null) {
      _setShare(AudioShare(sharerId: from, mine: false, startedAt: _clock()));
    }
    _closeReceiver();
    _receiving = from;
    final epoch = ++_receiveEpoch;
    try {
      final raw = await _receiver.createAnswer(from, sdp, _iceServers());
      if (epoch != _receiveEpoch) return;
      final answer = tuneOpusMusic(raw);
      await _receiver.setLocalAnswer(from, answer);
      if (epoch != _receiveEpoch) return;
      _playback.play(PlaybackTarget.receiver);
      _markReady(from);
      if (_signaling.isConnected) {
        _signaling.send(
          SignalingMessage.shareAnswer(from: _from, to: from, sdp: answer),
        );
      }
    } on Object catch (e, st) {
      AppLogger.w('Could not answer the shared audio of $from', e, st);
    }
  }

  /// Cierra el enlace de recepción, si lo hay.
  void _closeReceiver() {
    final peerId = _receiving;
    _receiving = null;
    _receiveEpoch++;
    _playback.release(PlaybackTarget.receiver);
    if (peerId == null) return;
    _forgetIce(peerId);
    unawaited(quietly(() => _receiver.closePeer(peerId)));
  }

  /// Quien compartía dejó de hacerlo o se fue.
  void _forgetSharer() {
    _closeReceiver();
    if (_othersShare) _setShare(null);
  }

  // ---- Volumen ----

  @override
  Future<void> setVolume(double volume) async => _playback.setVolume(volume);

  @override
  Future<void> setMuted({required bool muted}) async =>
      _playback.setMuted(muted: muted);

  // ---- Candidatos ----

  void _onShareIce(SignalingShareIceMessage message) {
    final from = message.from;
    final sending = _capturing && _senders.contains(from);
    if (!sending && from != _receiving) return;
    if (!_ready.contains(from)) {
      (_pendingIce[from] ??= []).add(message);
      return;
    }
    _addIce(message, sending: sending);
  }

  void _addIce(SignalingShareIceMessage m, {required bool sending}) {
    unawaited(
      quietly(
        () => sending
            ? _capture.addIce(
                m.from,
                candidate: m.candidate,
                sdpMid: m.sdpMid,
                sdpMLineIndex: m.sdpMLineIndex,
              )
            : _receiver.addIce(
                m.from,
                candidate: m.candidate,
                sdpMid: m.sdpMid,
                sdpMLineIndex: m.sdpMLineIndex,
              ),
      ),
    );
  }

  /// La descripción de [peerId] ya está: pasan sus candidatos guardados.
  void _markReady(String peerId) {
    _ready.add(peerId);
    final pending = _pendingIce.remove(peerId) ?? const [];
    final sending = _capturing && _senders.contains(peerId);
    for (final message in pending) {
      _addIce(message, sending: sending);
    }
  }

  void _forgetIce(String peerId) {
    _ready.remove(peerId);
    _pendingIce.remove(peerId);
  }

  // ---- Señalización, canal y estado ----

  void _onMessage(SignalingMessage message) {
    switch (message) {
      case SignalingShareAudioMessage(
        :final peerId,
        :final active,
        :final left,
      ):
        _onShareAudio(peerId, active: active, left: left);
      case SignalingShareOfferMessage(:final from, :final sdp):
        unawaited(_onShareOffer(from, sdp));
      case SignalingShareAnswerMessage(:final from, :final sdp):
        unawaited(_onShareAnswer(from, sdp));
      case final SignalingShareIceMessage ice:
        _onShareIce(ice);
      case SignalingPeerJoinedMessage(:final participant):
        _onPeerJoined(participant.id);
      case SignalingPeerLeftMessage(:final peerId):
        _onPeerLeft(peerId);
      case SignalingWelcomeMessage(:final peerId, :final participants):
        _onWelcome(peerId, participants);
      case SignalingRoomClosedMessage():
        unawaited(_shutdown());
      default:
        break;
    }
  }

  /// `share_audio` de [peerId]; [left] son los segundos que quedan del
  /// tiempo gratis de la frecu (nulo, sin límite).
  void _onShareAudio(String peerId, {required bool active, int? left}) {
    final endsAt = left == null ? null : _clock().add(Duration(seconds: left));
    if (peerId == _localId) {
      _onOwnShareAudio(active: active, left: left, endsAt: endsAt);
      return;
    }
    if (!active) {
      if (_share?.sharerId == peerId && _othersShare) {
        _forgetSharer();
        if (left == 0) _limitReached(mine: false);
      }
      return;
    }
    // Otra persona comparte: si este teléfono también, el anfitrión no lo
    // dejó (o un anfitrión nuevo ya lo dejó a ella) y se deja de captar.
    if (_capturing) unawaited(_releaseCapture());
    if (_othersShare && _share!.sharerId == peerId) {
      _retime(endsAt);
      return;
    }
    _closeReceiver();
    _setShare(
      AudioShare(
        sharerId: peerId,
        mine: false,
        startedAt: _clock(),
        endsAt: endsAt,
      ),
    );
  }

  /// El anfitrión devuelve el `share_audio` propio: con `active` trae el
  /// tiempo gratis que queda; sin él y con `left: 0`, se acabó y se deja de
  /// captar.
  void _onOwnShareAudio({
    required bool active,
    required int? left,
    required DateTime? endsAt,
  }) {
    if (active) {
      if (_share?.mine ?? false) _retime(endsAt);
      return;
    }
    if (left != 0 || !_capturing) return;
    _stops++;
    unawaited(_releaseCapture());
    if (_share?.mine ?? false) _setShare(null);
    _limitReached(mine: true);
  }

  /// Cambia el final del tiempo gratis de quien comparte, si se movió más
  /// de un par de segundos (cada reenvío lo recalcula).
  void _retime(DateTime? endsAt) {
    final share = _share;
    if (share == null) return;
    final before = share.endsAt;
    final same = before == null || endsAt == null
        ? before == endsAt
        : before.difference(endsAt).abs() < const Duration(seconds: 2);
    if (!same) _setShare(share.copyWith(endsAt: endsAt));
  }

  void _limitReached({required bool mine}) {
    if (!_limitController.isClosed) _limitController.add(mine);
  }

  void _onPeerJoined(String peerId) {
    if (!_capturing || peerId == _localId) return;
    _announce();
    unawaited(_offer(peerId));
  }

  void _onPeerLeft(String peerId) {
    if (_senders.contains(peerId)) _dropSender(peerId);
    if (_othersShare && _share!.sharerId == peerId) _forgetSharer();
  }

  /// Al entrar o volver a la frecu como [peerId].
  void _onWelcome(String peerId, List<Participant> participants) {
    final previous = _localId;
    _localId = peerId;
    if (_capturing) {
      _resumeSharing(peerId, previous, participants);
      return;
    }
    final share = _share;
    if (share == null) return;
    final stillThere = participants.any((p) => p.id == share.sharerId);
    // Con otro id, quien comparte lo ve llegar (`peer_joined`) y le ofrece
    // de nuevo.
    if (!stillThere || peerId != previous) _forgetSharer();
  }

  /// De vuelta a la frecu mientras se comparte: sin pedir permiso, retoma la
  /// pista, avisa al anfitrión (que puede ser otro) y ofrece a todos.
  void _resumeSharing(
    String peerId,
    String? previous,
    List<Participant> participants,
  ) {
    final share = _share;
    if (share != null && share.sharerId != peerId) {
      _setShare(share.copyWith(sharerId: peerId));
    }
    unawaited(quietly(() => _capture.setSending(enabled: true)));
    _announce();
    for (final sender in [..._senders]) {
      _dropSender(sender);
    }
    _offerAll([for (final p in participants) p.id], skip: previous);
  }

  void _onEvent(ShareAudioEvent event) {
    switch (event) {
      case ShareAudioIceEvent(
        :final peerId,
        :final candidate,
        :final sdpMid,
        :final sdpMLineIndex,
      ):
        if (!_signaling.isConnected) return;
        _signaling.send(
          SignalingMessage.shareIce(
            from: _from,
            to: peerId,
            candidate: candidate,
            sdpMid: sdpMid,
            sdpMLineIndex: sdpMLineIndex,
          ),
        );
      case ShareAudioLevelEvent(:final value):
        if (_capturing && !_levelController.isClosed) {
          _levelController.add(value);
        }
      case ShareAudioStoppedEvent():
        unawaited(stop());
    }
  }

  void _onStatus(RoomStatus status) {
    status.maybeWhen(
      reconnecting: (_, _) {
        if (_capturing) {
          unawaited(quietly(() => _capture.setSending(enabled: false)));
        }
      },
      closed: (_) => unawaited(_shutdown()),
      idle: () => unawaited(_shutdown()),
      orElse: () {},
    );
  }

  /// Sin frecu: se deja de compartir y de oír.
  Future<void> _shutdown() async {
    await stop();
    _forgetSharer();
  }

  // ---- Utilidades ----

  void _setShare(AudioShare? share) {
    if (share == _share) return;
    _share = share;
    if (!_shareController.isClosed) _shareController.add(share);
  }

  /// Cambiaron quienes respondieron la oferta propia.
  void _listenersChanged() {
    if (!_listenersController.isClosed) {
      _listenersController.add(_answered.length);
    }
    _syncMonitor();
  }

  /// La escucha propia suena mientras se comparte y alguien respondió (antes
  /// WebRTC no lee la captura); se apaga antes de soltar la captura.
  void _syncMonitor() {
    final on = _capturing && _answered.isNotEmpty;
    if (on == (_playback.target == PlaybackTarget.monitor)) return;
    if (on) {
      unawaited(quietly(() => _capture.setMonitor(enabled: true)));
      _playback.play(PlaybackTarget.monitor);
    } else {
      _playback.release(PlaybackTarget.monitor);
      unawaited(quietly(() => _capture.setMonitor(enabled: false)));
    }
  }

  /// Deja de compartir y de escuchar.
  Future<void> dispose() async {
    _stops++;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _playback.dispose();
    if (_capturing) await _releaseCapture();
    _closeReceiver();
    await _shareController.close();
    await _limitController.close();
    await _levelController.close();
    await _listenersController.close();
  }
}
