import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:frecu/core/design/motion/fr_back_swipe.dart';
import 'package:frecu/core/design/motion/fr_transition_view.dart';
import 'package:frecu/core/design/motion/reduced_motion.dart';

/// Transiciones de pantalla de Portadora.
enum FrTransition {
  /// Entrar a un modo (crear, escanear, unirse): la pantalla nueva se revela
  /// en un círculo desde el dedo con un frente de onda luminoso, bajando de
  /// un brillo de 1,5 a 1.
  wave,

  /// Jerarquía (ajustes, guía): entra de lado con paralaje y la anterior se
  /// oscurece.
  slide,

  /// Código correcto: la superficie de la hoja crece hasta ocupar la pantalla
  /// y se convierte en la pantalla nueva.
  expand,

  /// Cambio sin dirección: la pantalla nueva se funde sobre la anterior,
  /// desde un desenfoque de 6 px y una escala de 1,03.
  fade,
}

/// Último toque en la pantalla, en coordenadas globales: es el origen de la
/// onda. Lo registra `FrScaffold`.
abstract final class FrTouchOrigin {
  static Offset? _last;

  /// Posición del último toque; nula si todavía no hubo ninguno.
  static Offset? get last => _last;

  /// Registra un toque en [position]; ignora posiciones no finitas.
  static void record(Offset position) {
    if (!position.isFinite) return;
    _last = position;
  }

  /// Olvida el último toque.
  static void clear() => _last = null;
}

/// Hoja desde la que crece la próxima pantalla (`FrTransition.expand`).
///
/// Con el código correcto la hoja de unión se convierte en la frecu: antes de
/// cerrarse anota su rectángulo y la ruta que entra a continuación con la
/// onda crece desde ahí. Caduca en [ttl] para no colarse en otra entrada.
abstract final class FrExpandOrigin {
  static Rect? _rect;
  static DateTime? _at;

  /// Cuánto vale un rectángulo anotado.
  static const Duration ttl = Duration(seconds: 2);

  /// Anota [rect] (global) como origen de la próxima expansión.
  static void record(Rect rect) {
    if (!rect.isFinite || rect.isEmpty) return;
    _rect = rect;
    _at = DateTime.now();
  }

  /// Devuelve el origen anotado si sigue vigente y lo olvida.
  static Rect? take() {
    final rect = _rect;
    final at = _at;
    _rect = null;
    _at = null;
    if (rect == null || at == null) return null;
    return DateTime.now().difference(at) <= ttl ? rect : null;
  }

  /// Anota el rectángulo global de la caja de [context], si ya tiene tamaño.
  static void recordFrom(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    record(box.localToGlobal(Offset.zero) & box.size);
  }
}

/// Constructores de las transiciones de Portadora.
///
/// Cada uno es un `RouteTransitionsBuilder`: sirve en `PageRouteBuilder` o en
/// `CustomRoute(transitionsBuilder: …)` de auto_route, con la duración de
/// [durationOf] y [backDuration] al volver. También aplica su efecto de salida
/// a la pantalla que queda abajo; al volver, esa pantalla regresa siempre
/// desde el −28 % con el brillo al 0,45 (`back` del prototipo). Con
/// movimiento reducido todas son un fundido sin desplazamiento.
abstract final class FrTransitions {
  /// Onda: 760 ms.
  static const Duration waveDuration = Duration(milliseconds: 760);

  /// Deslizamiento: 560 ms.
  static const Duration slideDuration = Duration(milliseconds: 560);

  /// Expansión: la superficie crece en 620 ms y la pantalla entra en 520 ms.
  static const Duration expandDuration = Duration(milliseconds: 1100);

  /// Fundido: 620 ms.
  static const Duration fadeDuration = Duration(milliseconds: 620);

  /// Volver: la pantalla sale hacia la derecha en 520 ms.
  static const Duration backDuration = Duration(milliseconds: 520);

  /// Cualquier transición con movimiento reducido: 280 ms de fundido.
  static const Duration reducedDuration = Duration(milliseconds: 280);

  /// Clave de la superficie que crece en la expansión.
  static const Key expandSurfaceKey = ValueKey<String>('frExpandSurface');

  /// Desenfoque inicial del fundido, en px (desviación típica, como
  /// `blur()` de CSS).
  static const double fadeBlur = 6;

  /// Brillo inicial de la pantalla que entra con la onda.
  static const double waveBrightness = 1.5;

  /// Duración de [transition] al entrar.
  static Duration durationOf(FrTransition transition) => switch (transition) {
    FrTransition.wave => waveDuration,
    FrTransition.slide => slideDuration,
    FrTransition.expand => expandDuration,
    FrTransition.fade => fadeDuration,
  };

  /// Onda desde el último toque ([FrTouchOrigin]).
  static Widget wave(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _view(FrTransition.wave, animation, secondaryAnimation, child);

  /// Deslizamiento desde la derecha.
  static Widget slide(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _view(FrTransition.slide, animation, secondaryAnimation, child);

  /// Expansión desde la parte baja de la pantalla, donde suelen estar las
  /// hojas; `FrPageRoute` acepta el rectángulo exacto.
  static Widget expand(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _view(FrTransition.expand, animation, secondaryAnimation, child);

  /// Fundido con una leve escala.
  static Widget fade(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _view(FrTransition.fade, animation, secondaryAnimation, child);

  static Widget _view(
    FrTransition transition,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FrTransitionView(
    transition: transition,
    animation: animation,
    secondaryAnimation: secondaryAnimation,
    child: child,
  );

  /// Efecto de la pantalla que queda bajo una hoja: se aleja (escala 0,93 y
  /// 10 px abajo), baja su brillo a 0,55 y redondea sus esquinas a 46 px. Es
  /// un `DelegatedTransitionBuilder` para `ModalRoute.delegatedTransition`.
  static final DelegatedTransitionBuilder recede = _delegate(FrUnder.recede);

  // Cada efecto es un único objeto: dos rutas del mismo tipo se reconocen.
  static final DelegatedTransitionBuilder _underWave = _delegate(FrUnder.wave);
  static final DelegatedTransitionBuilder _underSlide = _delegate(
    FrUnder.slide,
  );
  static final DelegatedTransitionBuilder _underFade = _delegate(FrUnder.fade);
  static final DelegatedTransitionBuilder _underNone = _delegate(null);

  static DelegatedTransitionBuilder _delegate(FrUnder? kind) =>
      (context, animation, secondaryAnimation, allowSnapshotting, child) {
        if (kind == null || child == null || context.reduceMotion) {
          return child;
        }
        return FrUnderView(
          kind: kind,
          animation: secondaryAnimation,
          child: child,
        );
      };

  static DelegatedTransitionBuilder _delegateOf(FrTransition transition) =>
      switch (transition) {
        FrTransition.wave => _underWave,
        FrTransition.slide => _underSlide,
        FrTransition.expand => _underNone,
        FrTransition.fade => _underFade,
      };
}

/// Ruta de página con una transición de Portadora.
///
/// Además de animar su entrada, le dice a la pantalla de abajo cómo apartarse
/// (`delegatedTransition`), aunque sea una página de otro tipo. Con
/// movimiento reducido dura [FrTransitions.reducedDuration] y es un fundido.
/// Con auto_route se usa desde `CustomRoute(customRouteBuilder: …)` pasando
/// la página como [settings].
class FrPageRoute<T> extends PageRoute<T> {
  /// Crea una ruta que construye su pantalla con [builder].
  FrPageRoute({
    required this.builder,
    required this.transition,
    this.origin,
    this.from,
    this.maintainState = true,
    super.settings,
    super.fullscreenDialog,
    super.allowSnapshotting,
  });

  /// Construye la pantalla.
  final WidgetBuilder builder;

  /// Transición de entrada.
  final FrTransition transition;

  /// Origen global de la onda; por defecto, el último toque.
  final Offset? origin;

  /// Rectángulo global desde el que crece la expansión (la hoja).
  final Rect? from;

  @override
  final bool maintainState;

  bool _reduce = false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => _reduce
      ? FrTransitions.reducedDuration
      : FrTransitions.durationOf(transition);

  @override
  Duration get reverseTransitionDuration =>
      _reduce ? FrTransitions.reducedDuration : FrTransitions.backDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      FrTransitions._delegateOf(transition);

  /// También se aparta bajo las hojas, que no son páginas pero le dicen cómo.
  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      super.canTransitionTo(nextRoute) ||
      (nextRoute is ModalRoute && nextRoute.delegatedTransition != null);

  /// Con movimiento reducido el sistema acorta las animaciones normales; el
  /// fundido conserva sus 280 ms.
  @override
  AnimationController createAnimationController() => AnimationController(
    duration: transitionDuration,
    reverseDuration: reverseTransitionDuration,
    debugLabel: debugLabel,
    vsync: navigator!,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void install() {
    final media = navigator?.context
        .getInheritedWidgetOfExactType<MediaQuery>();
    _reduce = media?.data.disableAnimations ?? false;
    super.install();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Semantics(
    scopesRoute: true,
    explicitChildNodes: true,
    child: builder(context),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final view = FrTransitionView(
      transition: transition,
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      origin: origin,
      from: from,
      child: child,
    );
    // En iOS se vuelve deslizando desde el borde, como en las páginas de
    // Cupertino; donde no se puede salir (PopScope) el gesto no empieza.
    final platform = defaultTargetPlatform;
    if (platform != TargetPlatform.iOS && platform != TargetPlatform.macOS) {
      return view;
    }
    return FrBackSwipe(
      route: this,
      onSwipeBy: _swipeBy,
      onSwipeEnd: _swipeEnd,
      child: view,
    );
  }

  /// El dedo lleva la ruta hacia atrás una [fraction] del ancho.
  void _swipeBy(double fraction) {
    final c = controller;
    if (c == null) return;
    c.value -= fraction;
  }

  /// Suelta el gesto con [velocity] (anchos de pantalla por segundo): vuelve
  /// si se lanzó hacia atrás o pasó la mitad; si no, la pantalla se queda.
  void _swipeEnd(double velocity) {
    final c = controller;
    final nav = navigator;
    if (c == null || nav == null) return;
    const curve = Curves.fastEaseInToSlowEaseOut;
    final bool stay;
    if (!isCurrent) {
      stay = isActive;
    } else if (velocity.abs() >= _kBackSwipeFling) {
      stay = velocity <= 0;
    } else {
      stay = c.value > 0.5;
    }
    if (stay) {
      unawaited(c.animateTo(1, duration: _kBackSwipeSettle, curve: curve));
    } else {
      if (isCurrent) nav.pop();
      if (c.isAnimating) {
        unawaited(c.animateBack(0, duration: _kBackSwipeSettle, curve: curve));
      }
    }
    if (c.isAnimating) {
      late AnimationStatusListener done;
      done = (_) {
        nav.didStopUserGesture();
        c.removeStatusListener(done);
      };
      c.addStatusListener(done);
    } else {
      nav.didStopUserGesture();
    }
  }
}

/// Velocidad (anchos de pantalla por segundo) que cuenta como lanzamiento.
const double _kBackSwipeFling = 1;

/// Lo que tarda la pantalla en asentarse al soltar el gesto.
const Duration _kBackSwipeSettle = Duration(milliseconds: 350);

/// Transición de Portadora para las rutas de página que no son
/// [FrPageRoute] (`PageTransitionsTheme` del tema): por defecto, el
/// deslizamiento de la jerarquía, con su efecto sobre la pantalla de abajo.
/// Así ninguna ruta de Material o Cupertino entra con una transición
/// genérica.
class FrPageTransitionsBuilder extends PageTransitionsBuilder {
  /// Crea el constructor de [transition].
  const FrPageTransitionsBuilder([this.transition = FrTransition.slide]);

  /// Transición de entrada.
  final FrTransition transition;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      FrTransitions._delegateOf(transition);

  @override
  Duration get transitionDuration => FrTransitions.durationOf(transition);

  @override
  Duration get reverseTransitionDuration => FrTransitions.backDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FrTransitionView(
    transition: transition,
    animation: animation,
    secondaryAnimation: secondaryAnimation,
    child: child,
  );
}
