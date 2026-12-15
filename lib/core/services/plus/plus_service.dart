import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:monekin/core/database/services/app-data/app_data_service.dart';
import 'package:monekin/core/utils/logger.dart';
import 'package:monekin/core/utils/uuid.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:rxdart/rxdart.dart';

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

  CustomerInfo? _customerInfo;

  Stream<bool> get isPlusActiveStream => _isPlusActive.stream.distinct();
  bool get isPlusActive => _isPlusActive.value;

  /// Plus is included for free on Windows, for now
  bool get isFreeOnThisPlatform => !kIsWeb && Platform.isWindows;

  String? get plusId => appStateData[AppDataKey.plusId];

  /// The purchase that gives Plus, `null` if Plus is not active
  EntitlementInfo? get activePlan =>
      _customerInfo?.entitlements.active[_entitlementId];

  /// Store page to manage the subscription, `null` if there is none
  String? get managementUrl => _customerInfo?.managementURL;

  /// Plus is sold in Google Play only, so other installs (APKs from other
  /// sources, other platforms) can't buy it. Debug builds can, for testing.
  Future<bool> get canPurchase async {
    if (kIsWeb || !Platform.isAndroid) return false;

    return kDebugMode ||
        (await PackageInfo.fromPlatform()).installerStore ==
            'com.android.vending';
  }

  Future<void> init() async {
    if (isFreeOnThisPlatform) {
      _isPlusActive.add(true);
    } else {
      await _syncPlusId();
    }
  }

  /// Creates the Plus ID if needed and connects to RevenueCat. Call it before
  /// showing the Plus plans or restoring purchases.
  Future<void> connect() async {
    if (appStateData[AppDataKey.plusId] == null) {
      await AppDataService.instance.setItem(AppDataKey.plusId, generateUUID());
    }
    await _syncPlusId();
  }

  /// Switches to the Plus ID of a restored backup
  Future<void> onBackupRestored() async {
    // Backups without a Plus ID keep the current one
    if (appStateData[AppDataKey.plusId] == null && _plusId != null) {
      await AppDataService.instance.setItem(AppDataKey.plusId, _plusId);
    }
    await _syncPlusId();
  }

  /// The plans that can be bought, `null` if they can't be loaded
  Future<Offering?> getPlans() async {
    await connect();
    return (await Purchases.getOfferings()).current;
  }

  /// Buys a plan. Returns `false` if the user cancels the purchase.
  Future<bool> purchase(Package plan) async {
    try {
      final result = await Purchases.purchase(PurchaseParams.package(plan));
      _onCustomerInfo(result.customerInfo);
      return true;
    } on PlatformException catch (e) {
      if (PurchasesErrorHelper.getErrorCode(e) ==
          PurchasesErrorCode.purchaseCancelledError) {
        return false;
      }
      rethrow;
    }
  }

  /// Buys the `donate` product, which is separate from Plus. Returns `false`
  /// if the user cancels the purchase.
  Future<bool> donate() async {
    await connect();

    final products = await Purchases.getProducts([
      'donate',
    ], productCategory: ProductCategory.nonSubscription);
    if (products.isEmpty) throw Exception('Donation product not found');

    try {
      await Purchases.purchase(PurchaseParams.storeProduct(products.first));
      return true;
    } on PlatformException catch (e) {
      if (PurchasesErrorHelper.getErrorCode(e) ==
          PurchasesErrorCode.purchaseCancelledError) {
        return false;
      }
      rethrow;
    }
  }

  /// Transfers the purchases of the store account to the current Plus ID
  Future<void> restorePurchases() async {
    await connect();
    _onCustomerInfo(await Purchases.restorePurchases());
  }

  /// Points RevenueCat to the saved Plus ID. Users without one (they never
  /// used Plus) don't contact RevenueCat.
  Future<void> _syncPlusId() async {
    final plusId = appStateData[AppDataKey.plusId];
    if (kIsWeb || !Platform.isAndroid || plusId == null || plusId == _plusId) {
      return;
    }

    try {
      if (_plusId == null) {
        await Purchases.configure(
          PurchasesConfiguration(
            kDebugMode && _testStoreApiKey.isNotEmpty
                ? _testStoreApiKey
                : _googleApiKey,
          )..appUserID = plusId,
        );
        Purchases.addCustomerInfoUpdateListener(_onCustomerInfo);
      } else {
        await Purchases.logIn(plusId);
      }
      _plusId = plusId;

      // Returns the cached info when offline
      _onCustomerInfo(await Purchases.getCustomerInfo());
    } catch (e) {
      Logger.printDebug('Could not get the Plus status: $e');
    }
  }

  void _onCustomerInfo(CustomerInfo info) {
    _customerInfo = info;
    _isPlusActive.add(info.entitlements.active.containsKey(_entitlementId));
  }
}
