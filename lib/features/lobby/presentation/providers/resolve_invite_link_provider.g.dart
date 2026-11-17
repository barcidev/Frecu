// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'resolve_invite_link_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Quien resuelve el alias de un enlace corto en el punto de encuentro.

@ProviderFor(inviteAliasLookup)
final inviteAliasLookupProvider = InviteAliasLookupProvider._();

/// Quien resuelve el alias de un enlace corto en el punto de encuentro.

final class InviteAliasLookupProvider
    extends
        $FunctionalProvider<
          InviteAliasLookup,
          InviteAliasLookup,
          InviteAliasLookup
        >
    with $Provider<InviteAliasLookup> {
  /// Quien resuelve el alias de un enlace corto en el punto de encuentro.
  InviteAliasLookupProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'inviteAliasLookupProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$inviteAliasLookupHash();

  @$internal
  @override
  $ProviderElement<InviteAliasLookup> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  InviteAliasLookup create(Ref ref) {
    return inviteAliasLookup(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(InviteAliasLookup value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<InviteAliasLookup>(value),
    );
  }
}

String _$inviteAliasLookupHash() => r'c856ca9bfe969b54b170a25fe7a111c7ff7a2a05';

/// Caso de uso que convierte el enlace que abrió la app en la invitación
/// `frecu://join?…` de la tarjeta «Frecu encontrada».

@ProviderFor(resolveInviteLink)
final resolveInviteLinkProvider = ResolveInviteLinkProvider._();

/// Caso de uso que convierte el enlace que abrió la app en la invitación
/// `frecu://join?…` de la tarjeta «Frecu encontrada».

final class ResolveInviteLinkProvider
    extends
        $FunctionalProvider<
          ResolveInviteLink,
          ResolveInviteLink,
          ResolveInviteLink
        >
    with $Provider<ResolveInviteLink> {
  /// Caso de uso que convierte el enlace que abrió la app en la invitación
  /// `frecu://join?…` de la tarjeta «Frecu encontrada».
  ResolveInviteLinkProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'resolveInviteLinkProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$resolveInviteLinkHash();

  @$internal
  @override
  $ProviderElement<ResolveInviteLink> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ResolveInviteLink create(Ref ref) {
    return resolveInviteLink(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ResolveInviteLink value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ResolveInviteLink>(value),
    );
  }
}

String _$resolveInviteLinkHash() => r'85dd77517e0ba12bbe5fdbaa7f42c1751d2f8b9a';
