import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:theMart_shared/the_mart_shared.dart';

const _product = ProductModel(
  id: 'p1',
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

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: Center(child: child)),
);

Widget _card({
  ProductModel product = _product,
  ResolvedPrice? price = _retailPrice,
  int quantity = 0,
  ValueChanged<int>? onQuantityChanged,
}) => _app(
  SizedBox(
    width: 180,
    height: 320,
    child: ProductCard(
      product: product,
      price: price,
      quantity: quantity,
      onQuantityChanged: onQuantityChanged,
    ),
  ),
);

void main() {
  group('PriceTag', () {
    testWidgets('shows the final price, struck-through MRP, and discount', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const PriceTag(price: _retailPrice)));

      expect(find.text('₹212'), findsOneWidget);
      expect(find.text('15% OFF'), findsOneWidget);
      final mrp = tester.widget<Text>(find.text('₹250'));
      expect(mrp.style?.decoration, TextDecoration.lineThrough);
    });

    testWidgets('shows only the price when there is no discount', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const PriceTag(price: ResolvedPrice(mrp: 20, finalPrice: 20))),
      );

      expect(find.text('₹20'), findsOneWidget);
      expect(find.textContaining('OFF'), findsNothing);
    });

    testWidgets('can hide the discount badge', (tester) async {
      await tester.pumpWidget(
        _app(const PriceTag(price: _retailPrice, showDiscountBadge: false)),
      );

      expect(find.text('₹250'), findsOneWidget);
      expect(find.textContaining('OFF'), findsNothing);
    });
  });

  group('ProductCard', () {
    testWidgets('shows name, pack size, and the resolved price only', (
      tester,
    ) async {
      await tester.pumpWidget(_card());

      expect(find.text('Aashirvaad Whole Wheat Atta'), findsOneWidget);
      expect(find.text('5 kg'), findsOneWidget);
      expect(find.text('₹212'), findsOneWidget);
      expect(find.text('₹250'), findsOneWidget);
      // Raw price-block values must never reach the card.
      expect(find.text('₹230'), findsNothing);
      expect(find.text('₹200'), findsNothing);
    });

    testWidgets('ADD puts one unit in the cart for a retail price', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpWidget(_card(onQuantityChanged: changes.add));

      await tester.tap(find.text('ADD'));
      expect(changes, [1]);
    });

    testWidgets('ADD jumps to the minimum order quantity', (tester) async {
      final changes = <int>[];
      await tester.pumpWidget(
        _card(price: _wholesalePrice, onQuantityChanged: changes.add),
      );

      expect(find.text('Min. qty 12'), findsOneWidget);
      await tester.tap(find.text('ADD'));
      expect(changes, [12]);
    });

    testWidgets('the stepper increments and decrements by one', (tester) async {
      final changes = <int>[];
      await tester.pumpWidget(
        _card(quantity: 3, onQuantityChanged: changes.add),
      );

      expect(find.text('ADD'), findsNothing);
      expect(find.text('3'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.add));
      await tester.tap(find.byIcon(Icons.remove));
      expect(changes, [4, 2]);
    });

    testWidgets('stepping below the minimum quantity removes the item', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpWidget(
        _card(
          price: _wholesalePrice,
          quantity: 12,
          onQuantityChanged: changes.add,
        ),
      );

      await tester.tap(find.byIcon(Icons.remove));
      expect(changes, [0]);
    });

    testWidgets('cannot be added while the price is still loading', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpWidget(
        _card(price: null, onQuantityChanged: changes.add),
      );

      expect(find.textContaining('₹'), findsNothing);
      await tester.tap(find.text('ADD'));
      expect(changes, isEmpty);
    });

    testWidgets('shows "Out of stock" instead of ADD', (tester) async {
      const outOfStock = ProductModel(
        id: 'p2',
        name: 'Tata Salt',
        category: 'grocery',
        mrp: 28,
        customerPrice: 28,
        wholesaleMrp: 28,
        wholesalePrice: 25,
      );
      await tester.pumpWidget(_card(product: outOfStock));

      expect(find.text('Out of stock'), findsOneWidget);
      expect(find.text('ADD'), findsNothing);
    });

    testWidgets('reports taps on the card', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 180,
            height: 320,
            child: ProductCard(
              product: _product,
              price: _retailPrice,
              onTap: () => taps++,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Aashirvaad Whole Wheat Atta'));
      expect(taps, 1);
    });
  });

  group('AppButton', () {
    testWidgets('calls onPressed when tapped', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(AppButton(label: 'Continue', onPressed: () => taps++)),
      );

      await tester.tap(find.text('Continue'));
      expect(taps, 1);
    });

    testWidgets('shows a spinner and ignores taps while loading', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          AppButton(
            label: 'Continue',
            onPressed: () => taps++,
            isLoading: true,
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Continue'), findsNothing);
      await tester.tap(find.byType(AppButton));
      expect(taps, 0);
    });

    testWidgets('renders each variant with its Material button', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              AppButton(label: 'Primary', onPressed: () {}),
              AppButton(
                label: 'Secondary',
                variant: AppButtonVariant.secondary,
                onPressed: () {},
              ),
              AppButton(
                label: 'Text',
                variant: AppButtonVariant.text,
                icon: Icons.add,
                onPressed: () {},
              ),
            ],
          ),
        ),
      );

      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.byType(OutlinedButton), findsOneWidget);
      expect(find.byType(TextButton), findsOneWidget);
      expect(find.byIcon(Icons.add), findsOneWidget);
    });
  });

  group('SectionHeader', () {
    testWidgets('shows the title and fires the action', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          SectionHeader(
            title: 'Shop by category',
            actionLabel: 'See all',
            onAction: () => taps++,
          ),
        ),
      );

      expect(find.text('Shop by category'), findsOneWidget);
      await tester.tap(find.text('See all'));
      expect(taps, 1);
    });

    testWidgets('has no action button without an action label', (tester) async {
      await tester.pumpWidget(
        _app(const SectionHeader(title: 'Shop by category')),
      );
      expect(find.byType(TextButton), findsNothing);
    });
  });

  group('CategoryTile', () {
    const category = CategoryModel(id: 'grocery', name: 'Grocery & Staples');

    testWidgets('shows the category name and reports taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 88,
            child: CategoryTile(category: category, onTap: () => taps++),
          ),
        ),
      );

      await tester.tap(find.text('Grocery & Staples'));
      expect(taps, 1);
    });

    testWidgets('highlights the selected category', (tester) async {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 88,
            child: CategoryTile(category: category, selected: true),
          ),
        ),
      );

      final label = tester.widget<Text>(find.text('Grocery & Staples'));
      expect(label.style?.color, AppColors.primary);
      expect(label.style?.fontWeight, FontWeight.w700);
    });
  });

  test('AppTheme.light uses the Indian-blue primary colour', () {
    final theme = AppTheme.light;

    expect(theme.useMaterial3, isTrue);
    expect(theme.colorScheme.primary, AppColors.primary);
    expect(theme.appBarTheme.backgroundColor, AppColors.primary);
  });
}
