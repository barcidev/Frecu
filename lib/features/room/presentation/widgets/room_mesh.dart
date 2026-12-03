import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:frecu/core/design/fr_theme.dart';
import 'package:frecu/core/design/icons/fr_icons.dart';
import 'package:frecu/core/design/motion/reduced_motion.dart';
import 'package:frecu/core/design/tokens/fr_colors.dart';
import 'package:frecu/core/design/widgets/signal_signature.dart';
import 'package:frecu/features/room/domain/entities/participant.dart';
import 'package:frecu/features/room/domain/entities/room_status.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_labels.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_painter.dart';
import 'package:frecu/features/room/presentation/widgets/room_mesh_scene.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Lado de la firma de cada nodo.
const double _signatureSize = 40;

/// Caja de cada nodo: la firma y la marca de anfitrión.
const double _nodeBox = 60;

/// Malla hexagonal de la frecu activa (`drawMesh` y `meshLabels` del
/// prototipo): la firma de cada persona en su lugar, quién habla, las aristas
/// con paquetes de voz y los lugares libres, que invitan.
class RoomMesh extends StatefulWidget {
  /// Crea la malla de [participants].
  const RoomMesh({
    required this.participants,
    this.localParticipantId,
    this.speakingPeers = const {},
    this.localTalking = false,
    this._levels = const {},
    this.liveLevels,
    this.status,
    this.onInvite,
    this.distances = const {},
    this.behind = const {},
    this.cutRemotes = false,
    this.sharingPeerId,
    super.key,
  });

  /// Participantes de la frecu.
  final List<Participant> participants;

  /// Id de la persona de este teléfono, o `null` si aún no se sabe.
  final String? localParticipantId;

  /// Ids de quienes hablan.
  final Set<String> speakingPeers;

  /// La persona propia habla: en PTT, transmite; en micrófono abierto, se
  /// oye su voz.
  final bool localTalking;

  /// Nivel real de la voz de cada persona por id, la propia incluida, de 0
  /// a 1: el de [liveLevels] si lo hay.
  Map<String, double> get levels => liveLevels?.value ?? _levels;

  final Map<String, double> _levels;

  /// Niveles que cambian sin reconstruir la malla: con animación, el bucle
  /// los pinta en su siguiente cuadro.
  final ValueListenable<Map<String, double>>? liveLevels;

  /// Estado de la frecu.
  final RoomStatus? status;

  /// Al tocar un lugar libre.
  final VoidCallback? onInvite;

  /// Distancia y rumbo hasta cada persona por id («120 m NE»).
  final Map<String, String> distances;

  /// Quiénes se quedaron atrás.
  final Set<String> behind;

  /// Este teléfono está en una red sin internet: quienes entraron por
  /// internet y no conectan quedan «Sin audio».
  final bool cutRemotes;

  /// Quién comparte audio: su leyenda tranquila pasa a «Comparte audio»
  /// («Tú · compartes audio» si es la persona propia).
  final String? sharingPeerId;

  @override
  State<RoomMesh> createState() => _RoomMeshState();
}

class _RoomMeshState extends State<RoomMesh> {
  static const ValueListenable<double> _still = AlwaysStoppedAnimation<double>(
    0,
  );

  Map<String, int> _slots = const {};
  List<MeshNode?> _nodes = List<MeshNode?>.filled(meshSlotCount, null);
  final Map<String, double> _bornAt = {};
  MeshMotion _motion = MeshMotion();

  /// El bucle pinta la malla (hay nodos y no hay movimiento reducido).
  bool _looping = false;

  @override
  void initState() {
    super.initState();
    widget.liveLevels?.addListener(_onLevels);
    _update();
  }

  @override
  void didUpdateWidget(RoomMesh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.liveLevels != widget.liveLevels) {
      oldWidget.liveLevels?.removeListener(_onLevels);
      widget.liveLevels?.addListener(_onLevels);
    }
    _update();
  }

  @override
  void dispose() {
    widget.liveLevels?.removeListener(_onLevels);
    super.dispose();
  }

  /// Llegan niveles nuevos: con el bucle en marcha, cambia el nivel de los
  /// nodos sin reconstruir (el pintor y las firmas lo leen en el siguiente
  /// cuadro); sin bucle, se reconstruye para mostrarlos a saltos.
  void _onLevels() {
    if (!_looping) {
      setState(_update);
      return;
    }
    _nodes.setAll(0, _buildNodes());
  }

  void _update() {
    _slots = assignMeshSlots(
      previous: _slots,
      participants: widget.participants,
      localId: widget.localParticipantId,
    );
    _nodes = _buildNodes();
    _bornAt.removeWhere((id, _) => !_slots.containsKey(id));
    // Sin nodos, el bucle se desmonta y su tiempo vuelve a empezar.
    if (_slots.isEmpty) _motion = MeshMotion();
  }

  List<MeshNode?> _buildNodes() => buildMeshNodes(
    participants: widget.participants,
    slots: _slots,
    localId: widget.localParticipantId,
    speakingPeers: widget.speakingPeers,
    localTalking: widget.localTalking,
    levels: widget.levels,
    status: widget.status,
    distances: widget.distances,
    behind: widget.behind,
    cutRemotes: widget.cutRemotes,
  );

  @override
  Widget build(BuildContext context) {
    final reduced = context.reduceMotion;
    _looping = _slots.isNotEmpty && !reduced;
    final scene = _slots.isEmpty
        ? _scene(context, _still, reduced: reduced)
        : FrLoop(
            builder: (context, seconds) =>
                _scene(context, seconds, reduced: reduced),
          );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox.fromSize(size: meshCanvas, child: scene),
    );
  }

  Widget _scene(
    BuildContext context,
    ValueListenable<double> seconds, {
    required bool reduced,
  }) {
    for (final node in _nodes.nonNulls) {
      _bornAt.putIfAbsent(node.id, () => seconds.value);
    }
    final colors = context.fr.colors;
    final slots = meshSlots(meshCanvas);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: RoomMeshPainter(
                nodes: _nodes,
                motion: _motion,
                seconds: seconds,
                bornAt: _bornAt,
                colors: colors,
                reduced: reduced,
              ),
            ),
          ),
        ),
        for (final node in _nodes.nonNulls)
          _nodeView(node, slots[node.slot], seconds, colors, reduced: reduced),
        for (var slot = 0; slot < meshSlotCount; slot++)
          ..._slotLabel(slot, slots[slot], colors),
      ],
    );
  }

  Widget _nodeView(
    MeshNode node,
    Offset center,
    ValueListenable<double> seconds,
    FrColors colors, {
    required bool reduced,
  }) {
    final color = meshNodeColor(colors, node);
    final body = Stack(
      children: [
        Center(
          child: SignalSignature(
            name: node.name,
            size: _signatureSize,
            radius: 17 / _signatureSize,
            color: node.link == MeshLink.rec
                ? color.withValues(alpha: 0.6)
                : color,
            mode: _signatureMode(node),
            levelOf: (_) => _motion.levelOf(node.slot),
          ),
        ),
        if (node.isHost)
          const Positioned(
            left: _nodeBox / 2 + 27 * 0.72 - 9,
            top: _nodeBox / 2 - 27 * 0.72 - 9,
            child: MeshHostMark(),
          ),
      ],
    );
    return Positioned(
      key: ValueKey('mesh_node_${node.id}'),
      left: center.dx - _nodeBox / 2,
      top: center.dy - _nodeBox / 2,
      width: _nodeBox,
      height: _nodeBox,
      child: reduced
          ? body
          : ValueListenableBuilder<double>(
              valueListenable: seconds,
              child: body,
              builder: (context, t, child) => Transform.scale(
                scale: meshAppearScale(t - (_bornAt[node.id] ?? t)),
                child: child,
              ),
            ),
    );
  }

  SignatureMode _signatureMode(MeshNode node) => switch (node.link) {
    MeshLink.link || MeshLink.rec => SignatureMode.link,
    MeshLink.off => SignatureMode.off,
    MeshLink.ok => node.muted ? SignatureMode.muted : SignatureMode.idle,
  };

  List<Widget> _slotLabel(int slot, Offset center, FrColors colors) {
    final node = _nodes[slot];
    if (node == null) return _freeSlot(slot, center, colors);
    final caption = meshCaption(node);
    final onAir =
        caption == MeshCaption.speaking || caption == MeshCaption.onAir;
    final color = meshNodeColor(colors, node);
    final shared = _shareLabel(node, caption, center, colors);
    if (shared != null) return [shared];
    return [
      _positionedLabel(
        key: onAir
            ? Key('speaking_indicator_${node.id}')
            : ValueKey('mesh_label_${node.id}'),
        center: center,
        top: 33,
        child: MeshLabel(
          name: node.name,
          nameColor: onAir ? color : colors.tx1,
          nameWeight: FontWeight.w600,
          caption: _captionText(caption, node).toUpperCase(),
          captionIcon: caption == MeshCaption.browser ? FrIcons.globe : null,
          captionColor:
              caption == MeshCaption.reconnecting ||
                  caption == MeshCaption.weak ||
                  caption == MeshCaption.behind
              ? colors.warn
              : onAir
              ? color
              : colors.tx3,
        ),
      ),
    ];
  }

  /// Etiqueta de quien comparte audio: «Comparte audio» (o «Tú · compartes
  /// audio») con la nota, en la señal; nula si no comparte o si su
  /// [caption] manda.
  Widget? _shareLabel(
    MeshNode node,
    MeshCaption caption,
    Offset center,
    FrColors colors,
  ) => node.id != widget.sharingPeerId || !_quiet(caption)
      ? null
      : _positionedLabel(
          key: ValueKey('mesh_label_${node.id}'),
          center: center,
          top: 33,
          child: MeshLabel(
            name: node.name,
            nameColor: colors.tx1,
            nameWeight: FontWeight.w600,
            caption:
                (node.isMe ? t.shareAudio.mesh.mine : t.shareAudio.mesh.theirs)
                    .toUpperCase(),
            captionColor: colors.signalFg,
            captionIcon: FrIcons.music,
          ),
        );

  /// Leyendas que dan paso a la de compartir audio: hablar, silenciado y
  /// los problemas de enlace siguen mandando.
  static bool _quiet(MeshCaption caption) => switch (caption) {
    MeshCaption.none ||
    MeshCaption.you ||
    MeshCaption.youHost ||
    MeshCaption.host ||
    MeshCaption.distance ||
    MeshCaption.hostDistance ||
    MeshCaption.internet => true,
    _ => false,
  };

  List<Widget> _freeSlot(int slot, Offset center, FrColors colors) => [
    _positionedLabel(
      key: ValueKey('mesh_free_label_$slot'),
      center: center,
      top: 30,
      // «LIBRE» en mayúsculas y espaciado de etiqueta (`.nl.free b`).
      child: MeshLabel(
        name: t.room.mesh.free.toUpperCase(),
        nameColor: colors.tx4,
        nameWeight: FontWeight.w500,
        nameSpacing: 1.25,
      ),
    ),
    Positioned(
      key: Key('mesh_free_slot_$slot'),
      left: center.dx - 32,
      top: center.dy - 32,
      width: 64,
      height: 64,
      child: Semantics(
        button: true,
        label: t.room.mesh.invite,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onInvite,
        ),
      ),
    ),
  ];

  Widget _positionedLabel({
    required Key key,
    required Offset center,
    required double top,
    required Widget child,
  }) => Positioned(
    key: key,
    left: center.dx - 56,
    top: center.dy + top,
    width: 112,
    child: IgnorePointer(child: child),
  );

  String _captionText(MeshCaption caption, MeshNode node) => switch (caption) {
    MeshCaption.none => '',
    MeshCaption.you => t.room.mesh.you,
    MeshCaption.youHost => t.room.mesh.youHost,
    MeshCaption.host => t.room.host,
    MeshCaption.speaking => t.room.speaking,
    MeshCaption.onAir => t.room.mesh.onAir,
    MeshCaption.muted => t.room.muted,
    MeshCaption.connecting => t.room.mesh.connecting,
    MeshCaption.reconnecting => t.room.mesh.reconnecting,
    MeshCaption.weak => t.room.mesh.weak,
    MeshCaption.distance => node.distance ?? '',
    MeshCaption.hostDistance => '${t.room.host} · ${node.distance ?? ''}',
    MeshCaption.behind => t.location.behindCaption(
      distance: node.distance ?? '',
    ),
    MeshCaption.internet => t.room.mesh.internet,
    MeshCaption.noAudio => t.room.mesh.noAudio,
    MeshCaption.browser => t.room.mesh.browser,
  };
}
