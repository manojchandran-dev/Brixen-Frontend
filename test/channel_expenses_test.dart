import 'package:brixen/features/expenses/channels/data/channel_expense_datasource.dart';
import 'package:brixen/features/expenses/channels/domain/channel_expenses.dart';
import 'package:brixen/features/expenses/channels/presentation/channel_expenses_page.dart';
import 'package:brixen/features/navigation/presentation/providers/nav_modules_provider.dart';
import 'package:brixen/features/permissions/presentation/providers/module_access_provider.dart';
import 'package:brixen/features/sales/channels/domain/sales_channel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _expenses = {
  'has_orders': true,
  'summary': {
    'orders': 2,
    'product_cost': 120,
    'charges': 150,
    'ads': 75,
    'total': 345,
    'charges_waiting': 0,
    'uncosted_products': 1,
    'uncosted_orders': 1,
    'returned_orders': 1,
  },
  'breakdown': [
    {'name': 'T-shirt', 'kind': 'product', 'amount': 100},
    {'name': 'Packing', 'kind': 'product', 'amount': 10},
    {'name': 'Channel charges', 'kind': 'charges', 'amount': 150},
    {'name': 'Ads', 'kind': 'ads', 'amount': 75},
  ],
  'by_month': [
    {
      'month': '2026-11',
      'orders': 1,
      'product_cost': 120,
      'charges': 150,
      'ads': 75,
      'total': 345,
    },
    {
      'month': '2026-10',
      'orders': 1,
      'product_cost': 0,
      'charges': 0,
      'ads': 0,
      'total': 0,
    },
  ],
  'products': [
    {'key': 'SKU1', 'product': 'Kids tee', 'orders': 1},
    {'key': 'SKU2', 'product': 'Frock', 'orders': 1},
  ],
  'total': 2,
  'items': [
    {
      'sub_order_no': '357351925992701763_1',
      'date': '2026-11-10',
      'product': 'Kids tee',
      'size': '2-3 Years',
      'status': 'Delivered',
      'quantity': 1,
      'lines': [
        {'name': 'T-shirt', 'amount': 100},
        {'name': 'Packing', 'amount': 5},
        {'name': 'Labour', 'amount': 5},
      ],
      'product_cost': 110,
      'has_cost': true,
      'charges': 60,
      'total': 170,
    },
    {
      'sub_order_no': '357351925992701999_1',
      'date': '2026-10-02',
      'product': 'Frock',
      'size': null,
      'status': 'Delivered',
      'quantity': 1,
      'lines': [],
      'product_cost': 0,
      'has_cost': false,
      'charges': null,
      'total': 0,
    },
  ],
};

class _Fake implements ChannelExpenseDatasource {
  final saved = <(String, String, String, List<CostItem>)>[];
  final queries = <Map<String, String>>[];

  @override
  Future<ChannelProducts> products(String channel) async =>
      ChannelProducts.fromJson({
        'has_orders': channel == 'meesho',
        'products': channel == 'meesho'
            ? [
                {
                  'key': 'SKU1',
                  'name': 'Kids tee',
                  'sku': 'SKU1',
                  'orders': 1,
                  'items': [
                    {'name': 'T-shirt', 'amount': 100},
                    {'name': 'Packing', 'amount': 5, 'on_return': true},
                  ],
                  'per_piece': 105,
                  'per_return': 5,
                },
                {'key': 'SKU2', 'name': 'Frock', 'sku': 'SKU2', 'orders': 1},
              ]
            : [],
      });

  @override
  Future<void> saveProduct(
    String channel,
    String key,
    String name,
    List<CostItem> items,
  ) async => saved.add((channel, key, name, items));

  @override
  Future<ChannelExpenses> expenses(
    String channel,
    Map<String, String> query,
  ) async {
    queries.add(query);
    return ChannelExpenses.fromJson(_expenses);
  }
}

Widget _app(_Fake fake, SalesChannel channel) => ProviderScope(
  overrides: [
    channelExpenseDatasourceProvider.overrideWithValue(fake),
    navModulesProvider.overrideWith((ref) async => const []),
    moduleAccessProvider.overrideWith(
      (ref, _) => const ModuleAccess(
        view: true,
        create: true,
        edit: true,
        delete: true,
      ),
    ),
  ],
  child: MaterialApp(home: ChannelExpensesPage(channel: channel)),
);

void _phone(WidgetTester tester, {double width = 390}) {
  tester.view.physicalSize = Size(width * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Meesho expenses: total, parts, set-costs nudge, orders', (
    tester,
  ) async {
    _phone(tester);
    final fake = _Fake();
    await tester.pumpWidget(_app(fake, SalesChannel.meesho));
    await tester.pumpAndSettle();

    expect(find.text('Meesho expenses'), findsOneWidget);
    expect(find.text('₹345.00'), findsOneWidget);
    expect(find.text('Set costs for 1 product'), findsOneWidget);
    expect(find.text('Where the money goes'), findsOneWidget);

    // The orders, below the cards.
    await tester.scrollUntilVisible(
      find.text('After payment file'),
      300,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    expect(find.text('Not set'), findsOneWidget);
    expect(find.text('Labour'), findsWidgets);

    // A month chip asks the server for that month only.
    await tester.drag(
      find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
      const Offset(0, 3000),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Oct 2026'));
    await tester.pumpAndSettle();
    expect(fake.queries.last['from'], '2026-10-01');
    expect(fake.queries.last['to'], '2026-10-31');
  });

  testWidgets('Product costs: edit one product and save (small phone)', (
    tester,
  ) async {
    _phone(tester, width: 360);
    final fake = _Fake();
    await tester.pumpWidget(_app(fake, SalesChannel.meesho));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Product costs'));
    await tester.pumpAndSettle();
    expect(find.text('Product costs'), findsWidgets);
    expect(find.text('Set costs'), findsOneWidget);

    // Frock has no costs: Product, Packing, Labour to start.
    await tester.tap(find.text('Frock').last);
    await tester.pumpAndSettle();
    expect(find.text('Costs per piece'), findsOneWidget);
    final amounts = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.prefixText == '₹ ',
    );
    expect(amounts, findsNWidgets(3));
    await tester.enterText(amounts.at(0), '100');
    await tester.enterText(amounts.at(1), '5');
    await tester.enterText(amounts.at(2), '5');
    await tester.pump();
    expect(find.text('₹110'), findsOneWidget);
    expect(find.text('₹10'), findsWidgets);

    await tester.tap(find.text('Save costs'));
    await tester.pumpAndSettle();
    expect(fake.saved, hasLength(1));
    final s = fake.saved.single;
    expect((s.$1, s.$2, s.$3), ('meesho', 'SKU2', 'Frock'));
    expect(
      [for (final i in s.$4) (i.name, i.amount, i.onReturn)],
      [
        ('Product', 100.0, false),
        ('Packing', 5.0, true),
        ('Labour', 5.0, true),
      ],
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Flipkart: products added by hand, orders coming soon', (
    tester,
  ) async {
    _phone(tester);
    final fake = _Fake();
    await tester.pumpWidget(_app(fake, SalesChannel.flipkart));
    await tester.pumpAndSettle();

    expect(find.text('Flipkart expenses'), findsOneWidget);
    expect(find.textContaining('coming soon'), findsOneWidget);
    await tester.tap(find.text('Add a product'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Product name'),
      'Cotton tee',
    );
    final amounts = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.prefixText == '₹ ',
    );
    await tester.enterText(amounts.at(0), '120');
    await tester.tap(find.text('Save costs'));
    await tester.pumpAndSettle();
    final s = fake.saved.single;
    expect((s.$1, s.$2, s.$3), ('flipkart', 'Cotton tee', 'Cotton tee'));
    // Packing and Labour were left blank: not saved.
    expect([for (final i in s.$4) (i.name, i.amount)], [('Product', 120.0)]);
  });
}
