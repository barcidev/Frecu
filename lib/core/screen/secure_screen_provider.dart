import 'package:frecu/core/screen/secure_screen.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'secure_screen_provider.g.dart';

/// Protección de la pantalla mientras se muestra la invitación.
@Riverpod(keepAlive: true)
SecureScreen secureScreen(Ref ref) => SecureScreen();
