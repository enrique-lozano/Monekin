import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:monekin/core/database/services/app-data/app_data_service.dart';
import 'package:monekin/core/utils/logger.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:rxdart/rxdart.dart';
import 'package:uuid/uuid.dart';

/// Tells the whole app whether Monekin Plus is active. Purchases are tracked
/// by RevenueCat under an anonymous Plus ID, so no account is needed.
class PlusService {
  PlusService._();
  static final PlusService instance = PlusService._();

  /// Public SDK key of RevenueCat for Google Play (safe to ship in the app)
  static const _googleApiKey = 'goog_XszWLmayDDTLzwMUgxYNCoJqMAL';

  /// Key of the RevenueCat Test Store, to simulate purchases in debug builds.
  /// Copy the `test_...` key from RevenueCat (Project settings > API keys >
  /// Test Store), then run:
  /// `flutter run --dart-define=REVENUECAT_TEST_STORE_KEY=test_...`
  static const _testStoreApiKey = String.fromEnvironment(
    'REVENUECAT_TEST_STORE_KEY',
  );

  static const _entitlementId = 'plus';

  final _isPlusActive = BehaviorSubject<bool>.seeded(false);

  /// Plus ID that RevenueCat is currently using, `null` if not configured
  String? _plusId;

  Stream<bool> get isPlusActiveStream => _isPlusActive.stream.distinct();
  bool get isPlusActive => _isPlusActive.value;

  bool get _usesRevenueCat => !kIsWeb && Platform.isAndroid;

  Future<void> init() async {
    // Plus is included for free on Windows, for now
    if (!kIsWeb && Platform.isWindows) {
      _isPlusActive.add(true);
      return;
    }

    // Only users that have a Plus ID (they used Plus before) contact RevenueCat
    final plusId = appStateData[AppDataKey.plusId];
    if (plusId != null) await _connect(plusId);
  }

  /// Connects to RevenueCat, creating the Plus ID if needed. Call it before
  /// showing the Plus plans or restoring purchases.
  Future<void> connect() async {
    if (_plusId == null) await _connect(await _getOrCreatePlusId());
  }

  /// Switches to the Plus ID of a restored backup. Backups without a Plus ID
  /// keep the current one.
  Future<void> onBackupRestored() async {
    final currentId = _plusId;
    final restoredId = appStateData[AppDataKey.plusId];

    if (restoredId == null) {
      if (currentId != null) {
        await AppDataService.instance.setItem(AppDataKey.plusId, currentId);
      }
      return;
    }

    if (currentId == null) return _connect(restoredId);
    if (restoredId == currentId) return;

    try {
      final result = await Purchases.logIn(restoredId);
      _plusId = restoredId;
      _onCustomerInfo(result.customerInfo);
    } catch (e) {
      Logger.printDebug('Could not switch to the restored Plus ID: $e');
    }
  }

  /// Transfers the purchases of the store account to the current Plus ID
  Future<void> restorePurchases() async {
    await connect();
    _onCustomerInfo(await Purchases.restorePurchases());
  }

  Future<void> _connect(String plusId) async {
    if (!_usesRevenueCat) return;

    try {
      await Purchases.configure(
        PurchasesConfiguration(
          kDebugMode && _testStoreApiKey.isNotEmpty
              ? _testStoreApiKey
              : _googleApiKey,
        )..appUserID = plusId,
      );
      _plusId = plusId;

      Purchases.addCustomerInfoUpdateListener(_onCustomerInfo);

      // Returns the cached info when offline
      _onCustomerInfo(await Purchases.getCustomerInfo());
    } catch (e) {
      Logger.printDebug('Could not get the Plus status: $e');
    }
  }

  Future<String> _getOrCreatePlusId() async {
    final savedId = appStateData[AppDataKey.plusId];
    if (savedId != null) return savedId;

    final newId = const Uuid().v4();
    await AppDataService.instance.setItem(AppDataKey.plusId, newId);

    return newId;
  }

  void _onCustomerInfo(CustomerInfo info) {
    _isPlusActive.add(info.entitlements.active.containsKey(_entitlementId));
  }
}
