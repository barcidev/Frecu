import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:share_plus/share_plus.dart';

part 'share_provider.g.dart';

/// Abre la hoja de compartir del sistema con un enlace.
typedef ShareLink = Future<void> Function(Uri link);

/// Compartir del sistema (WhatsApp, mensajes…) solo con el enlace, para que
/// los chats armen su vista previa; en pruebas se reemplaza.
@Riverpod(keepAlive: true)
ShareLink shareLink(Ref ref) =>
    (link) => SharePlus.instance.share(ShareParams(uri: link));
