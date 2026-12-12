// Automatic FlutterFlow imports
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/custom_code/widgets/index.dart'; // Imports other custom widgets
import 'package:flutter/material.dart' hide RepeatMode;
// Begin custom widget code
// DO NOT REMOVE OR MODIFY THE CODE ABOVE!

import 'package:flutter/material.dart';

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

// =============================================================================
// DESIGN TOKENS & COLOR SYSTEM (Cockpit Midnight Gradient Palette)
// =============================================================================

class _AeroPalette {
  static const Color bgTop = Color(0xFF131D33);
  static const Color bgUpperMid = Color(0xFF0D1526);
  static const Color bgLowerMid = Color(0xFF080E1B);
  static const Color bgBottom = Color(0xFF050810);

  static const Color surface = Color(0xFF111B2E);
  static const Color surfaceElevated = Color(0xFF16233B);
  static const Color surfaceSubtle = Color(0xFF0B1221);
  static const Color border = Color(0xFF223354);
  static const Color borderBright = Color(0xFF2F4773);

  static const Color cyan = Color(0xFF38BDF8);
  static const Color blue = Color(0xFF60A5FA);
  static const Color emerald = Color(0xFF34D399);
  static const Color amber = Color(0xFFFBBF24);
  static const Color coral = Color(0xFFFB7185);
  static const Color violet = Color(0xFFA78BFA);

  static const Color textPrimary = Color(0xFFF1F5F9);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  static Color a(Color color, double opacity) =>
      color.withAlpha((opacity * 255).clamp(0, 255).round());

  static const LinearGradient pageGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.0, 0.34, 0.72, 1.0],
    colors: [bgTop, bgUpperMid, bgLowerMid, bgBottom],
  );
}

enum _AeroPage {
  home,
  webView,
  dragLab,
  isaLab,
  turnLab,
  licenses,
  paywall,
}

// =============================================================================
// ICAO STANDARD ATMOSPHERE & AVIATION PHYSICS ENGINE (Textbook Exact)
// =============================================================================

class _AeroPhysics {
  static const double g0 = 9.80665; // m/s^2
  static const double gFt = 32.17404856; // ft/s^2
  static const double rAir = 287.05287; // J/(kg*K)
  static const double gamma = 1.4;
  static const double t0 = 288.15; // K (15.0 C)
  static const double p0 = 101325.0; // Pa (1013.25 hPa)
  static const double p0Hpa = 1013.25;
  static const double rho0 = 1.225; // kg/m^3
  static const double lapse = 0.0065; // K/m up to 11,000 m
  static const double tropM = 11000.0; // m (36,089.24 ft)
  static const double tropFt = 36089.2388;
  static const double tTrop = 216.65; // K (-56.5 C)
  static const double pTrop = 22632.06397; // Pa
  static const double rhoTrop = 0.3639179; // kg/m^3
  static const double a0Kt = 661.4788; // Standard sea level speed of sound (kt)
  static const double ktToMs = 0.514444444;
  static const double ktToFps = 1.687809857;
  static const double ftToM = 0.3048;
  static const double nmToFt = 6076.115486;

  /// Exact ISA temperature (K) at geopotential altitude (ft)
  static double isaTempK(double altFt) {
    final double hM = (altFt * ftToM).clamp(-2000.0, 20000.0);
    if (hM <= tropM) {
      return t0 - lapse * hM;
    }
    return tTrop;
  }

  /// Exact ISA pressure (Pa) at pressure altitude (ft)
  static double isaPressurePa(double pressureAltFt) {
    final double hM = (pressureAltFt * ftToM).clamp(-2000.0, 20000.0);
    if (hM <= tropM) {
      final double t = t0 - lapse * hM;
      return p0 * math.pow((t / t0).clamp(0.01, 2.0), 5.25587611).toDouble();
    } else {
      return pTrop * math.exp(-g0 * (hM - tropM) / (rAir * tTrop));
    }
  }

  /// Exact ISA air density (kg/m^3) at pressure altitude (ft)
  static double isaDensity(double pressureAltFt) {
    final double p = isaPressurePa(pressureAltFt);
    final double t = isaTempK(pressureAltFt);
    return p / (rAir * t);
  }

  /// Exact pressure altitude (ft) from indicated altitude (ft) and QNH (hPa)
  static double pressureAltitudeFt(double indicatedAltFt, double qnhHpa) {
    final double ratio = (qnhHpa / p0Hpa).clamp(0.5, 1.5);
    final double deltaFt =
        145366.45 * (1.0 - math.pow(ratio, 0.190284).toDouble());
    return indicatedAltFt + deltaFt;
  }

  /// Exact density altitude (ft) from actual air density (kg/m^3)
  static double densityAltitudeFt(double rho) {
    final double safeRho = rho.clamp(0.02, 2.0);
    double hM;
    if (safeRho >= rhoTrop) {
      final double ratio = safeRho / rho0;
      hM = (t0 / lapse) * (1.0 - math.pow(ratio, 1.0 / 4.25587611).toDouble());
    } else {
      hM = tropM - (rAir * tTrop / g0) * math.log(safeRho / rhoTrop);
    }
    return hM / ftToM;
  }

  /// Compressible subsonic Saint-Venant airspeed chain from CAS (kt), Pressure Alt (ft), OAT (C)
  static _IsaComputation computeIsaAndAirspeed({
    required double indicatedAltFt,
    required double qnhHpa,
    required double oatC,
    required double casKt,
  }) {
    final double paFt = pressureAltitudeFt(indicatedAltFt, qnhHpa);
    final double isaK = isaTempK(paFt);
    final double isaC = isaK - 273.15;
    final double isaDevC = oatC - isaC;

    final double staticP = isaPressurePa(paFt);
    final double delta = staticP / p0;
    final double oatK = (oatC + 273.15).clamp(150.0, 360.0);
    final double rho = staticP / (rAir * oatK);
    final double sigma = rho / rho0;
    final double daFt = densityAltitudeFt(rho);

    // Impact pressure qc from CAS (exact isentropic subsonic Saint-Venant)
    final double casRatio = casKt / a0Kt;
    final double qc =
        p0 * (math.pow(1.0 + 0.2 * casRatio * casRatio, 3.5).toDouble() - 1.0);

    // Mach number from qc / P
    final double machTerm =
        math.pow((qc / staticP) + 1.0, 2.0 / 7.0).toDouble() - 1.0;
    final double mach = math.sqrt((5.0 * machTerm).clamp(0.0, 25.0));

    // Local Speed of Sound (kt)
    final double lssKt = 38.967854 * math.sqrt(oatK);

    // True Airspeed (kt)
    final double tasKt = mach * lssKt;

    // Equivalent Airspeed (kt) - CAS corrected for compressibility
    final double easKt = tasKt * math.sqrt(sigma);
    final double compCorrectionKt = easKt - casKt;

    // Total Air Temperature (K=1.0 recovery) & Ram Rise
    final double tatK = oatK * (1.0 + 0.2 * mach * mach);
    final double tatC = tatK - 273.15;
    final double ramRiseC = tatK - oatK;

    // Dynamic pressure q = 0.5 * rho * V_tas^2 (in hPa)
    final double tasMs = tasKt * ktToMs;
    final double dynPressureHpa = 0.5 * rho * tasMs * tasMs / 100.0;

    return _IsaComputation(
      pressureAltFt: paFt,
      densityAltFt: daFt,
      isaTempC: isaC,
      isaDevC: isaDevC,
      staticPressureHpa: staticP / 100.0,
      pressureRatioDelta: delta,
      densityKgM3: rho,
      densityRatioSigma: sigma,
      lssKt: lssKt,
      mach: mach,
      easKt: easKt,
      tasKt: tasKt,
      compCorrectionKt: compCorrectionKt,
      tatC: tatC,
      ramRiseC: ramRiseC,
      dynamicPressureHpa: dynPressureHpa,
    );
  }
}

class _IsaComputation {
  const _IsaComputation({
    required this.pressureAltFt,
    required this.densityAltFt,
    required this.isaTempC,
    required this.isaDevC,
    required this.staticPressureHpa,
    required this.pressureRatioDelta,
    required this.densityKgM3,
    required this.densityRatioSigma,
    required this.lssKt,
    required this.mach,
    required this.easKt,
    required this.tasKt,
    required this.compCorrectionKt,
    required this.tatC,
    required this.ramRiseC,
    required this.dynamicPressureHpa,
  });

  final double pressureAltFt;
  final double densityAltFt;
  final double isaTempC;
  final double isaDevC;
  final double staticPressureHpa;
  final double pressureRatioDelta;
  final double densityKgM3;
  final double densityRatioSigma;
  final double lssKt;
  final double mach;
  final double easKt;
  final double tasKt;
  final double compCorrectionKt;
  final double tatC;
  final double ramRiseC;
  final double dynamicPressureHpa;
}

// =============================================================================
// MAIN ROOT CUSTOM WIDGET (SINGLE WIDGET FOR ENTIRE APPLICATION)
// =============================================================================

class AeroLabSuiteWidget extends StatefulWidget {
  const AeroLabSuiteWidget({
    super.key,
    this.width,
    this.height,
    this.webViewUrl,
    this.onPrivacyPolicyTap,
    this.onTermsOfUseTap,
    this.onContactUsTap,
  });

  final double? width;
  final double? height;
  final String? webViewUrl;
  final Future Function()? onPrivacyPolicyTap;
  final Future Function()? onTermsOfUseTap;
  final Future Function()? onContactUsTap;

  @override
  State<AeroLabSuiteWidget> createState() => _AeroLabSuiteWidgetState();
}

class _AeroLabSuiteWidgetState extends State<AeroLabSuiteWidget> {
  // RevenueCat Config (Airfoil Lab 3D)
  static const String _kAppleApiKey = 'appl_nnQxCiKezOEwFTyRgxRdoBWrxpD';
  static const String _kProEntitlementId = 'airfoil_lab_pro';
  static const String _kDefaultLifetimePackageId = r'$rc_lifetime';
  static const String _kDirectProductId = 'com.airfoillab3d.pro.lifetime';

  _AeroPage _currentPage = _AeroPage.home;
  _AeroPage? _pendingTargetPage;

  // RevenueCat State
  bool _isPro = false;
  bool _sessionPurchaseConfirmed = false;
  bool _listenerAttached = false;
  bool _isLoadingOfferings = false;
  bool _isPurchasing = false;
  bool _isRestoring = false;
  Package? _lifetimePackage;
  StoreProduct? _directProduct;
  String? _livePriceString;
  String? _lastLoadError;

  // Subtle Status Banner State
  String? _toastMessage;
  Color _toastAccent = const Color(0xFFFFFFFF);
  IconData _toastIcon = Icons.info_outline_rounded;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    _initRevenueCatCheck();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    if (_listenerAttached && !kIsWeb) {
      try {
        Purchases.removeCustomerInfoUpdateListener(_onCustomerInfoUpdated);
      } catch (_) {}
      _listenerAttached = false;
    }
    super.dispose();
  }

  // ===========================================================================
  // REVENUECAT BACKGROUND SYNC & ACTIONS
  // ===========================================================================
  bool _hasProAccess(CustomerInfo info) {
    // 1) Exact RevenueCat Entitlement ID match
    if (info.entitlements.active.containsKey(_kProEntitlementId)) {
      return true;
    }
    // 2) Any active entitlement in this single-tier Lifetime Pro app
    if (info.entitlements.active.isNotEmpty) {
      return true;
    }
    // 3) Direct App Store Non-Consumable receipt check
    final String? loadedProductId =
        _lifetimePackage?.storeProduct.identifier ?? _directProduct?.identifier;
    if (info.allPurchasedProductIdentifiers.contains(_kDirectProductId) ||
        (loadedProductId != null &&
            info.allPurchasedProductIdentifiers.contains(loadedProductId))) {
      return true;
    }
    // 4) Non-subscription transaction log check
    for (final StoreTransaction tx in info.nonSubscriptionTransactions) {
      if (tx.productIdentifier == _kDirectProductId ||
          (loadedProductId != null &&
              tx.productIdentifier == loadedProductId)) {
        return true;
      }
    }
    return false;
  }

  CustomerInfo? _extractCustomerInfo(dynamic result) {
    if (result is CustomerInfo) {
      return result;
    }
    try {
      final dynamic info = result.customerInfo;
      if (info is CustomerInfo) {
        return info;
      }
    } catch (_) {}
    return null;
  }

  void _onCustomerInfoUpdated(CustomerInfo info) {
    final bool hasPro = _hasProAccess(info);
    if (!mounted) return;
    if (hasPro || !_sessionPurchaseConfirmed) {
      if (_isPro != hasPro) {
        setState(() => _isPro = hasPro);
      }
    }
  }

  void _unlockProAccess({required String message}) {
    _sessionPurchaseConfirmed = true;
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    final _AeroPage destination = _currentPage == _AeroPage.paywall
        ? (_pendingTargetPage ?? _AeroPage.home)
        : _currentPage;
    setState(() {
      _isPro = true;
      _pendingTargetPage = null;
      _currentPage = destination;
    });
    _showToast(message, isSuccess: true);
  }

  Future<bool> _ensureConfigured() async {
    if (kIsWeb) return false;
    try {
      final bool configured = await Purchases.isConfigured;
      if (!configured) {
        await Purchases.configure(
          PurchasesConfiguration(_kAppleApiKey),
        );
      }
      if (!_listenerAttached) {
        Purchases.addCustomerInfoUpdateListener(_onCustomerInfoUpdated);
        _listenerAttached = true;
      }
      return true;
    } catch (e) {
      _lastLoadError = 'Config error: $e';
      return false;
    }
  }

  Future<void> _initRevenueCatCheck() async {
    if (kIsWeb) return;
    if (!await _ensureConfigured()) return;
    await Future.wait([
      _refreshEntitlementStatus(forceFresh: true),
      _loadLifetimeOffering(),
    ]);
  }

  Future<bool> _refreshEntitlementStatus({bool forceFresh = false}) async {
    if (!await _ensureConfigured()) return _isPro;
    try {
      if (forceFresh) {
        try {
          await Purchases.invalidateCustomerInfoCache();
        } catch (_) {}
      }
      final CustomerInfo info = await Purchases.getCustomerInfo();
      final bool hasPro = _hasProAccess(info);
      if (mounted && (hasPro || !_sessionPurchaseConfirmed)) {
        setState(() => _isPro = hasPro);
      }
      return hasPro || _sessionPurchaseConfirmed;
    } catch (_) {
      return _isPro;
    }
  }

  Future<void> _loadLifetimeOffering() async {
    if (!await _ensureConfigured()) return;
    if (mounted) {
      setState(() {
        _isLoadingOfferings = true;
        _lastLoadError = null;
      });
    }
    try {
      // 1) Try RevenueCat Offerings (current -> default -> any)
      final Offerings offerings = await Purchases.getOfferings();
      final Offering? targetOffering = offerings.current ??
          offerings.getOffering('default') ??
          (offerings.all.values.isNotEmpty ? offerings.all.values.first : null);

      if (targetOffering != null) {
        final Package? pkg = targetOffering.lifetime ??
            targetOffering.getPackage(_kDefaultLifetimePackageId) ??
            (targetOffering.availablePackages.isNotEmpty
                ? targetOffering.availablePackages.first
                : null);

        if (pkg != null && mounted) {
          setState(() {
            _lifetimePackage = pkg;
            _livePriceString = pkg.storeProduct.priceString;
            _lastLoadError = null;
          });
          return;
        }
      }

      // 2) Direct Apple StoreKit Fallback (bypasses Offering config delays)
      final List<StoreProduct> directProducts = await Purchases.getProducts(
        [_kDirectProductId],
        productCategory: ProductCategory.nonSubscription,
      );

      if (directProducts.isNotEmpty && mounted) {
        setState(() {
          _directProduct = directProducts.first;
          _livePriceString = directProducts.first.priceString;
          _lastLoadError = null;
        });
        return;
      }

      _lastLoadError = 'Apple returned 0 products for $_kDirectProductId';
    } on PlatformException catch (e) {
      _lastLoadError = 'RC [${e.code}]: ${e.message ?? e.details}';
    } catch (e) {
      _lastLoadError = 'Load error: $e';
    } finally {
      if (mounted) {
        setState(() => _isLoadingOfferings = false);
      }
    }
  }

  Future<void> _handlePurchaseLifetime() async {
    if (_isPurchasing || _isRestoring) return;

    if (kIsWeb) {
      _showToast('Purchases are available on iOS devices.');
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() => _isPurchasing = true);

    try {
      if (_lifetimePackage == null && _directProduct == null) {
        await _loadLifetimeOffering();
      }

      final Package? pkg = _lifetimePackage;
      final StoreProduct? direct = _directProduct;

      if (pkg == null && direct == null) {
        if (mounted) {
          _showToast(
            _lastLoadError ??
                'Unable to load product right now. Please try again.',
            isError: true,
          );
        }
        return;
      }

      final dynamic purchaseResult = (pkg != null)
          ? await Purchases.purchasePackage(pkg)
          : await Purchases.purchaseStoreProduct(direct!);

      // Inspect CustomerInfo returned directly from StoreKit/RevenueCat
      final CustomerInfo? directInfo = _extractCustomerInfo(purchaseResult);
      bool hasPro = directInfo != null && _hasProAccess(directInfo);

      // Force-refresh cache if entitlement is still propagating
      if (!hasPro) {
        hasPro = await _refreshEntitlementStatus(forceFresh: true);
      }

      // Note: purchasePackage / purchaseStoreProduct only returns without
      // throwing when Apple StoreKit confirms the purchase succeeded.
      _unlockProAccess(
        message: 'Lifetime Pro unlocked. Welcome aboard.',
      );
    } on PlatformException catch (e) {
      final PurchasesErrorCode code = PurchasesErrorHelper.getErrorCode(e);
      if (code == PurchasesErrorCode.productAlreadyPurchasedError) {
        try {
          await Purchases.invalidateCustomerInfoCache();
        } catch (_) {}
        try {
          final CustomerInfo restoredInfo = await Purchases.restorePurchases();
          if (_hasProAccess(restoredInfo)) {
            _unlockProAccess(
              message: 'Purchase restored. Full access unlocked.',
            );
            return;
          }
        } catch (_) {}
      }
      if (code != PurchasesErrorCode.purchaseCancelledError && mounted) {
        _showToast(
          'Purchase error [${e.code}]: ${e.message ?? 'Please try again.'}',
          isError: true,
        );
      }
    } catch (e) {
      if (mounted) {
        _showToast(
          'Error: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPurchasing = false);
      }
    }
  }

  Future<void> _handleRestorePurchases() async {
    if (_isRestoring || _isPurchasing) return;

    if (kIsWeb) {
      _showToast('Restore is available on iOS devices.');
      return;
    }

    HapticFeedback.lightImpact();
    setState(() => _isRestoring = true);

    try {
      if (!await _ensureConfigured()) return;
      try {
        await Purchases.invalidateCustomerInfoCache();
      } catch (_) {}

      final CustomerInfo info = await Purchases.restorePurchases();
      final bool hasPro = _hasProAccess(info);

      if (!mounted) return;

      if (hasPro) {
        _unlockProAccess(
          message: 'Purchase restored. Full access unlocked.',
        );
      } else {
        _showToast('No previous purchase found for this account.');
      }
    } catch (_) {
      if (mounted) {
        _showToast(
          'Restore failed. Check your connection and try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRestoring = false);
      }
    }
  }

  void _showToast(
    String message, {
    bool isSuccess = false,
    bool isError = false,
  }) {
    _toastTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _toastMessage = message;
      _toastAccent = isSuccess
          ? _AeroPalette.emerald
          : isError
              ? _AeroPalette.coral
              : _AeroPalette.textPrimary;
      _toastIcon = isSuccess
          ? Icons.check_circle_outline_rounded
          : isError
              ? Icons.error_outline_rounded
              : Icons.info_outline_rounded;
    });
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _toastMessage = null);
      }
    });
  }

  // ===========================================================================
  // NAVIGATION & FEATURE GATING
  // ===========================================================================
  void _navigateTo(_AeroPage page) {
    if (_currentPage == page) return;
    setState(() {
      _currentPage = page;
    });
  }

  void _openPaywall({_AeroPage? targetPage}) {
    if (targetPage != null) {
      _pendingTargetPage = targetPage;
    }
    if (_livePriceString == null && !_isLoadingOfferings && !kIsWeb) {
      _loadLifetimeOffering();
    }
    setState(() {
      _currentPage = _AeroPage.paywall;
    });
  }

  Future<void> _handleProtectedFeatureTap(_AeroPage targetPage) async {
    if (_isPro) {
      _navigateTo(targetPage);
      return;
    }

    if (_livePriceString == null && !_isLoadingOfferings && !kIsWeb) {
      _loadLifetimeOffering();
    }

    HapticFeedback.lightImpact();
    _pendingTargetPage = targetPage;
    await _showUnlockPromptDialog(targetPage);
  }

  Future<void> _showUnlockPromptDialog(_AeroPage targetPage) async {
    late final String title;
    late final String description;

    switch (targetPage) {
      case _AeroPage.webView:
        title = 'C172S 3D Aerodynamics Lab';
        description =
            'Unlock the real-time 3D wind tunnel to adjust wing geometry, angle of attack, aspect ratio, lift, drag, and stall margin.';
        break;
      case _AeroPage.isaLab:
        title = 'ISA & True Airspeed Lab';
        description =
            'Unlock the ICAO Doc 7488 atmospheric engine with density altitude, compressible EAS/TAS/Mach conversion, and TAT ram rise.';
        break;
      case _AeroPage.turnLab:
        title = 'Turn Radius & Rate Visualizer';
        description =
            'Unlock the live animated turn trajectory radar with wind drift trochoids, load factor G-limits, and accelerated stall speeds.';
        break;
      default:
        title = 'Airfoil Lab 3D Pro';
        description =
            'Unlock the full 3D wind tunnel and all offline flight physics laboratories with a single lifetime purchase.';
    }

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Unlock Pro',
      barrierColor: const Color(0xB803060B),
      transitionDuration: const Duration(milliseconds: 210),
      pageBuilder: (dialogContext, anim1, anim2) {
        return BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(24, 26, 24, 18),
                    decoration: BoxDecoration(
                      color: _AeroPalette.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: _AeroPalette.borderBright,
                        width: 1,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x99000000),
                          blurRadius: 32,
                          offset: Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: _AeroPalette.surfaceElevated,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _AeroPalette.borderBright,
                              ),
                            ),
                            child: const Icon(
                              Icons.lock_outline_rounded,
                              color: _AeroPalette.textPrimary,
                              size: 22,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _AeroPalette.textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          description,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _AeroPalette.textSecondary,
                            fontSize: 13.5,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(dialogContext).pop();
                              _openPaywall(targetPage: targetPage);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: _AeroPalette.bgBottom,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            child: const Text(
                              'Unlock Now',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          style: TextButton.styleFrom(
                            foregroundColor: _AeroPalette.textSecondary,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                          ),
                          child: const Text(
                            'Not Now',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, secondaryAnim, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width ?? double.infinity,
      height: widget.height ?? double.infinity,
      child: Material(
        color: _AeroPalette.bgBottom,
        child: Container(
          decoration: const BoxDecoration(
            gradient: _AeroPalette.pageGradient,
          ),
          child: Stack(
            children: [
              // Subtle ambient atmospheric glow at top
              Positioned(
                top: -120,
                left: -80,
                right: -80,
                height: 320,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0.0, -0.3),
                        radius: 0.95,
                        colors: [
                          _AeroPalette.a(_AeroPalette.cyan, 0.13),
                          _AeroPalette.a(_AeroPalette.blue, 0.04),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: _buildCurrentPage(),
                ),
              ),
              if (_toastMessage != null)
                Positioned(
                  left: 20,
                  right: 20,
                  top: MediaQuery.of(context).padding.top + 12,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Material(
                        color: Colors.transparent,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: _AeroPalette.a(_AeroPalette.surface, 0.96),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: _AeroPalette.a(_toastAccent, 0.40),
                              width: 1,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x66000000),
                                blurRadius: 18,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _toastIcon,
                                color: _toastAccent,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  _toastMessage!,
                                  style: const TextStyle(
                                    color: _AeroPalette.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentPage() {
    switch (_currentPage) {
      case _AeroPage.home:
        return _HomeDashboardPage(
          key: const ValueKey('page_home'),
          isPro: _isPro,
          isRestoring: _isRestoring,
          onOpenWebView: () => _handleProtectedFeatureTap(_AeroPage.webView),
          onOpenDragLab: () => _navigateTo(_AeroPage.dragLab),
          onOpenIsaLab: () => _handleProtectedFeatureTap(_AeroPage.isaLab),
          onOpenTurnLab: () => _handleProtectedFeatureTap(_AeroPage.turnLab),
          onOpenLicenses: () => _navigateTo(_AeroPage.licenses),
          onRestorePurchasesTap: _handleRestorePurchases,
          onPrivacyPolicyTap: widget.onPrivacyPolicyTap,
          onTermsOfUseTap: widget.onTermsOfUseTap,
        );
      case _AeroPage.webView:
        return _AeroWebViewPage(
          key: const ValueKey('page_webview'),
          initialUrl: widget.webViewUrl,
          onBack: () => _navigateTo(_AeroPage.home),
        );
      case _AeroPage.dragLab:
        return _TotalDragLabPage(
          key: const ValueKey('page_drag_lab'),
          onBack: () => _navigateTo(_AeroPage.home),
        );
      case _AeroPage.isaLab:
        return _IsaTasLabPage(
          key: const ValueKey('page_isa_lab'),
          onBack: () => _navigateTo(_AeroPage.home),
        );
      case _AeroPage.turnLab:
        return _TurnVisualizerLabPage(
          key: const ValueKey('page_turn_lab'),
          onBack: () => _navigateTo(_AeroPage.home),
        );
      case _AeroPage.licenses:
        return _LicensesPage(
          key: const ValueKey('page_licenses'),
          onBack: () => _navigateTo(_AeroPage.home),
        );
      case _AeroPage.paywall:
        return _buildPaywallPage();
    }
  }

  // ===========================================================================
  // CLEAN MINIMALIST PAYWALL SCREEN (MATCHING _AeroPalette)
  // ===========================================================================
  Widget _buildPaywallPage() {
    return LayoutBuilder(
      key: const ValueKey('page_paywall'),
      builder: (context, constraints) {
        final bool isTablet = constraints.maxWidth >= 650;

        return CustomScrollView(
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  isTablet ? 36 : 24,
                  12,
                  isTablet ? 36 : 24,
                  20,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Minimal Close Button
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => _navigateTo(_AeroPage.home),
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: _AeroPalette.surfaceElevated,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: _AeroPalette.border,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    color: _AeroPalette.textSecondary,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const Spacer(flex: 2),

                        // App Mark & Clean Headline
                        Center(
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: _AeroPalette.surfaceElevated,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _AeroPalette.borderBright,
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.flight_takeoff_rounded,
                              color: _AeroPalette.textPrimary,
                              size: 26,
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'Airfoil Lab 3D Pro',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _AeroPalette.textPrimary,
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Pay once. Own it forever.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _AeroPalette.textSecondary,
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),

                        const SizedBox(height: 30),

                        // 5 Concise Authentic Features
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Column(
                            children: [
                              _buildPaywallFeatureLine(
                                'Interactive C172S 3D Wind Tunnel & wing lab',
                              ),
                              const SizedBox(height: 14),
                              _buildPaywallFeatureLine(
                                'ICAO Doc 7488 ISA, density altitude & Mach lab',
                              ),
                              const SizedBox(height: 14),
                              _buildPaywallFeatureLine(
                                'Live Turn Radius, G-load & wind drift radar',
                              ),
                              const SizedBox(height: 14),
                              _buildPaywallFeatureLine(
                                'Real-time lift, drag, stall & static margin',
                              ),
                              const SizedBox(height: 14),
                              _buildPaywallFeatureLine(
                                'One-time purchase — all future updates free',
                              ),
                            ],
                          ),
                        ),

                        const Spacer(flex: 3),
                        const SizedBox(height: 26),

                        // Single Clean Lifetime Summary Strip
                        InkWell(
                          onTap: (_livePriceString == null &&
                                  !_isLoadingOfferings &&
                                  !kIsWeb)
                              ? _loadLifetimeOffering
                              : null,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 16,
                            ),
                            decoration: BoxDecoration(
                              color: _AeroPalette.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _AeroPalette.borderBright,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Lifetime Access',
                                        style: TextStyle(
                                          color: _AeroPalette.textPrimary,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      SizedBox(height: 3),
                                      Text(
                                        'One-time payment • No subscription',
                                        style: TextStyle(
                                          color: _AeroPalette.textSecondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                if (_isLoadingOfferings)
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        _AeroPalette.textSecondary,
                                      ),
                                    ),
                                  )
                                else if (_livePriceString != null)
                                  Text(
                                    _livePriceString!,
                                    style: const TextStyle(
                                      color: _AeroPalette.textPrimary,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                    ),
                                  )
                                else
                                  const Text(
                                    'Once',
                                    style: TextStyle(
                                      color: _AeroPalette.textSecondary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Crisp Pure-White Primary CTA Button
                        SizedBox(
                          height: 54,
                          child: ElevatedButton(
                            onPressed:
                                _isPurchasing ? null : _handlePurchaseLifetime,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              disabledBackgroundColor: const Color(0xCCFFFFFF),
                              foregroundColor: _AeroPalette.bgBottom,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                            child: _isPurchasing
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        _AeroPalette.bgBottom,
                                      ),
                                    ),
                                  )
                                : Text(
                                    _livePriceString != null
                                        ? 'Unlock Lifetime • $_livePriceString'
                                        : 'Unlock Lifetime',
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        // Quiet Minimal Footer Links
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 2,
                          runSpacing: 4,
                          children: [
                            _buildPaywallFooterAction(
                              label: _isRestoring
                                  ? 'Restoring...'
                                  : 'Restore Purchase',
                              onTap: _isRestoring
                                  ? () {}
                                  : _handleRestorePurchases,
                            ),
                            _buildPaywallDot(),
                            _buildPaywallFooterAction(
                              label: 'Privacy Policy',
                              onTap: () async {
                                await widget.onPrivacyPolicyTap?.call();
                              },
                            ),
                            _buildPaywallDot(),
                            _buildPaywallFooterAction(
                              label: 'Terms of Use',
                              onTap: () async {
                                await widget.onTermsOfUseTap?.call();
                              },
                            ),
                            _buildPaywallDot(),
                            _buildPaywallFooterAction(
                              label: 'Contact Us',
                              onTap: () async {
                                await widget.onContactUsTap?.call();
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPaywallFeatureLine(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: _AeroPalette.surfaceElevated,
            shape: BoxShape.circle,
            border: Border.all(
              color: _AeroPalette.borderBright,
              width: 1,
            ),
          ),
          child: const Icon(
            Icons.check_rounded,
            color: _AeroPalette.textPrimary,
            size: 13,
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: _AeroPalette.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.3,
              letterSpacing: -0.1,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaywallFooterAction({
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Text(
          label,
          style: const TextStyle(
            color: _AeroPalette.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildPaywallDot() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        '•',
        style: TextStyle(
          color: _AeroPalette.borderBright,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

// =============================================================================
// PAGE 1: HOME DASHBOARD (STRICTLY NON-SCROLLING, RESPONSIVE MOBILE + IPAD)
// =============================================================================

class _HomeDashboardPage extends StatelessWidget {
  const _HomeDashboardPage({
    super.key,
    required this.isPro,
    required this.isRestoring,
    required this.onOpenWebView,
    required this.onOpenDragLab,
    required this.onOpenIsaLab,
    required this.onOpenTurnLab,
    required this.onOpenLicenses,
    required this.onRestorePurchasesTap,
    required this.onPrivacyPolicyTap,
    required this.onTermsOfUseTap,
  });

  final bool isPro;
  final bool isRestoring;
  final VoidCallback onOpenWebView;
  final VoidCallback onOpenDragLab;
  final VoidCallback onOpenIsaLab;
  final VoidCallback onOpenTurnLab;
  final VoidCallback onOpenLicenses;
  final VoidCallback onRestorePurchasesTap;
  final Future Function()? onPrivacyPolicyTap;
  final Future Function()? onTermsOfUseTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double w = constraints.maxWidth;
        final double h = constraints.maxHeight;
        final bool isTablet = w >= 700;
        final bool isCompactHeight = h < 690;
        final double hPad = isTablet ? 28.0 : 18.0;
        final double vPad = isCompactHeight ? 10.0 : 16.0;
        final double gap = isCompactHeight ? 10.0 : 14.0;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header Bar
                  _buildHeader(isTablet: isTablet, compact: isCompactHeight),
                  SizedBox(height: gap),

                  // Primary Hero Card: 3D Aerodynamics WebView (PRO)
                  Expanded(
                    flex: isTablet ? 11 : 10,
                    child: _Hero3DCard(
                      isTablet: isTablet,
                      compact: isCompactHeight,
                      onTap: onOpenWebView,
                    ),
                  ),

                  SizedBox(height: gap),

                  // Section label for Offline Flight Physics Labs
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: _AeroPalette.emerald,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'OFFLINE FLIGHT PHYSICS LABS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _AeroPalette.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.3,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _AeroPalette.a(_AeroPalette.emerald, 0.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _AeroPalette.a(_AeroPalette.emerald, 0.35),
                          ),
                        ),
                        child: const Text(
                          '100% OFFLINE',
                          style: TextStyle(
                            color: _AeroPalette.emerald,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: isCompactHeight ? 8 : 11),

                  // The 3 Offline Labs (Total Drag Curve = FREE, ISA & Turn = PRO)
                  Expanded(
                    flex: isTablet ? 10 : 15,
                    child: isTablet
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _OfflineLabCard(
                                  title: 'Total Drag Curve',
                                  subtitle:
                                      'Parasite vs. Induced drag, L/D max & reversed command',
                                  tag: 'AERODYNAMICS',
                                  accent: _AeroPalette.cyan,
                                  icon: Icons.show_chart_rounded,
                                  isTablet: true,
                                  compact: isCompactHeight,
                                  onTap: onOpenDragLab,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: _OfflineLabCard(
                                  title: 'ISA & True Airspeed',
                                  subtitle:
                                      'ICAO atmosphere, density alt, Mach, EAS & ram rise',
                                  tag: 'ATMOSPHERE',
                                  accent: _AeroPalette.violet,
                                  icon: Icons.speed_rounded,
                                  isTablet: true,
                                  compact: isCompactHeight,
                                  onTap: onOpenIsaLab,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: _OfflineLabCard(
                                  title: 'Turn Radius & Rate',
                                  subtitle:
                                      'Animated turn trajectory, G-load, wind drift & stall',
                                  tag: 'MANEUVERING',
                                  accent: _AeroPalette.amber,
                                  icon: Icons.track_changes_rounded,
                                  isTablet: true,
                                  compact: isCompactHeight,
                                  onTap: onOpenTurnLab,
                                ),
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              Expanded(
                                child: _OfflineLabCard(
                                  title: 'Total Drag Curve Lab',
                                  subtitle:
                                      'Parasite & induced drag, L/D max, Vmd & power curve',
                                  tag: 'AERODYNAMICS',
                                  accent: _AeroPalette.cyan,
                                  icon: Icons.show_chart_rounded,
                                  isTablet: false,
                                  compact: isCompactHeight,
                                  onTap: onOpenDragLab,
                                ),
                              ),
                              SizedBox(height: isCompactHeight ? 8 : 10),
                              Expanded(
                                child: _OfflineLabCard(
                                  title: 'ISA & True Airspeed Lab',
                                  subtitle:
                                      'ICAO atmosphere, density altitude, EAS, TAS & Mach',
                                  tag: 'ATMOSPHERE',
                                  accent: _AeroPalette.violet,
                                  icon: Icons.speed_rounded,
                                  isTablet: false,
                                  compact: isCompactHeight,
                                  onTap: onOpenIsaLab,
                                ),
                              ),
                              SizedBox(height: isCompactHeight ? 8 : 10),
                              Expanded(
                                child: _OfflineLabCard(
                                  title: 'Turn Radius & Rate Visualizer',
                                  subtitle:
                                      'Live orbit track, wind drift, G-load & stall speed',
                                  tag: 'MANEUVERING',
                                  accent: _AeroPalette.amber,
                                  icon: Icons.track_changes_rounded,
                                  isTablet: false,
                                  compact: isCompactHeight,
                                  onTap: onOpenTurnLab,
                                ),
                              ),
                            ],
                          ),
                  ),

                  SizedBox(height: isCompactHeight ? 10 : 14),

                  // Bottom Smart Footer (Restore Purchase if free / Licenses if Pro | Privacy | Terms)
                  _buildFooter(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader({required bool isTablet, required bool compact}) {
    return Row(
      children: [
        Container(
          width: compact ? 38 : 44,
          height: compact ? 38 : 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0EA5E9), Color(0xFF2563EB)],
            ),
            boxShadow: [
              BoxShadow(
                color: _AeroPalette.a(_AeroPalette.cyan, 0.30),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Icon(
            Icons.flight_takeoff_rounded,
            color: Colors.white,
            size: compact ? 20 : 23,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'AeroLab 3D',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _AeroPalette.textPrimary,
                  fontSize: isTablet ? 22 : (compact ? 18 : 20),
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                'Flight Physics & Aerodynamics Suite',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _AeroPalette.textSecondary,
                  fontSize: isTablet ? 13 : 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _AeroPalette.a(_AeroPalette.surfaceElevated, 0.9),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _AeroPalette.border),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.science_rounded, size: 13, color: _AeroPalette.cyan),
              SizedBox(width: 5),
              Text(
                'ICAO ISA',
                style: TextStyle(
                  color: _AeroPalette.textPrimary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: _AeroPalette.a(_AeroPalette.surfaceSubtle, 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _AeroPalette.a(_AeroPalette.border, 0.65)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Flexible(
            child: isPro
                ? _FooterLinkButton(
                    label: 'Licenses',
                    icon: Icons.verified_user_outlined,
                    onTap: onOpenLicenses,
                  )
                : _FooterLinkButton(
                    label: isRestoring ? 'Restoring...' : 'Restore Purchase',
                    icon: Icons.restore_rounded,
                    onTap: isRestoring ? () {} : onRestorePurchasesTap,
                  ),
          ),
          Container(
            width: 1,
            height: 16,
            color: _AeroPalette.a(_AeroPalette.border, 0.9),
          ),
          Flexible(
            child: _FooterLinkButton(
              label: 'Privacy Policy',
              icon: Icons.lock_outline_rounded,
              onTap: () => onPrivacyPolicyTap?.call(),
            ),
          ),
          Container(
            width: 1,
            height: 16,
            color: _AeroPalette.a(_AeroPalette.border, 0.9),
          ),
          Flexible(
            child: _FooterLinkButton(
              label: 'Terms of Use',
              icon: Icons.description_outlined,
              onTap: () => onTermsOfUseTap?.call(),
            ),
          ),
        ],
      ),
    );
  }
}

class _FooterLinkButton extends StatelessWidget {
  const _FooterLinkButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: _AeroPalette.textSecondary),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  color: _AeroPalette.textSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hero3DCard extends StatelessWidget {
  const _Hero3DCard({
    required this.isTablet,
    required this.compact,
    required this.onTap,
  });

  final bool isTablet;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF172C4F),
                Color(0xFF10203D),
                Color(0xFF0C172B),
              ],
            ),
            border: Border.all(
              color: _AeroPalette.a(_AeroPalette.cyan, 0.42),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: _AeroPalette.a(_AeroPalette.cyan, 0.14),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _HeroAirflowBgPainter(),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(isTablet ? 24 : (compact ? 14 : 18)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: _AeroPalette.a(_AeroPalette.cyan, 0.16),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _AeroPalette.a(_AeroPalette.cyan, 0.45),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.view_in_ar_rounded,
                                    size: 13, color: _AeroPalette.cyan),
                                SizedBox(width: 5),
                                Text(
                                  'INTERACTIVE 3D SIMULATOR',
                                  style: TextStyle(
                                    color: _AeroPalette.cyan,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.9,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _AeroPalette.a(Colors.white, 0.06),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: _AeroPalette.a(Colors.white, 0.12),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.wifi_rounded,
                                    size: 12,
                                    color: _AeroPalette.textSecondary),
                                SizedBox(width: 4),
                                Text(
                                  'ONLINE 3D',
                                  style: TextStyle(
                                    color: _AeroPalette.textSecondary,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'C172S 3D Aerodynamics Lab',
                                style: TextStyle(
                                  color: _AeroPalette.textPrimary,
                                  fontSize: isTablet ? 28 : (compact ? 20 : 23),
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                            SizedBox(height: compact ? 3 : 6),
                            Text(
                              'Modify wing geometry, angle of attack, aspect ratio & mass in real-time 3D and inspect live lift, drag, stall speed and static margin.',
                              maxLines: compact ? 2 : 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _AeroPalette.textSecondary,
                                fontSize:
                                    isTablet ? 14 : (compact ? 11.5 : 12.5),
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: isTablet ? 18 : 14,
                              vertical: compact ? 8 : 10,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              gradient: const LinearGradient(
                                colors: [Color(0xFF0EA5E9), Color(0xFF2563EB)],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      _AeroPalette.a(_AeroPalette.cyan, 0.35),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Launch 3D Wind Tunnel',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: compact ? 12 : 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.arrow_forward_rounded,
                                    color: Colors.white, size: 16),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroAirflowBgPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint linePaint = Paint()
      ..color = _AeroPalette.a(_AeroPalette.cyan, 0.11)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (int i = 0; i < 6; i++) {
      final double yBase = size.height * (0.18 + i * 0.14);
      final Path path = Path()..moveTo(size.width * 0.42, yBase);
      path.cubicTo(
        size.width * 0.62,
        yBase - (i < 3 ? 22 : -14),
        size.width * 0.80,
        yBase + (i < 3 ? 12 : -10),
        size.width + 10,
        yBase - 6,
      );
      canvas.drawPath(path, linePaint);
    }

    final Paint wingPaint = Paint()
      ..color = _AeroPalette.a(_AeroPalette.cyan, 0.08)
      ..style = PaintingStyle.fill;
    final Path wing = Path()
      ..moveTo(size.width * 0.62, size.height * 0.56)
      ..quadraticBezierTo(size.width * 0.74, size.height * 0.36,
          size.width * 0.94, size.height * 0.54)
      ..quadraticBezierTo(size.width * 0.76, size.height * 0.61,
          size.width * 0.62, size.height * 0.56)
      ..close();
    canvas.drawPath(wing, wingPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _OfflineLabCard extends StatelessWidget {
  const _OfflineLabCard({
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.accent,
    required this.icon,
    required this.isTablet,
    required this.compact,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String tag;
  final Color accent;
  final IconData icon;
  final bool isTablet;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: EdgeInsets.symmetric(
            horizontal: isTablet ? 18 : 14,
            vertical: isTablet ? 16 : (compact ? 10 : 12),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                _AeroPalette.surfaceElevated,
                _AeroPalette.surface,
              ],
            ),
            border: Border.all(
              color: _AeroPalette.a(accent, 0.28),
              width: 1.0,
            ),
          ),
          child: isTablet
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _AeroPalette.a(accent, 0.14),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _AeroPalette.a(accent, 0.35),
                            ),
                          ),
                          child: Icon(icon, color: accent, size: 22),
                        ),
                        const Spacer(),
                        const Icon(Icons.arrow_forward_ios_rounded,
                            size: 14, color: _AeroPalette.textMuted),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tag,
                          style: TextStyle(
                            color: accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _AeroPalette.textPrimary,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _AeroPalette.textSecondary,
                            fontSize: 12.5,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : Row(
                  children: [
                    Container(
                      width: compact ? 40 : 46,
                      height: compact ? 40 : 46,
                      decoration: BoxDecoration(
                        color: _AeroPalette.a(accent, 0.14),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: _AeroPalette.a(accent, 0.35),
                        ),
                      ),
                      child: Icon(icon, color: accent, size: compact ? 20 : 23),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            tag,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: accent,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _AeroPalette.textPrimary,
                              fontSize: compact ? 14 : 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _AeroPalette.textSecondary,
                              fontSize: compact ? 11 : 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: _AeroPalette.textMuted,
                      size: 22,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

// =============================================================================
// SHARED TOP BANNER FOR SUB-PAGES (NO REFRESH BUTTON ON WEBVIEW)
// =============================================================================

class _SubPageBanner extends StatelessWidget {
  const _SubPageBanner({
    required this.title,
    required this.subtitle,
    required this.onBack,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _AeroPalette.a(_AeroPalette.bgTop, 0.92),
        border: Border(
          bottom: BorderSide(
            color: _AeroPalette.a(_AeroPalette.border, 0.8),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onBack,
              borderRadius: BorderRadius.circular(11),
              child: Ink(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _AeroPalette.surfaceElevated,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: _AeroPalette.border),
                ),
                child: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: _AeroPalette.textPrimary,
                  size: 17,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _AeroPalette.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _AeroPalette.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

// =============================================================================
// PAGE 2: PROTECTED 3D WEBVIEW (ZOOM DISABLED, ZERO URL LEAK, NO REFRESH BTN)
// =============================================================================

class _AeroWebViewPage extends StatefulWidget {
  const _AeroWebViewPage({
    super.key,
    required this.initialUrl,
    required this.onBack,
  });

  final String? initialUrl;
  final VoidCallback onBack;

  @override
  State<_AeroWebViewPage> createState() => _AeroWebViewPageState();
}

class _AeroWebViewPageState extends State<_AeroWebViewPage> {
  WebViewController? _controller;
  bool _isLoading = true;
  bool _hasConnectionError = false;
  int _progress = 0;
  String? _allowedHost;

  @override
  void initState() {
    super.initState();
    _initProtectedWebView();
  }

  void _initProtectedWebView() {
    if (kIsWeb) {
      setState(() {
        _isLoading = false;
      });
      return;
    }

    final String rawUrl = (widget.initialUrl ?? '').trim();
    final Uri? parsedUri = rawUrl.isNotEmpty ? Uri.tryParse(rawUrl) : null;
    if (parsedUri == null || !parsedUri.hasScheme || parsedUri.host.isEmpty) {
      setState(() {
        _isLoading = false;
        _hasConnectionError = true;
      });
      return;
    }

    _allowedHost = parsedUri.host;

    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    final WebViewController controller =
        WebViewController.fromPlatformCreationParams(params);

    controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..enableZoom(false)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            if (!mounted) return;
            setState(() {
              _progress = progress;
            });
          },
          onPageStarted: (String _) {
            if (!mounted) return;
            setState(() {
              _isLoading = true;
            });
          },
          onPageFinished: (String _) async {
            if (!mounted) return;
            try {
              await controller.enableZoom(false);
              await controller.runJavaScript('''
                (function() {
                  var meta = document.querySelector('meta[name="viewport"]');
                  if (!meta) {
                    meta = document.createElement('meta');
                    meta.name = 'viewport';
                    document.head.appendChild(meta);
                  }
                  meta.content = 'width=device-width, initial-scale=1.0, maximum-scale=1.0, minimum-scale=1.0, user-scalable=no';
                  document.addEventListener('gesturestart', function(e) { e.preventDefault(); }, { passive: false });
                  document.addEventListener('gesturechange', function(e) { e.preventDefault(); }, { passive: false });
                  document.addEventListener('gestureend', function(e) { e.preventDefault(); }, { passive: false });
                })();
              ''');
            } catch (_) {}
            if (!mounted) return;
            if (!_hasConnectionError) {
              setState(() {
                _isLoading = false;
              });
            }
          },
          onNavigationRequest: (NavigationRequest request) {
            if (!request.isMainFrame) {
              return NavigationDecision.navigate;
            }
            final Uri? target = Uri.tryParse(request.url);
            if (target == null ||
                request.url == 'about:blank' ||
                target.host == _allowedHost) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
          onWebResourceError: (WebResourceError error) {
            final bool mainFrameFailure = error.isForMainFrame ?? true;
            if (mainFrameFailure && mounted) {
              setState(() {
                _hasConnectionError = true;
                _isLoading = false;
              });
            }
          },
        ),
      );

    _controller = controller;
    controller.loadRequest(parsedUri).then((_) {
      controller.enableZoom(false);
    }).catchError((_) {
      if (mounted) {
        setState(() {
          _hasConnectionError = true;
          _isLoading = false;
        });
      }
    });
  }

  void _retryConnection() {
    if (kIsWeb) return;
    final String rawUrl = (widget.initialUrl ?? '').trim();
    final Uri? parsedUri = rawUrl.isNotEmpty ? Uri.tryParse(rawUrl) : null;
    if (parsedUri == null || _controller == null) return;

    setState(() {
      _hasConnectionError = false;
      _isLoading = true;
      _progress = 0;
    });

    _controller!.loadRequest(parsedUri).then((_) {
      _controller!.enableZoom(false);
    }).catchError((_) {
      if (mounted) {
        setState(() {
          _hasConnectionError = true;
          _isLoading = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SubPageBanner(
          title: '3D Aerodynamics Lab',
          subtitle: 'Interactive C172S Wind Tunnel',
          onBack: widget.onBack,
        ),
        Expanded(
          child: _buildBody(),
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (kIsWeb) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _AeroPalette.surfaceElevated,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _AeroPalette.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: _AeroPalette.a(_AeroPalette.cyan, 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _AeroPalette.a(_AeroPalette.cyan, 0.4),
                    ),
                  ),
                  child: const Icon(
                    Icons.devices_rounded,
                    color: _AeroPalette.cyan,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  '3D WebView Preview Mode',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _AeroPalette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'The interactive 3D engine renders natively on iOS and Android devices. Use the back button to explore all offline flight physics laboratories in Test Mode.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _AeroPalette.textSecondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: widget.onBack,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _AeroPalette.cyan,
                    foregroundColor: const Color(0xFF04111D),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text(
                    'Back to Dashboard',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_hasConnectionError || _controller == null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              color: _AeroPalette.surfaceElevated,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: _AeroPalette.a(_AeroPalette.amber, 0.35),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: _AeroPalette.a(_AeroPalette.amber, 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _AeroPalette.a(_AeroPalette.amber, 0.4),
                    ),
                  ),
                  child: const Icon(
                    Icons.wifi_off_rounded,
                    color: _AeroPalette.amber,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Internet Connection Required',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _AeroPalette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'The 3D Aerodynamics simulator requires an active internet connection to load. Please check your Wi-Fi or cellular data, or continue using the offline flight physics labs.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _AeroPalette.textSecondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: widget.onBack,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _AeroPalette.textPrimary,
                          side: const BorderSide(color: _AeroPalette.border),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Offline Labs',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _retryConnection,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _AeroPalette.cyan,
                          foregroundColor: const Color(0xFF04111D),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Try Again',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Stack(
      children: [
        WebViewWidget(controller: _controller!),
        if (_isLoading)
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: _AeroPalette.pageGradient,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: CircularProgressIndicator(
                        value: _progress > 5 && _progress < 100
                            ? _progress / 100.0
                            : null,
                        strokeWidth: 3.2,
                        color: _AeroPalette.cyan,
                        backgroundColor: _AeroPalette.surfaceElevated,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Initializing 3D Aerodynamics Engine...',
                      style: TextStyle(
                        color: _AeroPalette.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _progress > 0 ? '$_progress%' : 'Connecting...',
                      style: const TextStyle(
                        color: _AeroPalette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// =============================================================================
// PAGE 3: TOTAL DRAG CURVE & POWER REQUIRED LAB (100% OFFLINE — FREE TOOL)
// =============================================================================

class _AircraftAeroPreset {
  const _AircraftAeroPreset({
    required this.name,
    required this.shortName,
    required this.massKg,
    required this.wingAreaM2,
    required this.aspectRatio,
    required this.oswaldE,
    required this.cd0Clean,
    required this.clMaxClean,
    required this.maxSpeedKt,
    required this.defaultAltFt,
  });

  final String name;
  final String shortName;
  final double massKg;
  final double wingAreaM2;
  final double aspectRatio;
  final double oswaldE;
  final double cd0Clean;
  final double clMaxClean;
  final double maxSpeedKt;
  final double defaultAltFt;
}

class _TotalDragLabPage extends StatefulWidget {
  const _TotalDragLabPage({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  State<_TotalDragLabPage> createState() => _TotalDragLabPageState();
}

class _TotalDragLabPageState extends State<_TotalDragLabPage> {
  static const List<_AircraftAeroPreset> _presets = [
    _AircraftAeroPreset(
      name: 'Light Trainer (C172 Class)',
      shortName: 'C172 Class',
      massKg: 1111,
      wingAreaM2: 16.2,
      aspectRatio: 7.32,
      oswaldE: 0.78,
      cd0Clean: 0.032,
      clMaxClean: 1.55,
      maxSpeedKt: 165,
      defaultAltFt: 4000,
    ),
    _AircraftAeroPreset(
      name: 'Twin Turboprop',
      shortName: 'Turboprop',
      massKg: 6800,
      wingAreaM2: 28.2,
      aspectRatio: 9.8,
      oswaldE: 0.80,
      cd0Clean: 0.025,
      clMaxClean: 1.65,
      maxSpeedKt: 310,
      defaultAltFt: 18000,
    ),
    _AircraftAeroPreset(
      name: 'Medium Airliner (A320 Class)',
      shortName: 'Jet Airliner',
      massKg: 64000,
      wingAreaM2: 122.6,
      aspectRatio: 9.5,
      oswaldE: 0.82,
      cd0Clean: 0.021,
      clMaxClean: 1.50,
      maxSpeedKt: 490,
      defaultAltFt: 32000,
    ),
    _AircraftAeroPreset(
      name: 'Performance Glider',
      shortName: 'Glider',
      massKg: 500,
      wingAreaM2: 10.5,
      aspectRatio: 23.0,
      oswaldE: 0.92,
      cd0Clean: 0.011,
      clMaxClean: 1.45,
      maxSpeedKt: 145,
      defaultAltFt: 5000,
    ),
  ];

  int _presetIndex = 0;
  int _configIndex = 0;
  bool _showPowerMode = false;
  double _altitudeFt = 4000;
  double _weightPercent = 100.0;
  double _selectedTasKt = 75.0;

  _AircraftAeroPreset get _preset => _presets[_presetIndex];

  double get _cd0 {
    final double base = _preset.cd0Clean;
    if (_configIndex == 1) return base + 0.018;
    if (_configIndex == 2) return base + 0.055;
    return base;
  }

  double get _clMax {
    final double base = _preset.clMaxClean;
    if (_configIndex == 1) return base + 0.35;
    if (_configIndex == 2) return base + 0.70;
    return base;
  }

  double get _effectiveOswald {
    if (_configIndex == 2) return _preset.oswaldE * 0.90;
    if (_configIndex == 1) return _preset.oswaldE * 0.95;
    return _preset.oswaldE;
  }

  void _selectPreset(int index) {
    final _AircraftAeroPreset p = _presets[index];
    final double rho = _AeroPhysics.isaDensity(p.defaultAltFt);
    final double wN = p.massKg * _AeroPhysics.g0;
    final double k = 1.0 / (math.pi * p.oswaldE * p.aspectRatio);
    final double vMdMs = math.sqrt((2.0 * wN) / (rho * p.wingAreaM2)) *
        math.pow(k / p.cd0Clean, 0.25).toDouble();
    final double vMdKt = vMdMs / _AeroPhysics.ktToMs;

    setState(() {
      _presetIndex = index;
      _configIndex = 0;
      _altitudeFt = p.defaultAltFt;
      _weightPercent = 100.0;
      _selectedTasKt = vMdKt.clamp(35.0, p.maxSpeedKt);
    });
  }

  @override
  Widget build(BuildContext context) {
    final double rho = _AeroPhysics.isaDensity(_altitudeFt);
    final double sigma = rho / _AeroPhysics.rho0;
    final double massKg = _preset.massKg * (_weightPercent / 100.0);
    final double weightN = massKg * _AeroPhysics.g0;
    final double s = _preset.wingAreaM2;
    final double k = 1.0 / (math.pi * _effectiveOswald * _preset.aspectRatio);

    final double vStallMs = math.sqrt((2.0 * weightN) / (rho * s * _clMax));
    final double vMdMs = math.sqrt((2.0 * weightN) / (rho * s)) *
        math.pow(k / _cd0, 0.25).toDouble();
    final double vMpMs = vMdMs / math.pow(3.0, 0.25).toDouble();

    final double vStallKt = vStallMs / _AeroPhysics.ktToMs;
    final double vMdKt = vMdMs / _AeroPhysics.ktToMs;
    final double vMpKt = vMpMs / _AeroPhysics.ktToMs;
    final double ldMax = 1.0 / (2.0 * math.sqrt(_cd0 * k));

    final double minChartKt = math.max(20.0, vStallKt * 0.82);
    final double maxChartKt = math.max(_preset.maxSpeedKt, vMdKt * 1.9);
    final double activeTasKt = _selectedTasKt.clamp(minChartKt, maxChartKt);
    final double vMs = activeTasKt * _AeroPhysics.ktToMs;

    final double q = 0.5 * rho * vMs * vMs;
    final double cl = weightN / (q * s);
    final double cdP = _cd0;
    final double cdI = k * cl * cl;
    final double dragPN = q * s * cdP;
    final double dragIN = q * s * cdI;
    final double dragTotalN = dragPN + dragIN;
    final double powerTotalKw = (dragTotalN * vMs) / 1000.0;
    final double powerHp = powerTotalKw * 1.341022;
    final double currentLd = weightN / dragTotalN;
    final double iasEqKt = activeTasKt * math.sqrt(sigma);

    final String dragDisplay = dragTotalN >= 10000.0
        ? '${(dragTotalN / 1000.0).toStringAsFixed(2)} kN'
        : '${dragTotalN.toStringAsFixed(0)} N';

    final bool isStalled = activeTasKt <= vStallKt;
    final bool isBackSide = !isStalled && activeTasKt < vMdKt;

    return Column(
      children: [
        _SubPageBanner(
          title: 'Total Drag Curve Lab',
          subtitle: 'Parasite vs. Induced Drag & Reversed Command',
          onBack: widget.onBack,
          trailing: _ModePillToggle(
            leftLabel: 'Drag',
            rightLabel: 'Power',
            isRight: _showPowerMode,
            onToggle: (v) => setState(() => _showPowerMode = v),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth >= 820;

              final Widget chartPanel = _LabCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _showPowerMode
                                    ? 'Power Required vs. Airspeed (kW)'
                                    : 'Aerodynamic Drag vs. Airspeed (N)',
                                style: const TextStyle(
                                  color: _AeroPalette.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Touch or drag across the curve to inspect flight regimes',
                                style: TextStyle(
                                  color: _AeroPalette.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _RegimeStatusBadge(
                          isStalled: isStalled,
                          isBackSide: isBackSide,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: isWide ? 310 : 235,
                      width: double.infinity,
                      child: LayoutBuilder(
                        builder: (ctx, box) {
                          void updateFromDx(double dx) {
                            const double leftPad = 46.0;
                            const double rightPad = 14.0;
                            final double plotW =
                                (box.maxWidth - leftPad - rightPad)
                                    .clamp(1.0, 4000.0);
                            final double norm =
                                ((dx - leftPad) / plotW).clamp(0.0, 1.0);
                            setState(() {
                              _selectedTasKt =
                                  minChartKt + norm * (maxChartKt - minChartKt);
                            });
                          }

                          return GestureDetector(
                            onTapDown: (d) => updateFromDx(d.localPosition.dx),
                            onHorizontalDragUpdate: (d) =>
                                updateFromDx(d.localPosition.dx),
                            child: CustomPaint(
                              painter: _DragCurvePainter(
                                rho: rho,
                                weightN: weightN,
                                wingAreaM2: s,
                                cd0: _cd0,
                                kFactor: k,
                                minKt: minChartKt,
                                maxKt: maxChartKt,
                                vStallKt: vStallKt,
                                vMpKt: vMpKt,
                                vMdKt: vMdKt,
                                activeKt: activeTasKt,
                                showPower: _showPowerMode,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        _LegendDot(
                            color: _AeroPalette.cyan,
                            label:
                                _showPowerMode ? 'Total Power' : 'Total Drag'),
                        _LegendDot(
                            color: _AeroPalette.amber,
                            label: _showPowerMode
                                ? 'Parasite Power'
                                : 'Parasite Drag (∝ V²)'),
                        _LegendDot(
                            color: _AeroPalette.violet,
                            label: _showPowerMode
                                ? 'Induced Power'
                                : 'Induced Drag (∝ 1/V²)'),
                        const _LegendDot(
                            color: _AeroPalette.coral,
                            label: 'Reversed Command (< Vmd)'),
                      ],
                    ),
                  ],
                ),
              );

              final Widget telemetryGrid = _ResponsiveMetricGrid(
                items: [
                  _MetricTileData(
                    label: 'AIRSPEED (TAS / IAS)',
                    value: '${activeTasKt.toStringAsFixed(0)} kt',
                    sub: 'IAS eq: ${iasEqKt.toStringAsFixed(0)} kt',
                    accent: _AeroPalette.cyan,
                  ),
                  _MetricTileData(
                    label: _showPowerMode ? 'POWER REQUIRED' : 'TOTAL DRAG',
                    value: _showPowerMode
                        ? '${powerTotalKw.toStringAsFixed(1)} kW'
                        : dragDisplay,
                    sub: _showPowerMode
                        ? '${powerHp.toStringAsFixed(0)} HP'
                        : '${(dragTotalN * 0.224809).toStringAsFixed(0)} lbf',
                    accent: _AeroPalette.textPrimary,
                  ),
                  _MetricTileData(
                    label: 'CURRENT L/D RATIO',
                    value: '${currentLd.toStringAsFixed(1)} : 1',
                    sub: 'Max L/D: ${ldMax.toStringAsFixed(1)} : 1',
                    accent: _AeroPalette.emerald,
                  ),
                  _MetricTileData(
                    label: 'MIN DRAG SPEED (Vmd)',
                    value: '${vMdKt.toStringAsFixed(0)} kt',
                    sub:
                        'Vmp: ${vMpKt.toStringAsFixed(0)} kt • Vs: ${vStallKt.toStringAsFixed(0)} kt',
                    accent: _AeroPalette.amber,
                  ),
                  _MetricTileData(
                    label: 'PARASITE / INDUCED',
                    value:
                        '${((dragPN / dragTotalN) * 100).toStringAsFixed(0)}% / ${((dragIN / dragTotalN) * 100).toStringAsFixed(0)}%',
                    sub: 'Dp = Di exactly at Vmd',
                    accent: _AeroPalette.violet,
                  ),
                  _MetricTileData(
                    label: 'COEFFICIENTS (CL / CD)',
                    value: cl.toStringAsFixed(2),
                    sub:
                        'CD: ${(cdP + cdI).toStringAsFixed(4)} • AR ${_preset.aspectRatio}',
                    accent: _AeroPalette.blue,
                  ),
                ],
              );

              final Widget controlsPanel = _LabCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'AIRCRAFT PROFILE',
                      style: TextStyle(
                        color: _AeroPalette.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(_presets.length, (i) {
                        final bool selected = i == _presetIndex;
                        return _ChoicePill(
                          label: _presets[i].shortName,
                          selected: selected,
                          accent: _AeroPalette.cyan,
                          onTap: () => _selectPreset(i),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'CONFIGURATION (FLAPS & GEAR)',
                      style: TextStyle(
                        color: _AeroPalette.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _ChoicePill(
                            label: 'Clean',
                            selected: _configIndex == 0,
                            accent: _AeroPalette.emerald,
                            onTap: () => setState(() => _configIndex = 0),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ChoicePill(
                            label: 'Approach',
                            selected: _configIndex == 1,
                            accent: _AeroPalette.amber,
                            onTap: () => setState(() => _configIndex = 1),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ChoicePill(
                            label: 'Landing',
                            selected: _configIndex == 2,
                            accent: _AeroPalette.coral,
                            onTap: () => setState(() => _configIndex = 2),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _LabeledSlider(
                      label: 'True Airspeed (TAS)',
                      valueText: '${activeTasKt.toStringAsFixed(0)} kt',
                      value: activeTasKt,
                      min: minChartKt,
                      max: maxChartKt,
                      accent: _AeroPalette.cyan,
                      onChanged: (v) => setState(() => _selectedTasKt = v),
                    ),
                    _LabeledSlider(
                      label: 'Pressure Altitude (ISA)',
                      valueText: '${_altitudeFt.toStringAsFixed(0)} ft',
                      value: _altitudeFt,
                      min: 0,
                      max: 41000,
                      accent: _AeroPalette.violet,
                      onChanged: (v) => setState(() => _altitudeFt = v),
                    ),
                    _LabeledSlider(
                      label: 'Aircraft Weight',
                      valueText:
                          '${massKg.toStringAsFixed(0)} kg (${_weightPercent.toStringAsFixed(0)}%)',
                      value: _weightPercent,
                      min: 70,
                      max: 115,
                      accent: _AeroPalette.amber,
                      onChanged: (v) => setState(() => _weightPercent = v),
                    ),
                  ],
                ),
              );

              const Widget formulasCard = _FormulaReferenceCard(
                title: 'Aerodynamic Governing Equations',
                formulas: [
                  'Total Drag:  D = Dp + Di = ½ρV²S·CD₀ + (2k·W²) / (ρV²S)',
                  'Induced Drag Factor:  k = 1 / (π · e · AR)',
                  'Minimum Drag Speed (Best L/D):  Vmd = √(2W / ρS) · (k / CD₀)^¼',
                  'Minimum Power Speed:  Vmp = Vmd / 3^¼ ≈ 0.76 · Vmd',
                  'Maximum Lift-to-Drag:  (L/D)max = 1 / (2 · √(CD₀ · k))',
                ],
              );

              if (isWide) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 12,
                            child: Column(
                              children: [
                                chartPanel,
                                const SizedBox(height: 14),
                                telemetryGrid,
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 9,
                            child: Column(
                              children: [
                                controlsPanel,
                                const SizedBox(height: 14),
                                formulasCard,
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: Column(
                  children: [
                    chartPanel,
                    const SizedBox(height: 12),
                    telemetryGrid,
                    const SizedBox(height: 12),
                    controlsPanel,
                    const SizedBox(height: 12),
                    formulasCard,
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _RegimeStatusBadge extends StatelessWidget {
  const _RegimeStatusBadge({
    required this.isStalled,
    required this.isBackSide,
  });

  final bool isStalled;
  final bool isBackSide;

  @override
  Widget build(BuildContext context) {
    final Color color = isStalled
        ? _AeroPalette.coral
        : (isBackSide ? _AeroPalette.amber : _AeroPalette.emerald);
    final String text =
        isStalled ? 'STALL (< Vs)' : (isBackSide ? 'BACK SIDE' : 'FRONT SIDE');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: _AeroPalette.a(color, 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _AeroPalette.a(color, 0.45)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _DragCurvePainter extends CustomPainter {
  const _DragCurvePainter({
    required this.rho,
    required this.weightN,
    required this.wingAreaM2,
    required this.cd0,
    required this.kFactor,
    required this.minKt,
    required this.maxKt,
    required this.vStallKt,
    required this.vMpKt,
    required this.vMdKt,
    required this.activeKt,
    required this.showPower,
  });

  final double rho;
  final double weightN;
  final double wingAreaM2;
  final double cd0;
  final double kFactor;
  final double minKt;
  final double maxKt;
  final double vStallKt;
  final double vMpKt;
  final double vMdKt;
  final double activeKt;
  final bool showPower;

  double _metricAt(double kt, {required int type}) {
    final double v = kt * _AeroPhysics.ktToMs;
    final double q = 0.5 * rho * v * v;
    final double cl = weightN / (q * wingAreaM2);
    final double dp = q * wingAreaM2 * cd0;
    final double di = q * wingAreaM2 * kFactor * cl * cl;
    double val = type == 1 ? dp : (type == 2 ? di : dp + di);
    if (showPower) {
      val = (val * v) / 1000.0;
    }
    return val;
  }

  @override
  void paint(Canvas canvas, Size size) {
    const double leftPad = 46.0;
    const double rightPad = 14.0;
    const double topPad = 16.0;
    const double bottomPad = 26.0;

    final Rect plot = Rect.fromLTRB(
      leftPad,
      topPad,
      size.width - rightPad,
      size.height - bottomPad,
    );

    if (plot.width <= 10 || plot.height <= 10) return;

    final double refSpeed = showPower ? vMpKt : vMdKt;
    final double refMinVal = _metricAt(refSpeed, type: 0);
    final double maxEndVal = _metricAt(maxKt, type: 0);
    final double yMax = math.max(refMinVal * 2.8, maxEndVal * 1.15);

    double xOf(double kt) {
      final double t = ((kt - minKt) / (maxKt - minKt)).clamp(0.0, 1.0);
      return plot.left + t * plot.width;
    }

    double yOf(double val) {
      final double t = (val / yMax).clamp(0.0, 1.0);
      return plot.bottom - t * plot.height;
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(plot, const Radius.circular(10)),
      Paint()..color = _AeroPalette.surfaceSubtle,
    );

    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(plot, const Radius.circular(10)));

    final double xStall = xOf(vStallKt);
    canvas.drawRect(
      Rect.fromLTRB(plot.left, plot.top, xStall, plot.bottom),
      Paint()..color = _AeroPalette.a(_AeroPalette.coral, 0.14),
    );

    final double xMd = xOf(vMdKt);
    canvas.drawRect(
      Rect.fromLTRB(xStall, plot.top, xMd, plot.bottom),
      Paint()..color = _AeroPalette.a(_AeroPalette.amber, 0.07),
    );

    final Paint gridPaint = Paint()
      ..color = _AeroPalette.a(_AeroPalette.border, 0.55)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 4; i++) {
      final double y = plot.bottom - (plot.height * i / 4.0);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
    }

    void drawRefLine(double kt, Color color) {
      final double x = xOf(kt);
      final Paint p = Paint()
        ..color = _AeroPalette.a(color, 0.48)
        ..strokeWidth = 1.0;
      double curY = plot.top;
      while (curY < plot.bottom) {
        canvas.drawLine(
          Offset(x, curY),
          Offset(x, math.min(curY + 4, plot.bottom)),
          p,
        );
        curY += 8;
      }
    }

    drawRefLine(vStallKt, _AeroPalette.coral);
    drawRefLine(vMpKt, _AeroPalette.violet);
    drawRefLine(vMdKt, _AeroPalette.emerald);

    const int steps = 90;
    final Path totalPath = Path();
    final Path parasitePath = Path();
    final Path inducedPath = Path();
    final Path fillPath = Path();

    for (int i = 0; i <= steps; i++) {
      final double kt = minKt + (maxKt - minKt) * (i / steps);
      final double x = xOf(kt);
      final double yTot = yOf(_metricAt(kt, type: 0));
      final double yPar = yOf(_metricAt(kt, type: 1));
      final double yInd = yOf(_metricAt(kt, type: 2));

      if (i == 0) {
        totalPath.moveTo(x, yTot);
        parasitePath.moveTo(x, yPar);
        inducedPath.moveTo(x, yInd);
        fillPath.moveTo(x, plot.bottom);
        fillPath.lineTo(x, yTot);
      } else {
        totalPath.lineTo(x, yTot);
        parasitePath.lineTo(x, yPar);
        inducedPath.lineTo(x, yInd);
        fillPath.lineTo(x, yTot);
      }
      if (i == steps) {
        fillPath.lineTo(x, plot.bottom);
        fillPath.close();
      }
    }

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _AeroPalette.a(_AeroPalette.cyan, 0.22),
            _AeroPalette.a(_AeroPalette.cyan, 0.01),
          ],
        ).createShader(plot),
    );

    canvas.drawPath(
      parasitePath,
      Paint()
        ..color = _AeroPalette.a(_AeroPalette.amber, 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawPath(
      inducedPath,
      Paint()
        ..color = _AeroPalette.a(_AeroPalette.violet, 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    canvas.drawPath(
      totalPath,
      Paint()
        ..color = _AeroPalette.cyan
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round,
    );

    final double yMd = yOf(_metricAt(vMdKt, type: 0));
    canvas.drawCircle(
      Offset(xMd, yMd),
      4.5,
      Paint()..color = _AeroPalette.emerald,
    );

    final double xAct = xOf(activeKt);
    final double yAct = yOf(_metricAt(activeKt, type: 0));
    canvas.drawLine(
      Offset(xAct, plot.top),
      Offset(xAct, plot.bottom),
      Paint()
        ..color = _AeroPalette.a(Colors.white, 0.55)
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(
      Offset(xAct, yAct),
      9,
      Paint()..color = _AeroPalette.a(_AeroPalette.cyan, 0.28),
    );
    canvas.drawCircle(
      Offset(xAct, yAct),
      5,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      Offset(xAct, yAct),
      3,
      Paint()..color = _AeroPalette.cyan,
    );

    canvas.restore();

    canvas.drawRRect(
      RRect.fromRectAndRadius(plot, const Radius.circular(10)),
      Paint()
        ..color = _AeroPalette.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    for (int i = 0; i <= 4; i++) {
      final double val = yMax * i / 4.0;
      final double y = plot.bottom - (plot.height * i / 4.0);
      final String label = showPower
          ? (val >= 1000
              ? '${(val / 1000).toStringAsFixed(1)}M'
              : val.toStringAsFixed(0))
          : (val >= 1000
              ? '${(val / 1000).toStringAsFixed(1)}k'
              : val.toStringAsFixed(0));
      _paintText(
        canvas,
        label,
        Offset(leftPad - 6, y - 6),
        alignRight: true,
        color: _AeroPalette.textMuted,
        fontSize: 9.5,
      );
    }

    for (int i = 0; i <= 4; i++) {
      final double kt = minKt + (maxKt - minKt) * i / 4.0;
      final double x = plot.left + (plot.width * i / 4.0);
      _paintText(
        canvas,
        '${kt.toStringAsFixed(0)}kt',
        Offset(x, plot.bottom + 6),
        centerX: true,
        color: _AeroPalette.textMuted,
        fontSize: 9.5,
      );
    }

    _paintText(
      canvas,
      'Vs',
      Offset(xStall, plot.top - 13),
      centerX: true,
      color: _AeroPalette.coral,
      fontSize: 9.5,
      bold: true,
    );
    _paintText(
      canvas,
      'Vmd',
      Offset(xMd, plot.top - 13),
      centerX: true,
      color: _AeroPalette.emerald,
      fontSize: 9.5,
      bold: true,
    );
  }

  @override
  bool shouldRepaint(covariant _DragCurvePainter oldDelegate) => true;
}

// =============================================================================
// PAGE 4: ISA & TRUE AIRSPEED LAB (ICAO DOC 7488 + COMPRESSIBLE FLOW)
// =============================================================================

class _IsaTasLabPage extends StatefulWidget {
  const _IsaTasLabPage({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  State<_IsaTasLabPage> createState() => _IsaTasLabPageState();
}

class _IsaTasLabPageState extends State<_IsaTasLabPage> {
  double _indicatedAltFt = 10000;
  double _qnhHpa = 1013.25;
  double _oatC = 5.0;
  double _casKt = 140.0;
  bool _useInHg = false;

  void _snapToIsa() {
    final double paFt =
        _AeroPhysics.pressureAltitudeFt(_indicatedAltFt, _qnhHpa);
    final double isaC = _AeroPhysics.isaTempK(paFt) - 273.15;
    setState(() {
      _oatC = isaC.clamp(-75.0, 55.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final _IsaComputation res = _AeroPhysics.computeIsaAndAirspeed(
      indicatedAltFt: _indicatedAltFt,
      qnhHpa: _qnhHpa,
      oatC: _oatC,
      casKt: _casKt,
    );

    final String qnhDisplay = _useInHg
        ? '${(_qnhHpa * 0.02952998).toStringAsFixed(2)} inHg'
        : '${_qnhHpa.toStringAsFixed(1)} hPa';

    final String isaDevStr =
        'ISA ${res.isaDevC >= 0 ? '+' : ''}${res.isaDevC.toStringAsFixed(1)}°C';

    return Column(
      children: [
        _SubPageBanner(
          title: 'ISA & True Airspeed Lab',
          subtitle: 'ICAO Doc 7488 Atmosphere & Compressible Airspeed',
          onBack: widget.onBack,
          trailing: _ModePillToggle(
            leftLabel: 'hPa',
            rightLabel: 'inHg',
            isRight: _useInHg,
            onToggle: (v) => setState(() => _useInHg = v),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth >= 820;

              final Widget speedChainCard = _LabCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Airspeed Conversion Chain',
                            style: TextStyle(
                              color: _AeroPalette.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: _AeroPalette.a(
                                res.isaDevC > 0
                                    ? _AeroPalette.amber
                                    : _AeroPalette.cyan,
                                0.14),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _AeroPalette.a(
                                  res.isaDevC > 0
                                      ? _AeroPalette.amber
                                      : _AeroPalette.cyan,
                                  0.4),
                            ),
                          ),
                          child: Text(
                            isaDevStr,
                            style: TextStyle(
                              color: res.isaDevC > 0
                                  ? _AeroPalette.amber
                                  : _AeroPalette.cyan,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _AirspeedStageBox(
                            tag: 'CAS / IAS',
                            value: _casKt.toStringAsFixed(0),
                            unit: 'kt',
                            color: _AeroPalette.textPrimary,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(Icons.arrow_forward_rounded,
                              size: 16, color: _AeroPalette.textMuted),
                        ),
                        Expanded(
                          child: _AirspeedStageBox(
                            tag: 'EAS',
                            value: res.easKt.toStringAsFixed(1),
                            unit: 'kt',
                            color: _AeroPalette.violet,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(Icons.arrow_forward_rounded,
                              size: 16, color: _AeroPalette.textMuted),
                        ),
                        Expanded(
                          child: _AirspeedStageBox(
                            tag: 'TAS',
                            value: res.tasKt.toStringAsFixed(1),
                            unit: 'kt',
                            color: _AeroPalette.cyan,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(Icons.arrow_forward_rounded,
                              size: 16, color: _AeroPalette.textMuted),
                        ),
                        Expanded(
                          child: _AirspeedStageBox(
                            tag: 'MACH',
                            value: 'M ${res.mach.toStringAsFixed(2)}',
                            unit: res.mach >= 1.0 ? 'SUP' : 'SUB',
                            color: res.mach >= 0.85
                                ? _AeroPalette.amber
                                : _AeroPalette.emerald,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'ICAO Standard Atmosphere Profile (Tropopause at 36,089 ft)',
                      style: TextStyle(
                        color: _AeroPalette.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: isWide ? 245 : 195,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _IsaProfilePainter(
                          pressureAltFt: res.pressureAltFt,
                          oatC: _oatC,
                          isaTempC: res.isaTempC,
                          densityAltFt: res.densityAltFt,
                        ),
                      ),
                    ),
                  ],
                ),
              );

              final Widget telemetryGrid = _ResponsiveMetricGrid(
                items: [
                  _MetricTileData(
                    label: 'PRESSURE ALTITUDE',
                    value: '${res.pressureAltFt.toStringAsFixed(0)} ft',
                    sub:
                        'Static P: ${res.staticPressureHpa.toStringAsFixed(1)} hPa',
                    accent: _AeroPalette.blue,
                  ),
                  _MetricTileData(
                    label: 'DENSITY ALTITUDE',
                    value: '${res.densityAltFt.toStringAsFixed(0)} ft',
                    sub:
                        'Air Density σ: ${(res.densityRatioSigma * 100).toStringAsFixed(1)}%',
                    accent: res.densityAltFt > res.pressureAltFt + 1500
                        ? _AeroPalette.amber
                        : _AeroPalette.emerald,
                  ),
                  _MetricTileData(
                    label: 'LOCAL SPEED OF SOUND',
                    value: '${res.lssKt.toStringAsFixed(1)} kt',
                    sub: 'a = 38.97 · √T(K)',
                    accent: _AeroPalette.cyan,
                  ),
                  _MetricTileData(
                    label: 'TOTAL AIR TEMP (TAT)',
                    value: '${res.tatC.toStringAsFixed(1)}°C',
                    sub: 'Ram Rise: +${res.ramRiseC.toStringAsFixed(1)}°C',
                    accent: _AeroPalette.coral,
                  ),
                  _MetricTileData(
                    label: 'COMPRESSIBILITY ΔVc',
                    value: '${res.compCorrectionKt.toStringAsFixed(1)} kt',
                    sub: 'EAS − CAS correction',
                    accent: _AeroPalette.violet,
                  ),
                  _MetricTileData(
                    label: 'AIR DENSITY (ρ)',
                    value: res.densityKgM3.toStringAsFixed(3),
                    sub:
                        'kg/m³ • q: ${res.dynamicPressureHpa.toStringAsFixed(1)} hPa',
                    accent: _AeroPalette.textPrimary,
                  ),
                ],
              );

              final Widget controlsPanel = _LabCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'FLIGHT CONDITIONS',
                            style: TextStyle(
                              color: _AeroPalette.textMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: _snapToIsa,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: _AeroPalette.a(_AeroPalette.cyan, 0.14),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _AeroPalette.a(_AeroPalette.cyan, 0.4),
                              ),
                            ),
                            child: const Text(
                              'Set Standard ISA',
                              style: TextStyle(
                                color: _AeroPalette.cyan,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _LabeledSlider(
                      label: 'Indicated Altitude',
                      valueText: '${_indicatedAltFt.toStringAsFixed(0)} ft',
                      value: _indicatedAltFt,
                      min: 0,
                      max: 45000,
                      accent: _AeroPalette.cyan,
                      onChanged: (v) => setState(() => _indicatedAltFt = v),
                    ),
                    _LabeledSlider(
                      label: 'Altimeter Setting (QNH)',
                      valueText: qnhDisplay,
                      value: _qnhHpa,
                      min: 950.0,
                      max: 1050.0,
                      accent: _AeroPalette.blue,
                      onChanged: (v) => setState(() => _qnhHpa = v),
                    ),
                    _LabeledSlider(
                      label: 'Outside Air Temp (OAT / SAT)',
                      valueText: '${_oatC.toStringAsFixed(1)}°C',
                      value: _oatC,
                      min: -75.0,
                      max: 55.0,
                      accent: _AeroPalette.amber,
                      onChanged: (v) => setState(() => _oatC = v),
                    ),
                    _LabeledSlider(
                      label: 'Calibrated Airspeed (CAS)',
                      valueText: '${_casKt.toStringAsFixed(0)} kt',
                      value: _casKt,
                      min: 40.0,
                      max: 350.0,
                      accent: _AeroPalette.violet,
                      onChanged: (v) => setState(() => _casKt = v),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _ChoicePill(
                          label: 'Hot Day SL',
                          selected: false,
                          accent: _AeroPalette.amber,
                          onTap: () => setState(() {
                            _indicatedAltFt = 5000;
                            _qnhHpa = 1005.0;
                            _oatC = 32.0;
                            _casKt = 110.0;
                          }),
                        ),
                        _ChoicePill(
                          label: 'FL100 Cruise',
                          selected: false,
                          accent: _AeroPalette.cyan,
                          onTap: () => setState(() {
                            _indicatedAltFt = 10000;
                            _qnhHpa = 1013.25;
                            _oatC = -5.0;
                            _casKt = 145.0;
                          }),
                        ),
                        _ChoicePill(
                          label: 'FL360 Jet',
                          selected: false,
                          accent: _AeroPalette.violet,
                          onTap: () => setState(() {
                            _indicatedAltFt = 36000;
                            _qnhHpa = 1013.25;
                            _oatC = -56.5;
                            _casKt = 265.0;
                          }),
                        ),
                      ],
                    ),
                  ],
                ),
              );

              const Widget formulasCard = _FormulaReferenceCard(
                title: 'ICAO Doc 7488 & Compressible Equations',
                formulas: [
                  'ISA Lapse Rate (≤ 36,089 ft):  T_isa = 15°C − 1.981°C per 1,000 ft',
                  'Ideal Gas Density:  ρ = P / (R · T)   [R = 287.05 J/(kg·K)]',
                  'Local Speed of Sound:  a = √(γ · R · T) = 38.968 · √T(K) kt',
                  'Mach (Saint-Venant):  M = √(5 · [(qc / P + 1)^(2/7) − 1])',
                  'True Airspeed & TAT:  TAS = M · a   |   TAT = SAT · (1 + 0.2·M²)',
                ],
              );

              if (isWide) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 12,
                            child: Column(
                              children: [
                                speedChainCard,
                                const SizedBox(height: 14),
                                telemetryGrid,
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 9,
                            child: Column(
                              children: [
                                controlsPanel,
                                const SizedBox(height: 14),
                                formulasCard,
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: Column(
                  children: [
                    speedChainCard,
                    const SizedBox(height: 12),
                    telemetryGrid,
                    const SizedBox(height: 12),
                    controlsPanel,
                    const SizedBox(height: 12),
                    formulasCard,
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AirspeedStageBox extends StatelessWidget {
  const _AirspeedStageBox({
    required this.tag,
    required this.value,
    required this.unit,
    required this.color,
  });

  final String tag;
  final String value;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
      decoration: BoxDecoration(
        color: _AeroPalette.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _AeroPalette.a(color, 0.3)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tag,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _AeroPalette.textMuted,
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            unit,
            style: const TextStyle(
              color: _AeroPalette.textSecondary,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _IsaProfilePainter extends CustomPainter {
  const _IsaProfilePainter({
    required this.pressureAltFt,
    required this.oatC,
    required this.isaTempC,
    required this.densityAltFt,
  });

  final double pressureAltFt;
  final double oatC;
  final double isaTempC;
  final double densityAltFt;

  @override
  void paint(Canvas canvas, Size size) {
    const double leftPad = 42.0;
    const double rightPad = 14.0;
    const double topPad = 12.0;
    const double bottomPad = 24.0;
    const double minT = -75.0;
    const double maxT = 55.0;
    const double maxAlt = 45000.0;

    final Rect plot = Rect.fromLTRB(
      leftPad,
      topPad,
      size.width - rightPad,
      size.height - bottomPad,
    );
    if (plot.width <= 10 || plot.height <= 10) return;

    double xOf(double tempC) {
      final double t = ((tempC - minT) / (maxT - minT)).clamp(0.0, 1.0);
      return plot.left + t * plot.width;
    }

    double yOf(double altFt) {
      final double t = (altFt / maxAlt).clamp(0.0, 1.0);
      return plot.bottom - t * plot.height;
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(plot, const Radius.circular(10)),
      Paint()..color = _AeroPalette.surfaceSubtle,
    );

    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(plot, const Radius.circular(10)));

    final double yTrop = yOf(_AeroPhysics.tropFt);
    canvas.drawRect(
      Rect.fromLTRB(plot.left, plot.top, plot.right, yTrop),
      Paint()..color = _AeroPalette.a(_AeroPalette.violet, 0.11),
    );

    final Paint grid = Paint()
      ..color = _AeroPalette.a(_AeroPalette.border, 0.5)
      ..strokeWidth = 0.8;
    for (int a = 10000; a <= 40000; a += 10000) {
      final double y = yOf(a.toDouble());
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
    }

    final double xZero = xOf(0.0);
    canvas.drawLine(
      Offset(xZero, plot.top),
      Offset(xZero, plot.bottom),
      Paint()
        ..color = _AeroPalette.a(_AeroPalette.cyan, 0.25)
        ..strokeWidth = 1.0,
    );

    final Paint tropPaint = Paint()
      ..color = _AeroPalette.a(_AeroPalette.violet, 0.7)
      ..strokeWidth = 1.1;
    double dx = plot.left;
    while (dx < plot.right) {
      canvas.drawLine(
        Offset(dx, yTrop),
        Offset(math.min(dx + 5, plot.right), yTrop),
        tropPaint,
      );
      dx += 9;
    }

    final Path isaPath = Path()
      ..moveTo(xOf(15.0), yOf(0.0))
      ..lineTo(xOf(-56.5), yTrop)
      ..lineTo(xOf(-56.5), yOf(maxAlt));

    canvas.drawPath(
      isaPath,
      Paint()
        ..color = _AeroPalette.cyan
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    final double yPa = yOf(pressureAltFt);
    final double xIsa = xOf(isaTempC);
    final double xOat = xOf(oatC);
    final Color devColor =
        oatC >= isaTempC ? _AeroPalette.amber : _AeroPalette.emerald;

    canvas.drawLine(
      Offset(xIsa, yPa),
      Offset(xOat, yPa),
      Paint()
        ..color = devColor
        ..strokeWidth = 2.6,
    );

    canvas.drawCircle(
      Offset(xIsa, yPa),
      4,
      Paint()..color = _AeroPalette.cyan,
    );

    canvas.drawCircle(
      Offset(xOat, yPa),
      8,
      Paint()..color = _AeroPalette.a(devColor, 0.28),
    );
    canvas.drawCircle(
      Offset(xOat, yPa),
      4.5,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      Offset(xOat, yPa),
      2.6,
      Paint()..color = devColor,
    );

    _paintText(
      canvas,
      'TROPOPAUSE FL360 (-56.5°C)',
      Offset(plot.right - 8, yTrop - 13),
      alignRight: true,
      color: _AeroPalette.violet,
      fontSize: 9,
      bold: true,
    );

    canvas.restore();

    canvas.drawRRect(
      RRect.fromRectAndRadius(plot, const Radius.circular(10)),
      Paint()
        ..color = _AeroPalette.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    for (int a = 0; a <= 40000; a += 10000) {
      final double y = yOf(a.toDouble());
      _paintText(
        canvas,
        a == 0 ? 'SL' : 'FL${a ~/ 100}',
        Offset(leftPad - 6, y - 5),
        alignRight: true,
        color: _AeroPalette.textMuted,
        fontSize: 9.5,
      );
    }

    for (final int t in [-60, -30, 0, 30]) {
      _paintText(
        canvas,
        '$t°C',
        Offset(xOf(t.toDouble()), plot.bottom + 6),
        centerX: true,
        color: _AeroPalette.textMuted,
        fontSize: 9.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _IsaProfilePainter oldDelegate) => true;
}

// =============================================================================
// PAGE 5: TURN RADIUS & RATE VISUALIZER (LIVE ANIMATED RADAR + WIND DRIFT)
// =============================================================================

class _TurnVisualizerLabPage extends StatefulWidget {
  const _TurnVisualizerLabPage({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  State<_TurnVisualizerLabPage> createState() => _TurnVisualizerLabPageState();
}

class _TurnVisualizerLabPageState extends State<_TurnVisualizerLabPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _orbitController;

  double _tasKt = 120.0;
  double _bankDeg = 20.0;
  double _windKt = 0.0;
  double _windFromDeg = 270.0;
  double _baseStallKt = 55.0;
  bool _isPaused = false;

  @override
  void initState() {
    super.initState();
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
  }

  @override
  void dispose() {
    _orbitController.dispose();
    super.dispose();
  }

  void _setStandardRate() {
    final double vMs = _tasKt * _AeroPhysics.ktToMs;
    final double stdRad =
        math.atan((3.0 * math.pi / 180.0 * vMs) / _AeroPhysics.g0);
    final double stdDeg = (stdRad * 180.0 / math.pi).clamp(5.0, 60.0);
    setState(() {
      _bankDeg = stdDeg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final double bankRad = _bankDeg * math.pi / 180.0;
    final double vMs = _tasKt * _AeroPhysics.ktToMs;
    final double vFps = _tasKt * _AeroPhysics.ktToFps;

    final double loadFactor = 1.0 / math.cos(bankRad);
    final double radiusFt =
        (vFps * vFps) / (_AeroPhysics.gFt * math.tan(bankRad));
    final double radiusNm = radiusFt / _AeroPhysics.nmToFt;
    final double radiusM = (vMs * vMs) / (_AeroPhysics.g0 * math.tan(bankRad));

    final double rateRadSec = (_AeroPhysics.g0 * math.tan(bankRad)) / vMs;
    final double rateDegSec = rateRadSec * 180.0 / math.pi;
    final double time360Sec = 360.0 / rateDegSec;

    final double stdRateBankDeg =
        math.atan((3.0 * math.pi / 180.0 * vMs) / _AeroPhysics.g0) *
            180.0 /
            math.pi;

    final double stallMultiplier = math.sqrt(loadFactor);
    final double accelStallKt = _baseStallKt * stallMultiplier;
    final double stallIncreasePct = (stallMultiplier - 1.0) * 100.0;

    return Column(
      children: [
        _SubPageBanner(
          title: 'Turn Radius & Rate Visualizer',
          subtitle: 'Coordinated Level Turn Physics & Wind Drift',
          onBack: widget.onBack,
          trailing: InkWell(
            onTap: () {
              setState(() {
                _isPaused = !_isPaused;
                if (_isPaused) {
                  _orbitController.stop();
                } else {
                  _orbitController.repeat();
                }
              });
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _AeroPalette.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _AeroPalette.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    size: 16,
                    color: _AeroPalette.amber,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _isPaused ? 'Play' : 'Live',
                    style: const TextStyle(
                      color: _AeroPalette.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth >= 820;

              final Widget radarCard = _LabCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Top-Down Turn Trajectory Scope',
                            style: TextStyle(
                              color: _AeroPalette.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: _AeroPalette.a(
                                loadFactor >= 1.5
                                    ? _AeroPalette.coral
                                    : _AeroPalette.amber,
                                0.14),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _AeroPalette.a(
                                  loadFactor >= 1.5
                                      ? _AeroPalette.coral
                                      : _AeroPalette.amber,
                                  0.45),
                            ),
                          ),
                          child: Text(
                            '${loadFactor.toStringAsFixed(2)} G • ${_bankDeg.toStringAsFixed(0)}° BANK',
                            style: TextStyle(
                              color: loadFactor >= 1.5
                                  ? _AeroPalette.coral
                                  : _AeroPalette.amber,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: isWide ? 315 : 250,
                      width: double.infinity,
                      child: AnimatedBuilder(
                        animation: _orbitController,
                        builder: (context, _) {
                          return CustomPaint(
                            painter: _TurnRadarPainter(
                              phase: _orbitController.value,
                              radiusNm: radiusNm,
                              tasKt: _tasKt,
                              bankDeg: _bankDeg,
                              rateRadSec: rateRadSec,
                              windKt: _windKt,
                              windFromDeg: _windFromDeg,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        const _LegendDot(
                            color: _AeroPalette.cyan,
                            label: 'Zero-Wind Air Path'),
                        if (_windKt > 0)
                          const _LegendDot(
                              color: _AeroPalette.amber,
                              label: 'Wind-Drifted Ground Track'),
                        const _LegendDot(
                            color: _AeroPalette.emerald,
                            label: 'Turn Radius Vector (R)'),
                      ],
                    ),
                  ],
                ),
              );

              final Widget telemetryGrid = _ResponsiveMetricGrid(
                items: [
                  _MetricTileData(
                    label: 'TURN RADIUS (R)',
                    value: '${radiusNm.toStringAsFixed(2)} NM',
                    sub:
                        '${radiusFt.toStringAsFixed(0)} ft • ${radiusM.toStringAsFixed(0)} m',
                    accent: _AeroPalette.emerald,
                  ),
                  _MetricTileData(
                    label: 'RATE OF TURN (ω)',
                    value: '${rateDegSec.toStringAsFixed(2)}°/s',
                    sub:
                        '360° in ${time360Sec.toStringAsFixed(0)}s (180° in ${(time360Sec / 2).toStringAsFixed(0)}s)',
                    accent: _AeroPalette.cyan,
                  ),
                  _MetricTileData(
                    label: 'LOAD FACTOR (n)',
                    value: '${loadFactor.toStringAsFixed(2)} G',
                    sub: 'n = 1 / cos(${_bankDeg.toStringAsFixed(0)}°)',
                    accent: loadFactor >= 1.5
                        ? _AeroPalette.coral
                        : _AeroPalette.amber,
                  ),
                  _MetricTileData(
                    label: 'ACCELERATED STALL',
                    value: '${accelStallKt.toStringAsFixed(1)} kt',
                    sub:
                        '+${stallIncreasePct.toStringAsFixed(1)}% over ${_baseStallKt.toStringAsFixed(0)} kt 1G Vs',
                    accent: _AeroPalette.coral,
                  ),
                  _MetricTileData(
                    label: 'STD RATE BANK (3°/s)',
                    value: '${stdRateBankDeg.toStringAsFixed(1)}°',
                    sub: 'For ${_tasKt.toStringAsFixed(0)} kt TAS',
                    accent: _AeroPalette.violet,
                  ),
                  _MetricTileData(
                    label: 'TURN DIAMETER',
                    value: '${(radiusNm * 2).toStringAsFixed(2)} NM',
                    sub:
                        '${(radiusFt * 2).toStringAsFixed(0)} ft canyon clearance',
                    accent: _AeroPalette.blue,
                  ),
                ],
              );

              final Widget controlsPanel = _LabCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'QUICK BANK PRESETS',
                      style: TextStyle(
                        color: _AeroPalette.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final double b in [15, 25, 30, 45, 60])
                          _ChoicePill(
                            label: '${b.toInt()}°',
                            selected: (_bankDeg - b).abs() < 0.6,
                            accent: _AeroPalette.amber,
                            onTap: () => setState(() => _bankDeg = b),
                          ),
                        _ChoicePill(
                          label: 'Std Rate (3°/s)',
                          selected: (_bankDeg - stdRateBankDeg).abs() < 0.6,
                          accent: _AeroPalette.cyan,
                          onTap: _setStandardRate,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _LabeledSlider(
                      label: 'True Airspeed (TAS)',
                      valueText: '${_tasKt.toStringAsFixed(0)} kt',
                      value: _tasKt,
                      min: 60,
                      max: 500,
                      accent: _AeroPalette.cyan,
                      onChanged: (v) => setState(() => _tasKt = v),
                    ),
                    _LabeledSlider(
                      label: 'Bank Angle (φ)',
                      valueText: '${_bankDeg.toStringAsFixed(1)}°',
                      value: _bankDeg,
                      min: 5,
                      max: 60,
                      accent: _AeroPalette.amber,
                      onChanged: (v) => setState(() => _bankDeg = v),
                    ),
                    _LabeledSlider(
                      label: 'Wind Speed (Ground Track Drift)',
                      valueText: _windKt < 1
                          ? 'Calm (0 kt)'
                          : '${_windKt.toStringAsFixed(0)} kt',
                      value: _windKt,
                      min: 0,
                      max: 60,
                      accent: _AeroPalette.violet,
                      onChanged: (v) => setState(() => _windKt = v),
                    ),
                    if (_windKt >= 1)
                      _LabeledSlider(
                        label: 'Wind From Direction',
                        valueText:
                            '${_windFromDeg.toStringAsFixed(0).padLeft(3, '0')}°',
                        value: _windFromDeg,
                        min: 0,
                        max: 359,
                        accent: _AeroPalette.blue,
                        onChanged: (v) => setState(() => _windFromDeg = v),
                      ),
                    _LabeledSlider(
                      label: '1G Clean Stall Speed (Vs₁)',
                      valueText: '${_baseStallKt.toStringAsFixed(0)} kt',
                      value: _baseStallKt,
                      min: 40,
                      max: 150,
                      accent: _AeroPalette.coral,
                      onChanged: (v) => setState(() => _baseStallKt = v),
                    ),
                  ],
                ),
              );

              const Widget formulasCard = _FormulaReferenceCard(
                title: 'Coordinated Turn Physics Equations',
                formulas: [
                  'Turn Radius:  R = V² / (g · tan φ)   [R ∝ TAS²]',
                  'Rate of Turn:  ω = (g · tan φ) / V   [°/s = 1092 · tan φ / KTAS]',
                  'Load Factor:  n = L / W = 1 / cos φ',
                  'Accelerated Stall:  Vs(bank) = Vs(1G) · √n = Vs(1G) / √(cos φ)',
                  'Standard Rate Bank (3°/s):  φ = arctan(3°/s · V / g)',
                ],
              );

              if (isWide) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 12,
                            child: Column(
                              children: [
                                radarCard,
                                const SizedBox(height: 14),
                                telemetryGrid,
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 9,
                            child: Column(
                              children: [
                                controlsPanel,
                                const SizedBox(height: 14),
                                formulasCard,
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: Column(
                  children: [
                    radarCard,
                    const SizedBox(height: 12),
                    telemetryGrid,
                    const SizedBox(height: 12),
                    controlsPanel,
                    const SizedBox(height: 12),
                    formulasCard,
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TurnRadarPainter extends CustomPainter {
  const _TurnRadarPainter({
    required this.phase,
    required this.radiusNm,
    required this.tasKt,
    required this.bankDeg,
    required this.rateRadSec,
    required this.windKt,
    required this.windFromDeg,
  });

  final double phase;
  final double radiusNm;
  final double tasKt;
  final double bankDeg;
  final double rateRadSec;
  final double windKt;
  final double windFromDeg;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, const Radius.circular(12)),
      Paint()..color = _AeroPalette.surfaceSubtle,
    );

    canvas.save();
    canvas
        .clipRRect(RRect.fromRectAndRadius(bounds, const Radius.circular(12)));

    final Offset center = Offset(size.width * 0.5, size.height * 0.52);
    final double minDim = math.min(size.width, size.height);
    final double basePixelRadius = minDim * 0.30;

    final Paint ringPaint = Paint()
      ..color = _AeroPalette.a(_AeroPalette.border, 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    canvas.drawCircle(center, basePixelRadius * 0.5, ringPaint);
    canvas.drawCircle(center, basePixelRadius, ringPaint);
    canvas.drawCircle(center, basePixelRadius * 1.45, ringPaint);

    canvas.drawLine(
      Offset(center.dx - basePixelRadius * 1.5, center.dy),
      Offset(center.dx + basePixelRadius * 1.5, center.dy),
      ringPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - basePixelRadius * 1.5),
      Offset(center.dx, center.dy + basePixelRadius * 1.5),
      ringPaint,
    );

    _paintText(canvas, 'N', Offset(center.dx, 8),
        centerX: true, color: _AeroPalette.textMuted, fontSize: 10, bold: true);
    _paintText(canvas, 'S', Offset(center.dx, size.height - 18),
        centerX: true, color: _AeroPalette.textMuted, fontSize: 10, bold: true);
    _paintText(canvas, 'W', Offset(12, center.dy - 6),
        color: _AeroPalette.textMuted, fontSize: 10, bold: true);
    _paintText(canvas, 'E', Offset(size.width - 14, center.dy - 6),
        alignRight: true,
        color: _AeroPalette.textMuted,
        fontSize: 10,
        bold: true);

    canvas.drawCircle(
      center,
      basePixelRadius,
      Paint()
        ..color = _AeroPalette.cyan
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    if (windKt > 0.5) {
      final double windRatio = (windKt / tasKt).clamp(0.0, 0.75);
      final double windToRad = (windFromDeg + 180.0) * math.pi / 180.0;
      final double wxDir = math.sin(windToRad);
      final double wyDir = -math.cos(windToRad);

      const int segs = 72;
      final Path groundPath = Path();
      final double driftPerRad = basePixelRadius * windRatio;
      final double halfShiftX = wxDir * driftPerRad * math.pi;
      final double halfShiftY = wyDir * driftPerRad * math.pi;

      for (int i = 0; i <= segs; i++) {
        final double theta = (i / segs) * 2.0 * math.pi;
        final double ax = -basePixelRadius * math.cos(theta);
        final double ay = -basePixelRadius * math.sin(theta);
        final double gx =
            center.dx + ax + wxDir * driftPerRad * theta - halfShiftX * 0.55;
        final double gy =
            center.dy + ay + wyDir * driftPerRad * theta - halfShiftY * 0.55;
        if (i == 0) {
          groundPath.moveTo(gx, gy);
        } else {
          groundPath.lineTo(gx, gy);
        }
      }

      canvas.drawPath(
        groundPath,
        Paint()
          ..color = _AeroPalette.a(_AeroPalette.amber, 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );

      _paintText(
        canvas,
        'WIND ${windFromDeg.toInt().toString().padLeft(3, '0')}° / ${windKt.toInt()}kt',
        const Offset(12, 10),
        color: _AeroPalette.amber,
        fontSize: 9.5,
        bold: true,
      );
    }

    final double theta = phase * 2.0 * math.pi;
    final Offset acPos = Offset(
      center.dx - basePixelRadius * math.cos(theta),
      center.dy - basePixelRadius * math.sin(theta),
    );

    canvas.drawLine(
      center,
      acPos,
      Paint()
        ..color = _AeroPalette.a(_AeroPalette.emerald, 0.85)
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(center, 3.5, Paint()..color = _AeroPalette.emerald);

    final Offset mid = Offset(
      (center.dx + acPos.dx) * 0.5,
      (center.dy + acPos.dy) * 0.5 - 8,
    );
    _paintText(
      canvas,
      'R=${radiusNm.toStringAsFixed(2)}NM',
      mid,
      centerX: true,
      color: _AeroPalette.emerald,
      fontSize: 9.5,
      bold: true,
    );

    canvas.save();
    canvas.translate(acPos.dx, acPos.dy);
    canvas.rotate(theta);
    final Paint acGlow = Paint()
      ..color = _AeroPalette.a(_AeroPalette.cyan, 0.25);
    canvas.drawCircle(Offset.zero, 12, acGlow);

    final Path plane = Path()
      ..moveTo(0, -9)
      ..lineTo(2.2, -2)
      ..lineTo(9, 1.5)
      ..lineTo(9, 3.5)
      ..lineTo(2.0, 2.2)
      ..lineTo(1.6, 7.0)
      ..lineTo(4.5, 8.8)
      ..lineTo(4.5, 10.2)
      ..lineTo(0, 9.0)
      ..lineTo(-4.5, 10.2)
      ..lineTo(-4.5, 8.8)
      ..lineTo(-1.6, 7.0)
      ..lineTo(-2.0, 2.2)
      ..lineTo(-9, 3.5)
      ..lineTo(-9, 1.5)
      ..lineTo(-2.2, -2)
      ..close();
    canvas.drawPath(plane, Paint()..color = Colors.white);
    canvas.restore();

    final Offset attCenter = Offset(size.width - 38, 36);
    const double attR = 22.0;
    canvas.drawCircle(
      attCenter,
      attR,
      Paint()..color = _AeroPalette.a(_AeroPalette.bgTop, 0.92),
    );
    canvas.drawCircle(
      attCenter,
      attR,
      Paint()
        ..color = _AeroPalette.borderBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.save();
    canvas.translate(attCenter.dx, attCenter.dy);
    canvas.rotate(bankDeg * math.pi / 180.0);
    canvas.drawLine(
      const Offset(-14, 0),
      const Offset(14, 0),
      Paint()
        ..color = _AeroPalette.amber
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      const Offset(0, -6),
      const Offset(0, 0),
      Paint()
        ..color = _AeroPalette.amber
        ..strokeWidth = 2.0,
    );
    canvas.restore();
    _paintText(
      canvas,
      '${bankDeg.toStringAsFixed(0)}°',
      Offset(attCenter.dx, attCenter.dy + attR + 3),
      centerX: true,
      color: _AeroPalette.amber,
      fontSize: 9,
      bold: true,
    );

    canvas.restore();

    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, const Radius.circular(12)),
      Paint()
        ..color = _AeroPalette.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant _TurnRadarPainter oldDelegate) => true;
}

// =============================================================================
// PAGE 6: OPEN SOURCE LICENSES (EXACT VERBATIM MIT LICENSE OF TRISHIR SAXENA)
// =============================================================================

class _LicensesPage extends StatelessWidget {
  const _LicensesPage({super.key, required this.onBack});
  final VoidCallback onBack;

  static const String _mitLicenseText = '''MIT License

Copyright (c) 2026 Trishir Saxena

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.''';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SubPageBanner(
          title: 'Open Source Licenses',
          subtitle: 'Legal Notices & Attribution',
          onBack: onBack,
        ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _LabCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color:
                                      _AeroPalette.a(_AeroPalette.cyan, 0.14),
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(
                                    color:
                                        _AeroPalette.a(_AeroPalette.cyan, 0.35),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.verified_user_outlined,
                                  color: _AeroPalette.cyan,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'PlaneMod Pro — 3D Aerodynamics Module',
                                      style: TextStyle(
                                        color: _AeroPalette.textPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Licensed under the MIT License • Author: Trishir Saxena',
                                      style: TextStyle(
                                        color: _AeroPalette.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: _AeroPalette.surfaceSubtle,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: _AeroPalette.border),
                            ),
                            child: const SelectableText(
                              _mitLicenseText,
                              style: TextStyle(
                                color: _AeroPalette.textPrimary,
                                fontSize: 12.2,
                                height: 1.55,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const _LabCard(
                      padding: EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.info_outline_rounded,
                                  size: 18, color: _AeroPalette.amber),
                              SizedBox(width: 8),
                              Text(
                                'Educational & Non-Operational Disclaimer',
                                style: TextStyle(
                                  color: _AeroPalette.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 10),
                          Text(
                            'This application is an independent educational flight-physics visualization and simulation suite built for learning aerodynamics and atmospheric performance concepts. It is NOT a certified flight instrument, approved Electronic Flight Bag (EFB), or aircraft flight manual substitute, and must never be used for real-world flight planning or aircraft operation.\n\nThis product is not affiliated with, endorsed by, or sponsored by Cessna Aircraft Company, Textron Aviation, Airbus SAS, or any aircraft manufacturer. All aircraft names are referenced solely for educational context.',
                            style: TextStyle(
                              color: _AeroPalette.textSecondary,
                              fontSize: 12.5,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// REUSABLE UI BUILDING BLOCKS
// =============================================================================

class _LabCard extends StatelessWidget {
  const _LabCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _AeroPalette.a(_AeroPalette.surface, 0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _AeroPalette.border),
      ),
      child: child,
    );
  }
}

class _ModePillToggle extends StatelessWidget {
  const _ModePillToggle({
    required this.leftLabel,
    required this.rightLabel,
    required this.isRight,
    required this.onToggle,
  });

  final String leftLabel;
  final String rightLabel;
  final bool isRight;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _AeroPalette.surfaceSubtle,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _AeroPalette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _segment(leftLabel, !isRight, () => onToggle(false)),
          _segment(rightLabel, isRight, () => onToggle(true)),
        ],
      ),
    );
  }

  Widget _segment(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? _AeroPalette.cyan : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            color:
                active ? const Color(0xFF04111D) : _AeroPalette.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? _AeroPalette.a(accent, 0.18)
              : _AeroPalette.surfaceSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? _AeroPalette.a(accent, 0.7) : _AeroPalette.border,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? accent : _AeroPalette.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _LabeledSlider extends StatelessWidget {
  const _LabeledSlider({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.accent,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final Color accent;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final double clamped = value.clamp(min, max);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _AeroPalette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                valueText,
                style: TextStyle(
                  color: accent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: accent,
              inactiveTrackColor: _AeroPalette.surfaceSubtle,
              thumbColor: Colors.white,
              overlayColor: _AeroPalette.a(accent, 0.18),
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7.5),
            ),
            child: Slider(
              value: clamped,
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTileData {
  const _MetricTileData({
    required this.label,
    required this.value,
    required this.sub,
    required this.accent,
  });

  final String label;
  final String value;
  final String sub;
  final Color accent;
}

class _ResponsiveMetricGrid extends StatelessWidget {
  const _ResponsiveMetricGrid({required this.items});
  final List<_MetricTileData> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final int cols = constraints.maxWidth >= 520 ? 3 : 2;
        const double spacing = 10.0;
        final double itemW =
            (constraints.maxWidth - spacing * (cols - 1)) / cols;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items.map((item) {
            return SizedBox(
              width: itemW,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: _AeroPalette.a(_AeroPalette.surfaceElevated, 0.85),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _AeroPalette.a(item.accent, 0.22),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _AeroPalette.textMuted,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        item.value,
                        style: TextStyle(
                          color: item.accent,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _AeroPalette.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: _AeroPalette.textSecondary,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _FormulaReferenceCard extends StatelessWidget {
  const _FormulaReferenceCard({
    required this.title,
    required this.formulas,
  });

  final String title;
  final List<String> formulas;

  @override
  Widget build(BuildContext context) {
    return _LabCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.functions_rounded,
                  size: 16, color: _AeroPalette.cyan),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: _AeroPalette.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...formulas.map(
            (f) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: _AeroPalette.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: _AeroPalette.a(_AeroPalette.border, 0.7)),
                ),
                child: Text(
                  f,
                  style: const TextStyle(
                    color: _AeroPalette.textSecondary,
                    fontSize: 11,
                    fontFamily: 'monospace',
                    height: 1.35,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void _paintText(
  Canvas canvas,
  String text,
  Offset pos, {
  bool centerX = false,
  bool alignRight = false,
  Color color = _AeroPalette.textSecondary,
  double fontSize = 10,
  bool bold = false,
}) {
  final TextPainter tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      ),
    ),
    textDirection: ui.TextDirection.ltr,
  )..layout();

  double dx = pos.dx;
  if (centerX) {
    dx -= tp.width * 0.5;
  } else if (alignRight) {
    dx -= tp.width;
  }
  tp.paint(canvas, Offset(dx, pos.dy));
}
