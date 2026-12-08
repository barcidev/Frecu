part of 'voice_repository_impl.dart';

/// La voz ante la señalización: caída y vuelta de la conexión, `welcome`,
/// quién entra y sale, cambio de anfitrión y quién habla o se silenció.
extension _Mesh on VoiceRepositoryImpl {
  void _handleConnectionChange(bool connected) {
    if (connected || _meshPeerId == null) return;
    _dropped = true;
    if (_handover.keepsVoice) {
      // Con traspaso la malla entre invitados no depende del anfitrión: la
      // voz sigue y solo él deja de verse hablando.
      final host = _handover.hostId;
      if (host != null) _setSpeakingPeers({..._speakingPeers}..remove(host));
      return;
    }
    // Sin anfitrión no se transmite; al volver se retoma según el modo.
    _resumeOpenMic =
        _resumeOpenMic || (_talkMode == TalkMode.openMic && _isTalking);
    if (_isTalking) {
      _isTalking = false;
      _peerConnection.setMicrophoneEnabled(enabled: false, announce: false);
      VoiceRepositoryImpl._emit(_isTalkingController, false);
    }
    _syncVoiceActivity();
    _setSpeakingPeers(const {});
  }

  void _handleSignalingMessage(SignalingMessage msg) => switch (msg) {
    SignalingWelcomeMessage(:final peerId, :final participants) =>
      _handleWelcome(peerId, participants),
    SignalingTalkStateMessage(:final peerId, :final isSpeaking, :final muted) =>
      _handleTalkState(peerId, isSpeaking, muted: muted ?? false),
    SignalingPeerJoinedMessage() => _greetNewcomer(),
    SignalingPeerLeftMessage(:final peerId) => _forgetPeer(peerId),
    SignalingRoomStateMessage(:final state) => _dropHost(
      _handover.onRoomState(state, localId: _meshPeerId),
    ),
    SignalingRoomClosedMessage() => unawaited(leaveMesh()),
    // El resto de la señalización no toca la voz. Cada mensaje va nombrado
    // para que el compilador avise si llega uno nuevo.
    SignalingJoinMessage() => null,
    SignalingRejectedMessage() => null,
    SignalingOfferMessage() => null,
    SignalingAnswerMessage() => null,
    SignalingIceMessage() => null,
    SignalingQuickMessage() => null,
    SignalingPositionMessage() => null,
    SignalingPingMessage() => null,
    SignalingPongMessage() => null,
    SignalingHostHandoverMessage() => null,
    SignalingHostProbeMessage() => null,
    SignalingHostChangedMessage() => null,
    SignalingLeaveMessage() => null,
    SignalingShareAudioMessage() => null,
    SignalingShareOfferMessage() => null,
    SignalingShareAnswerMessage() => null,
    SignalingShareIceMessage() => null,
  };

  /// Quien llega no sabe si alguien ya habla o está silenciado.
  void _greetNewcomer() {
    if (_meshPeerId != null && (_isTalking || _talkMode == TalkMode.openMic)) {
      _announce();
    }
  }

  /// Quien se fue deja de hablar y de estar silenciado.
  void _forgetPeer(String peerId) {
    _setSpeakingPeers({..._speakingPeers}..remove(peerId));
    _setMutedPeers({..._mutedPeers}..remove(peerId));
  }

  /// `welcome` al entrar o volver a la frecu como [peerId].
  void _handleWelcome(String peerId, List<Participant> participants) {
    final previous = _meshPeerId;
    _dropHost(_handover.onWelcome(participants, localId: previous));
    // De vuelta a su mismo lugar (traspaso o lugar guardado): la malla
    // sigue y solo se rehacen los enlaces caídos.
    if (peerId == previous) {
      if (_dropped) _relink(peerId, participants);
      _dropped = false;
      unawaited(_resume());
      return;
    }
    _dropped = false;
    // Al abrir o unirse a la frecu, la primera entrada la hace `joinMesh`
    // (después de pedir STUN y TURN si es por internet).
    if (previous == null && _audio == null) return;
    // Al reconectar, el id viejo propio puede seguir en la lista un rato:
    // no se le ofrece.
    unawaited(
      joinMesh(
        localPeerId: peerId,
        peerIds: [
          for (final participant in participants)
            if (participant.id != peerId && participant.id != previous)
              participant.id,
        ],
        iceServers: _iceServers,
      ),
    );
  }

  /// Si la malla de [localPeerId] ya se había abierto sin servidores ICE y
  /// llegan después, rehace sus enlaces con los `iceServers` nuevos.
  Future<void> _upgradeIceLinks(
    String localPeerId,
    List<String> peerIds,
  ) async {
    final targets = {..._peerConnection.peerConnections.keys, ...peerIds}
      ..remove(localPeerId);
    for (final peerId in targets) {
      _peerConnection.closePeer(peerId);
    }
    await Future.wait([
      for (final peerId in targets) _peerConnection.connectToPeer(peerId),
    ]);
  }

  /// Al volver como [peerId] a su mismo lugar, vuelve a ofrecer a quien de
  /// [participants] no tiene enlace o lo tiene caído (reconectando o
  /// desconectado); los enlaces vivos siguen sin renegociar.
  void _relink(String peerId, List<Participant> participants) {
    final links = _peerConnection.links;
    for (final participant in participants) {
      final id = participant.id;
      if (id == peerId) continue;
      final link = links[id];
      if (link == PeerConnectionState.connected ||
          link == PeerConnectionState.connecting) {
        continue;
      }
      _peerConnection.closePeer(id);
      unawaited(_peerConnection.connectToPeer(id));
    }
  }

  /// Cambió quien lleva la frecu: se cierra solo el enlace con [host], el
  /// anfitrión que se fue; los demás siguen sin renegociar.
  void _dropHost(String? host) {
    if (host == null) return;
    _peerConnection.closePeer(host);
    _setSpeakingPeers({..._speakingPeers}..remove(host));
    _setMutedPeers({..._mutedPeers}..remove(host));
  }

  void _handleTalkState(String peerId, bool isSpeaking, {required bool muted}) {
    if (peerId == _meshPeerId) return;
    final speaking = {..._speakingPeers};
    if (isSpeaking) {
      speaking.add(peerId);
    } else {
      speaking.remove(peerId);
    }
    _setSpeakingPeers(speaking);
    final mutedPeers = {..._mutedPeers};
    if (muted) {
      mutedPeers.add(peerId);
    } else {
      mutedPeers.remove(peerId);
    }
    _setMutedPeers(mutedPeers);
  }

  void _setSpeakingPeers(Set<String> peers) {
    if (VoiceRepositoryImpl._sameSet(peers, _speakingPeers)) return;
    _speakingPeers = Set.unmodifiable(peers);
    VoiceRepositoryImpl._emit(_speakingPeersController, _speakingPeers);
    _otherAudio.update(_speakingPeers.isNotEmpty);
  }

  void _setMutedPeers(Set<String> peers) {
    if (VoiceRepositoryImpl._sameSet(peers, _mutedPeers)) return;
    _mutedPeers = Set.unmodifiable(peers);
    VoiceRepositoryImpl._emit(_mutedPeersController, _mutedPeers);
  }
}
