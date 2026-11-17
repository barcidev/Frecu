// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'invite_links_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Enlaces de invitación que abren la app: `frecu://join` y los https del
/// punto de encuentro.

@ProviderFor(inviteLinks)
final inviteLinksProvider = InviteLinksProvider._();

/// Enlaces de invitación que abren la app: `frecu://join` y los https del
/// punto de encuentro.

final class InviteLinksProvider
    extends
        $FunctionalProvider<
          InviteLinksDataSource,
          InviteLinksDataSource,
          InviteLinksDataSource
        >
    with $Provider<InviteLinksDataSource> {
  /// Enlaces de invitación que abren la app: `frecu://join` y los https del
  /// punto de encuentro.
  InviteLinksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'inviteLinksProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$inviteLinksHash();

  @$internal
  @override
  $ProviderElement<InviteLinksDataSource> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  InviteLinksDataSource create(Ref ref) {
    return inviteLinks(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(InviteLinksDataSource value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<InviteLinksDataSource>(value),
    );
  }
}

String _$inviteLinksHash() => r'b75e72b596e977c9fa42832600ff23ef945033d4';
