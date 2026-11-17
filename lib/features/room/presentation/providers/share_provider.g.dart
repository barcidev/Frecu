// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'share_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Compartir del sistema (WhatsApp, mensajes…) solo con el enlace, para que
/// los chats armen su vista previa; en pruebas se reemplaza.

@ProviderFor(shareLink)
final shareLinkProvider = ShareLinkProvider._();

/// Compartir del sistema (WhatsApp, mensajes…) solo con el enlace, para que
/// los chats armen su vista previa; en pruebas se reemplaza.

final class ShareLinkProvider
    extends $FunctionalProvider<ShareLink, ShareLink, ShareLink>
    with $Provider<ShareLink> {
  /// Compartir del sistema (WhatsApp, mensajes…) solo con el enlace, para que
  /// los chats armen su vista previa; en pruebas se reemplaza.
  ShareLinkProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'shareLinkProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$shareLinkHash();

  @$internal
  @override
  $ProviderElement<ShareLink> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ShareLink create(Ref ref) {
    return shareLink(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ShareLink value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ShareLink>(value),
    );
  }
}

String _$shareLinkHash() => r'f021a4d225b4fb2587224a726318249f4bd16c1d';
