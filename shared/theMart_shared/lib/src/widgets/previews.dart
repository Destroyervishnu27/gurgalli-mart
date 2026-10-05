// Widget previews for the shared widgets. Run `flutter widget-preview start`
// from the package folder to see them. Not exported from the package.

import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import '../models/category_model.dart';
import '../models/product_model.dart';
import '../models/resolved_price.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';
import 'app_button.dart';
import 'category_tile.dart';
import 'price_tag.dart';
import 'product_card.dart';
import 'section_header.dart';

const _product = ProductModel(
  id: 'preview',
  name: 'Aashirvaad Whole Wheat Atta',
  category: 'grocery',
  packSize: '5 kg',
  mrp: 250,
  customerPrice: 230,
  wholesaleMrp: 250,
  wholesalePrice: 200,
  stock: 40,
);

const _retailPrice = ResolvedPrice(mrp: 250, finalPrice: 212);
const _wholesalePrice = ResolvedPrice(mrp: 250, finalPrice: 180, minQty: 12);

Widget _frame(Widget child) => Theme(
  data: AppTheme.light,
  child: Material(
    child: Padding(padding: const EdgeInsets.all(AppSpacing.lg), child: child),
  ),
);

Widget _card({ResolvedPrice? price, int quantity = 0}) => _frame(
  SizedBox(
    width: 180,
    height: 320,
    child: ProductCard(
      product: _product,
      price: price,
      quantity: quantity,
      onQuantityChanged: (_) {},
    ),
  ),
);

@Preview(name: 'PriceTag')
Widget priceTagPreview() => _frame(const PriceTag(price: _retailPrice));

@Preview(name: 'PriceTag - large')
Widget priceTagLargePreview() =>
    _frame(const PriceTag(price: _retailPrice, large: true));

@Preview(name: 'ProductCard - retail')
Widget productCardRetailPreview() => _card(price: _retailPrice);

@Preview(name: 'ProductCard - wholesale, in cart')
Widget productCardWholesalePreview() =>
    _card(price: _wholesalePrice, quantity: 12);

@Preview(name: 'ProductCard - price loading')
Widget productCardLoadingPreview() => _card();

@Preview(name: 'AppButton')
Widget appButtonPreview() => _frame(
  Column(
    mainAxisSize: MainAxisSize.min,
    spacing: AppSpacing.sm,
    children: [
      AppButton(label: 'Continue', onPressed: () {}, expand: true),
      AppButton(
        label: 'Add address',
        icon: Icons.add,
        variant: AppButtonVariant.secondary,
        onPressed: () {},
        expand: true,
      ),
      AppButton(label: 'Placing order', onPressed: () {}, isLoading: true),
    ],
  ),
);

@Preview(name: 'SectionHeader')
Widget sectionHeaderPreview() => _frame(
  SectionHeader(
    title: 'Shop by category',
    actionLabel: 'See all',
    onAction: () {},
  ),
);

@Preview(name: 'CategoryTile')
Widget categoryTilePreview() => _frame(
  const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: 88,
        child: CategoryTile(
          category: CategoryModel(id: 'a', name: 'Grocery & Staples'),
          selected: true,
        ),
      ),
      SizedBox(
        width: 88,
        child: CategoryTile(
          category: CategoryModel(id: 'b', name: 'Fresh Fruits & Vegetables'),
        ),
      ),
    ],
  ),
);
