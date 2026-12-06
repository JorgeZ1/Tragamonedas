import 'ad_placement.dart';

abstract interface class AdService {
  Future<void> initialize();
  Future<bool> showBanner(AdPlacement placement);
  Future<bool> showInterstitial(AdPlacement placement);
  Future<bool> showRewarded(AdPlacement placement);
  bool isReady(AdPlacement placement);
  Future<void> dispose();
}

/// Placeholder until an ad provider is selected and integrated.
class NoOpAdService implements AdService {
  @override
  Future<void> initialize() async {}

  @override
  bool isReady(AdPlacement placement) => false;

  @override
  Future<bool> showBanner(AdPlacement placement) async => false;

  @override
  Future<bool> showInterstitial(AdPlacement placement) async => false;

  @override
  Future<bool> showRewarded(AdPlacement placement) async => false;

  @override
  Future<void> dispose() async {}
}
