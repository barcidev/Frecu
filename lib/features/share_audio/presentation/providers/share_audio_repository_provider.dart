import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:frecu/features/room/presentation/providers/voice_provider.dart';
import 'package:frecu/features/share_audio/data/datasources/share_audio_capture_datasource.dart';
import 'package:frecu/features/share_audio/data/datasources/share_audio_channel.dart';
import 'package:frecu/features/share_audio/data/datasources/shared_audio_receiver_datasource.dart';
import 'package:frecu/features/share_audio/data/repositories/share_audio_repository_impl.dart';
import 'package:frecu/features/share_audio/domain/repositories/share_audio_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'share_audio_repository_provider.g.dart';

/// Repositorio del audio compartido sobre la señalización de la frecu y el
/// canal `frecu/share_audio`. Vive mientras la app: la frecu lo lee al
/// entrar, para no perderse un `share_audio` ni una oferta.
@Riverpod(keepAlive: true)
ShareAudioRepository shareAudioRepository(Ref ref) {
  final channel = ShareAudioChannel();
  final peerConnection = ref.watch(peerConnectionDataSourceProvider);
  // Con FRECU_FORCE_RELAY, los enlaces aparte piden solo candidatos de relevo.
  final policy = peerConnection.forceRelay ? 'relay' : null;
  final repository = ShareAudioRepositoryImpl(
    capture: ShareAudioCaptureDataSource(channel, iceTransportPolicy: policy),
    receiver: SharedAudioReceiverDataSource(
      channel,
      iceTransportPolicy: policy,
    ),
    events: channel.events,
    signaling: ref.watch(signalingClientProvider),
    rooms: ref.watch(roomRepositoryProvider),
    voice: ref.watch(voiceRepositoryProvider),
    // Los mismos STUN y TURN que la voz, leídos al abrir cada enlace.
    iceServers: () => peerConnection.iceServers,
  );
  ref.onDispose(repository.dispose);
  return repository;
}
