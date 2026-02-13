import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/domain/entities/entitlement.dart';
import 'package:lens_vault/services/purchase_service.dart';

final purchaseServiceProvider = Provider<PurchaseService>((ref) {
  final service = PurchaseService();
  ref.onDispose(() => service.dispose());
  return service;
});

final purchaseInitProvider = FutureProvider<void>((ref) async {
  final service = ref.read(purchaseServiceProvider);
  await service.initialize();
});

final premiumTierProvider = StreamProvider<PurchaseTier>((ref) {
  final service = ref.watch(purchaseServiceProvider);
  return service.tierStream;
});

final isPremiumProvider = Provider<bool>((ref) {
  final tier = ref.watch(premiumTierProvider).valueOrNull;
  if (tier == null) {
    return ref.read(purchaseServiceProvider).isPremiumOrAbove;
  }
  return tier != PurchaseTier.free;
});
