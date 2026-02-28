import 'dart:async';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

class BillingService {
  static final InAppPurchase _inAppPurchase = InAppPurchase.instance;
  static late StreamSubscription<List<PurchaseDetails>> _subscription;

  // Product IDs for your subscription plans
  static const String premiumMonthlyId = 'jayco_premium_monthly';
  static const String premiumYearlyId = 'jayco_premium_yearly';
  static const String enterpriseId = 'jayco_enterprise';

  static const List<String> productIds = [
    premiumMonthlyId,
    premiumYearlyId,
    enterpriseId,
  ];

  static bool _isAvailable = false;
  static List<ProductDetails> _products = [];
  static List<PurchaseDetails> _purchases = [];
  static StreamController<BillingState> _stateController =
      StreamController.broadcast();

  /// Initialize billing service
  static Future<void> initialize() async {
    try {
      _isAvailable = await _inAppPurchase.isAvailable();

      if (!_isAvailable) {
        _stateController.add(BillingState.unavailable);
        return;
      }

      await _loadProducts();

      // Restore purchases
      await restorePurchases();

      _stateController.add(BillingState.available);
    } catch (e) {
      debugPrint('Error initializing billing service: $e');
      _stateController.add(BillingState.error);
    }
  }

  /// Get billing state stream
  static Stream<BillingState> get stateStream => _stateController.stream;

  /// Check if billing is available
  static bool get isAvailable => _isAvailable;

  /// Get available products
  static List<ProductDetails> get products => _products;

  /// Get purchases
  static List<PurchaseDetails> get purchases => _purchases;

  /// Load products from store
  static Future<void> _loadProducts() async {
    if (!_isAvailable) return;

    try {
      final ProductDetailsResponse response =
          await _inAppPurchase.queryProductDetails(productIds.toSet());

      if (response.notFoundIDs.isNotEmpty) {
        debugPrint('Products not found: ${response.notFoundIDs}');
      }

      _products = response.productDetails;
      debugPrint('Loaded ${_products.length} products');
    } catch (e) {
      debugPrint('Error loading products: $e');
    }
  }

  /// Handle purchase updates
  static void _onPurchaseUpdate(List<PurchaseDetails> purchaseDetailsList) {
    for (final PurchaseDetails purchaseDetails in purchaseDetailsList) {
      switch (purchaseDetails.status) {
        case PurchaseStatus.pending:
          _showPendingUI(purchaseDetails);
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _handleSuccessfulPurchase(purchaseDetails);
          break;
        case PurchaseStatus.error:
          _handleError(purchaseDetails);
          break;
        case PurchaseStatus.canceled:
          _handleCancellation(purchaseDetails);
          break;
      }

      if (purchaseDetails.pendingCompletePurchase) {
        _inAppPurchase.completePurchase(purchaseDetails);
      }
    }
  }

  /// Purchase a product
  static Future<bool> purchaseProduct(String productId) async {
    if (!_isAvailable) {
      debugPrint('Billing not available');
      return false;
    }

    final ProductDetails? productDetails =
        _products.where((product) => product.id == productId).firstOrNull;

    if (productDetails == null) {
      debugPrint('Product not found: $productId');
      return false;
    }

    try {
      final PurchaseParam purchaseParam = PurchaseParam(
        productDetails: productDetails,
      );

      bool success;
      if (productDetails.id == enterpriseId) {
        // One-time purchase
        success = await _inAppPurchase.buyNonConsumable(
          purchaseParam: purchaseParam,
        );
      } else {
        // Subscription
        success = await _inAppPurchase.buyNonConsumable(
          purchaseParam: purchaseParam,
        );
      }

      return success;
    } catch (e) {
      debugPrint('Error purchasing product: $e');
      return false;
    }
  }

  /// Restore purchases
  static Future<void> restorePurchases() async {
    if (!_isAvailable) return;

    try {
      await _inAppPurchase.restorePurchases();
    } catch (e) {
      debugPrint('Error restoring purchases: $e');
    }
  }

  /// Handle successful purchase
  static void _handleSuccessfulPurchase(PurchaseDetails purchase) {
    debugPrint('Purchase successful: ${purchase.productID}');

    // Add to purchases list if not already present
    final existingIndex = _purchases.indexWhere(
      (p) => p.productID == purchase.productID,
    );

    if (existingIndex >= 0) {
      _purchases[existingIndex] = purchase;
    } else {
      _purchases.add(purchase);
    }

    _stateController.add(BillingState.purchased);

    // TODO: Implement your server-side verification here
    _verifyPurchase(purchase);
  }

  /// Handle purchase error
  static void _handleError(PurchaseDetails purchase) {
    debugPrint('Purchase error: ${purchase.error}');
    _stateController.add(BillingState.error);
  }

  /// Handle purchase cancellation
  static void _handleCancellation(PurchaseDetails purchase) {
    debugPrint('Purchase cancelled: ${purchase.productID}');
    _stateController.add(BillingState.cancelled);
  }

  /// Show pending UI
  static void _showPendingUI(PurchaseDetails purchase) {
    debugPrint('Purchase pending: ${purchase.productID}');
    _stateController.add(BillingState.pending);
  }

  /// Verify purchase with server
  static Future<void> _verifyPurchase(PurchaseDetails purchase) async {
    try {
      // TODO: Send purchase details to your server for verification
      // This should include the purchase token/receipt and user information

      debugPrint('Verifying purchase: ${purchase.productID}');

      // Example API call (implement according to your backend):
      // final response = await ApiService.post('/verify-purchase', data: {
      //   'product_id': purchase.productID,
      //   'purchase_token': purchase.verificationData.serverVerificationData,
      //   'source': purchase.verificationData.source,
      // });

      // Handle verification result
      debugPrint('Purchase verified successfully');
    } catch (e) {
      debugPrint('Error verifying purchase: $e');
    }
  }

  /// Check if user has active subscription
  static bool hasActiveSubscription() {
    return _purchases.any((purchase) =>
        (purchase.productID == premiumMonthlyId ||
            purchase.productID == premiumYearlyId) &&
        purchase.status == PurchaseStatus.purchased);
  }

  /// Check if user has enterprise access
  static bool hasEnterpriseAccess() {
    return _purchases.any((purchase) =>
        purchase.productID == enterpriseId &&
        purchase.status == PurchaseStatus.purchased);
  }

  /// Get product details by ID
  static ProductDetails? getProductDetails(String productId) {
    try {
      return _products.firstWhere((product) => product.id == productId);
    } catch (e) {
      return null;
    }
  }

  /// Format price for display
  static String formatPrice(ProductDetails product) {
    return product.price;
  }

  /// Get subscription period for display
  static String getSubscriptionPeriod(String productId) {
    switch (productId) {
      case premiumMonthlyId:
        return 'Monthly';
      case premiumYearlyId:
        return 'Yearly';
      default:
        return 'One-time';
    }
  }

  /// Dispose resources
  static void dispose() {
    _subscription.cancel();
    _stateController.close();
  }
}

/// Billing state enum
enum BillingState {
  unavailable,
  available,
  pending,
  purchased,
  error,
  cancelled,
}

/// Subscription plans
class SubscriptionPlan {
  final String id;
  final String name;
  final String description;
  final String price;
  final List<String> features;

  const SubscriptionPlan({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.features,
  });

  static const List<SubscriptionPlan> plans = [
    SubscriptionPlan(
      id: BillingService.premiumMonthlyId,
      name: 'Premium Monthly',
      description: 'Full access to all safety management features',
      price: '\$9.99/month',
      features: [
        'Unlimited safety reports',
        'Photo and document storage',
        'Emergency contact management',
        'Team collaboration tools',
        'Advanced analytics',
        'Priority support',
      ],
    ),
    SubscriptionPlan(
      id: BillingService.premiumYearlyId,
      name: 'Premium Yearly',
      description: 'Best value - Save 20% with annual billing',
      price: '\$99.99/year',
      features: [
        'All Premium Monthly features',
        'Save 20% compared to monthly',
        'Priority customer support',
        'Beta feature access',
        'Compliance reporting',
        'Custom integrations',
      ],
    ),
    SubscriptionPlan(
      id: BillingService.enterpriseId,
      name: 'Enterprise',
      description: 'For large teams with advanced requirements',
      price: 'Contact us',
      features: [
        'All Premium features',
        'Unlimited team members',
        'Custom branding',
        'API access',
        'Dedicated support',
        'On-premise deployment option',
      ],
    ),
  ];
}
