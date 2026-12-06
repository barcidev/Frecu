// CUANDO la ley exige ofrecer cambiar el consentimiento de anuncios ENTONCES
// Ajustes lo ofrece; con Pro (sin anuncios) no.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/features/ads/domain/repositories/ads_repository.dart';
import 'package:frecu/features/ads/presentation/providers/ads_provider.dart';
import 'package:frecu/features/pro/presentation/providers/pro_provider.dart';

class _Ads implements AdsRepository {
  _Ads({required this.required});

  final bool required;
  int shown = 0;

  @override
  Future<bool> privacyOptionsRequired() async => required;

  @override
  Future<void> showPrivacyOptions() async => shown++;

  @override
  Future<bool> prepare() async => true;

  @override
  String? get bannerUnitId => null;

  @override
  bool get hasInterstitial => false;

  @override
  Future<void> preloadInterstitial() async {}

  @override
  Future<bool> showInterstitial({required Duration timeout}) async => false;

  @override
  Future<DateTime?> lastInterstitialAt() async => null;
}

ProviderContainer _container({required bool required, required bool pro}) {
  final container = ProviderContainer(
    overrides: [
      adsRepositoryProvider.overrideWithValue(_Ads(required: required)),
      isProProvider.overrideWithValue(pro),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('se ofrece donde la ley lo exige y hay anuncios', () async {
    final container = _container(required: true, pro: false);
    expect(
      await container.read(adsPrivacyOptionsRequiredProvider.future),
      isTrue,
    );
  });

  test('con Pro no hay anuncios ni consentimiento que cambiar', () async {
    final container = _container(required: true, pro: true);
    expect(
      await container.read(adsPrivacyOptionsRequiredProvider.future),
      isFalse,
    );
  });

  test('fuera de Europa y Reino Unido no se ofrece', () async {
    final container = _container(required: false, pro: false);
    expect(
      await container.read(adsPrivacyOptionsRequiredProvider.future),
      isFalse,
    );
  });
}
