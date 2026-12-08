import 'dart:math' as math;

import 'package:flutter/gestures.dart' show HorizontalDragGestureRecognizer;
import 'package:flutter/widgets.dart';
import 'package:frecu/core/design/motion/fr_transitions.dart';

/// Ancho del borde desde el que empieza el gesto de volver.
const double _kBackSwipeEdge = 20;

/// Gesto de volver desde el borde izquierdo para [FrPageRoute] en iOS.
class FrBackSwipe extends StatefulWidget {
  /// Crea el gesto de volver de [route]: [onSwipeBy] lleva la ruta hacia
  /// atrás una fracción del ancho y [onSwipeEnd] suelta el gesto con su
  /// velocidad (anchos de pantalla por segundo).
  const FrBackSwipe({
    required this.route,
    required this.onSwipeBy,
    required this.onSwipeEnd,
    required this.child,
    super.key,
  });

  /// Ruta que vuelve con el gesto.
  final FrPageRoute<dynamic> route;

  /// El dedo lleva la ruta hacia atrás una fracción del ancho.
  final void Function(double fraction) onSwipeBy;

  /// Suelta el gesto con su velocidad.
  final void Function(double velocity) onSwipeEnd;

  /// Pantalla de la ruta.
  final Widget child;

  @override
  State<FrBackSwipe> createState() => _FrBackSwipeState();
}

class _FrBackSwipeState extends State<FrBackSwipe> {
  late final HorizontalDragGestureRecognizer _drag =
      HorizontalDragGestureRecognizer(debugOwner: this)
        ..onStart = _start
        ..onUpdate = _update
        ..onEnd = _end
        ..onCancel = _cancel;

  bool _dragging = false;

  double get _width => context.size?.width ?? 1;

  double get _direction =>
      Directionality.of(context) == TextDirection.rtl ? -1 : 1;

  @override
  void dispose() {
    _drag.dispose();
    if (_dragging) {
      // La pantalla se fue a mitad del gesto: el navegador deja de esperarlo.
      _dragging = false;
      widget.route.navigator?.didStopUserGesture();
    }
    super.dispose();
  }

  void _pointerDown(PointerDownEvent event) {
    if (widget.route.popGestureEnabled) _drag.addPointer(event);
  }

  void _start(DragStartDetails details) {
    _dragging = true;
    widget.route.navigator?.didStartUserGesture();
  }

  void _update(DragUpdateDetails details) {
    if (!_dragging) return;
    widget.onSwipeBy(_direction * details.primaryDelta! / _width);
  }

  void _end(DragEndDetails details) {
    if (!_dragging) return;
    _dragging = false;
    widget.onSwipeEnd(
      _direction * details.velocity.pixelsPerSecond.dx / _width,
    );
  }

  void _cancel() {
    if (!_dragging) return;
    _dragging = false;
    widget.onSwipeEnd(0);
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final edge = math.max(rtl ? padding.right : padding.left, _kBackSwipeEdge);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: edge,
          child: Listener(
            onPointerDown: _pointerDown,
            behavior: HitTestBehavior.translucent,
          ),
        ),
      ],
    );
  }
}
