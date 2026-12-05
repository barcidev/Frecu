import 'package:flutter/material.dart';
import 'package:frecu/core/design/icons/svg_path_parser.dart';
import 'package:frecu/core/design/widgets/fr_pressable.dart';
import 'package:frecu/core/design/widgets/wave_loader.dart';
import 'package:frecu/features/account/domain/entities/auth_provider.dart';
import 'package:frecu/i18n/strings.g.dart';

/// Los botones «Continuar con Google» y «Continuar con Apple», uno bajo el
/// otro y del mismo tamaño, en el orden de [providers] (Apple primero en
/// iOS, como pide Apple).
class SsoButtons extends StatelessWidget {
  /// Crea los botones.
  const SsoButtons({
    required this.providers,
    required this.onSignIn,
    this.signingIn,
    super.key,
  });

  /// Proveedores en el orden en que se muestran.
  final List<AuthProvider> providers;

  /// Entra con el proveedor tocado.
  final ValueChanged<AuthProvider> onSignIn;

  /// El proveedor con el que se está entrando: su botón muestra la onda y
  /// los demás no responden.
  final AuthProvider? signingIn;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, provider) in providers.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          SsoButton(
            key: Key('sso_${provider.name}'),
            provider: provider,
            loading: signingIn == provider,
            onPressed: signingIn == null ? () => onSignIn(provider) : null,
          ),
        ],
      ],
    );
  }
}

/// Botón de marca de Google o Apple, según sus guías: Apple en blanco sobre
/// oscuro (negro en el tema claro); Google con su «G» de colores y borde.
class SsoButton extends StatelessWidget {
  /// Crea el botón de [provider].
  const SsoButton({
    required this.provider,
    required this.onPressed,
    this.loading = false,
    super.key,
  });

  /// Proveedor.
  final AuthProvider provider;

  /// Acción al tocar; nula si no responde.
  final VoidCallback? onPressed;

  /// Muestra la onda de carga en lugar del texto.
  final bool loading;

  static const double _height = 54;
  static const double _radius = 16;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final look = _SsoLook.of(provider, dark: dark);
    final label = switch (provider) {
      AuthProvider.google => t.account.continueWithGoogle,
      AuthProvider.apple => t.account.continueWithApple,
    };
    return Opacity(
      opacity: onPressed == null && !loading ? 0.38 : 1,
      child: FrPressable(
        onPressed: loading ? null : onPressed,
        semanticLabel: label,
        builder: (context, pressed, _) => Container(
          height: _height,
          decoration: BoxDecoration(
            color: look.background,
            borderRadius: BorderRadius.circular(_radius),
            border: look.border == null
                ? null
                : Border.all(color: look.border!),
          ),
          alignment: Alignment.center,
          child: loading
              ? WaveLoader(width: 48, height: 18, color: look.text)
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      BrandLogo(provider: provider, color: look.text),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: look.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            height: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _SsoLook {
  const _SsoLook(this.background, this.text, [this.border]);

  factory _SsoLook.of(AuthProvider provider, {required bool dark}) =>
      switch ((provider, dark)) {
        (AuthProvider.apple, true) => const _SsoLook(
          Color(0xFFFFFFFF),
          Color(0xFF000000),
        ),
        (AuthProvider.apple, false) => const _SsoLook(
          Color(0xFF000000),
          Color(0xFFFFFFFF),
        ),
        (AuthProvider.google, true) => const _SsoLook(
          Color(0xFF131314),
          Color(0xFFE3E3E3),
          Color(0xFF8E918F),
        ),
        (AuthProvider.google, false) => const _SsoLook(
          Color(0xFFFFFFFF),
          Color(0xFF1F1F1F),
          Color(0xFF747775),
        ),
      };

  final Color background;
  final Color text;
  final Color? border;
}

/// Logo de Google (en sus cuatro colores) o de Apple (en [color]), de 20 px.
class BrandLogo extends StatelessWidget {
  /// Crea el logo de [provider].
  const BrandLogo({
    required this.provider,
    required this.color,
    this.size = 20,
    super.key,
  });

  /// Proveedor.
  final AuthProvider provider;

  /// Color del logo de Apple.
  final Color color;

  /// Lado en px.
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _LogoPainter(provider, color)),
  );
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.provider, this.color);

  final AuthProvider provider;
  final Color color;

  static const String _apple =
      'M16.4 12.6c0-2.4 2-3.6 2.1-3.6-1.1-1.7-2.9-1.9-3.5-1.9-1.5-.2-2.9.9-3.7.9-.8 0-1.9-.9-3.2-.8-1.6 0-3.2 1-4 2.4-1.7 3-.4 7.4 1.2 9.8.8 1.2 1.8 2.5 3 2.4 1.2 0 1.7-.8 3.1-.8 1.5 0 1.9.8 3.2.8 1.3 0 2.2-1.2 3-2.4.9-1.4 1.3-2.7 1.3-2.8-.1 0-2.5-1-2.5-4zM14 5.6c.7-.8 1.1-1.9 1-3-1 0-2.1.7-2.8 1.5-.6.7-1.2 1.8-1 2.9 1.1.1 2.1-.6 2.8-1.4z';

  static const List<(String, Color)> _google = [
    (
      'M22.5 12.2c0-.8-.1-1.5-.2-2.2H12v4.2h5.9a5 5 0 0 1-2.2 3.3v2.7h3.5c2.1-1.9 3.3-4.7 3.3-8z',
      Color(0xFF4285F4),
    ),
    (
      'M12 23c3 0 5.4-1 7.2-2.7l-3.5-2.7c-1 .7-2.2 1-3.7 1-2.9 0-5.3-1.9-6.2-4.5H2.2v2.8A11 11 0 0 0 12 23z',
      Color(0xFF34A853),
    ),
    (
      'M5.8 14.1a6.6 6.6 0 0 1 0-4.2V7.1H2.2a11 11 0 0 0 0 9.8z',
      Color(0xFFFBBC05),
    ),
    (
      'M12 5.4c1.6 0 3.1.6 4.2 1.7l3.1-3.1A11 11 0 0 0 2.2 7.1l3.6 2.8C6.7 7.3 9.1 5.4 12 5.4z',
      Color(0xFFEA4335),
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final parts = switch (provider) {
      AuthProvider.apple => [(_apple, color)],
      AuthProvider.google => _google,
    };
    for (final (d, fill) in parts) {
      canvas.drawPath(buildSvgPath(parseSvgPathData(d)), Paint()..color = fill);
    }
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) =>
      oldDelegate.provider != provider || oldDelegate.color != color;
}
