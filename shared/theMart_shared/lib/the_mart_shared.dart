/// Shared models, Firebase services, theme, and widgets for The Mart apps.
library;

// Firestore's coordinate type appears in the models' public API.
export 'package:cloud_firestore/cloud_firestore.dart' show GeoPoint;

export 'src/models/address_model.dart';
export 'src/models/banner_model.dart';
export 'src/models/cart_model.dart';
export 'src/models/category_model.dart';
export 'src/models/checkout_settings.dart';
export 'src/models/coupon_model.dart';
export 'src/models/delivery_model.dart';
export 'src/models/delivery_partner_model.dart';
export 'src/models/enums.dart';
export 'src/models/order_model.dart';
export 'src/models/payment_model.dart';
export 'src/models/product_model.dart';
export 'src/models/product_pricing_model.dart';
export 'src/models/resolved_price.dart';
export 'src/models/serviceability_result.dart';
export 'src/models/user_model.dart';
export 'src/models/zone_model.dart';
export 'src/services/auth_service.dart';
export 'src/services/firebase_config.dart';
export 'src/services/firestore_repository.dart';
export 'src/services/notification_service.dart';
export 'src/services/price_resolver_service.dart';
export 'src/services/repositories.dart';
export 'src/services/serviceability_service.dart';
export 'src/services/storage_service.dart';
export 'src/theme/app_colors.dart';
export 'src/theme/app_spacing.dart';
export 'src/theme/app_theme.dart';
export 'src/theme/app_typography.dart';
export 'src/utils/price_formatter.dart';
export 'src/utils/search_words.dart';
export 'src/widgets/app_button.dart';
export 'src/widgets/app_image.dart';
export 'src/widgets/category_tile.dart';
export 'src/widgets/price_tag.dart';
export 'src/widgets/product_card.dart';
export 'src/widgets/section_header.dart';
