import 'package:brixen/features/expenses/channels/data/channel_expense_datasource.dart';
import 'package:brixen/features/expenses/channels/domain/channel_expenses.dart';
import 'package:brixen/features/expenses/channels/presentation/channel_expenses_page.dart';
import 'package:brixen/features/expenses/channels/presentation/channel_money_report.dart';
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
    'sales': 600,
    'payout': 450,
    'sold_orders': 2,
    'profit': 255,
    'charges_waiting': 0,
    'uncosted_products': 1,
    'uncosted_orders': 1,
    'returned_orders': 1,
  },
  'breakdown': [
    {
      'name': 'T-shirt',
      'kind': 'product',
      'amount': 100,
      'products': [
        {
          'key': 'SKU1',
          'product': 'Kids tee',
          'each': 100,
          'sold_pieces': 1,
          'returned_pieces': 0,
          'amount': 100,
        },
      ],
    },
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
      'sales': 300,
      'profit': -45,
    },
    {
      'month': '2026-10',
      'orders': 1,
      'product_cost': 0,
      'charges': 0,
      'ads': 0,
      'total': 0,
      'sales': 300,
      'profit': 300,
    },
  ],
  'by_product': [
    {
      'key': 'SKU2',
      'product': 'Frock | Pack of 2 | Cotton',
      'orders': 1,
      'returned': 0,
      'has_cost': false,
      'sales': 300,
      'product_cost': 0,
      'charges': 0,
      'profit': 300,
    },
    {
      'key': 'SKU1',
      'product': 'Kids tee',
      'orders': 2,
      'returned': 1,
      'has_cost': true,
      'sales': 300,
      'product_cost': 120,
      'charges': 150,
      'profit': 30,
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

Widget _app(_Fake fake, SalesChannel channel, {Widget? home}) => ProviderScope(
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
  child: MaterialApp(home: home ?? ChannelExpensesPage(channel: channel)),
);

void _phone(WidgetTester tester, {double width = 390}) {
  tester.view.physicalSize = Size(width * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Expenses → Meesho: product costs only, no order list', (
    tester,
  ) async {
    _phone(tester);
    final fake = _Fake();
    await tester.pumpWidget(_app(fake, SalesChannel.meesho));
    await tester.pumpAndSettle();

    expect(find.text('Meesho expenses'), findsOneWidget);
    expect(find.text('Kids tee'), findsOneWidget);
    expect(find.text('1 of 2 products costed'), findsOneWidget);
    // Kids tee's costs, each with its amount; Packing is lost on return.
    expect(find.text('T-shirt'), findsOneWidget);
    expect(find.text('on return'), findsOneWidget);
    expect(find.text('₹105'), findsWidgets);
    await tester.scrollUntilVisible(
      find.textContaining('Reports → Expenses'),
      300,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    expect(find.text('Set costs'), findsOneWidget);
    // No orders and no totals here.
    expect(fake.queries, isEmpty);
    expect(find.text('Orders'), findsNothing);
  });

  testWidgets('Reports → Expenses (Meesho): numbers and charts, Week/Month/All', (
    tester,
  ) async {
    _phone(tester);
    final fake = _Fake();
    await tester.pumpWidget(
      _app(
        fake,
        SalesChannel.meesho,
        home: const Scaffold(
          body: ChannelMoneyReport(channel: SalesChannel.meesho),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The Own-style summary tiles.
    expect(find.text('Total expenses'), findsOneWidget);
    expect(find.text('₹345'), findsOneWidget);
    expect(find.text('Set costs for 1 product'), findsOneWidget);
    expect(find.text('Where the money goes'), findsOneWidget);
    // Tap a tile: a sheet with how it adds up.
    await tester.tap(find.text('Total expenses'));
    await tester.pumpAndSettle();
    expect(find.text("HOW IT'S WORKED OUT"), findsOneWidget);
    expect(find.text('₹345.00'), findsWidgets);
    expect(find.text('Meesho charges'), findsWidgets);
    await tester.tapAt(const Offset(10, 10)); // close
    await tester.pumpAndSettle();
    // Tap a cost row: each product, pieces × cost.
    await tester.ensureVisible(find.text('T-shirt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('T-shirt'));
    await tester.pumpAndSettle();
    expect(find.text('Kids tee'), findsWidgets);
    expect(find.text('1 piece × ₹100.00'), findsOneWidget);
    expect(find.text('1 × ₹100.00'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    // Numbers only: the server is asked for no order list.
    expect(fake.queries.last['limit'], '0');

    // Month (the default) is the last 30 days, up to today.
    final now = DateTime.now();
    String day(DateTime d) =>
        '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
    expect(fake.queries.last['to'], day(now));
    expect(
      fake.queries.last['from'],
      day(DateTime(now.year, now.month, now.day - 29)),
    );
    // All: no dates.
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(fake.queries.last.containsKey('from'), isFalse);
    expect(fake.queries.last.containsKey('to'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reports → Profit (Meesho): sales − expenses, by product', (
    tester,
  ) async {
    _phone(tester, width: 360);
    final fake = _Fake();
    await tester.pumpWidget(
      _app(
        fake,
        SalesChannel.meesho,
        home: const Scaffold(
          body: ChannelMoneyReport(channel: SalesChannel.meesho, profit: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Four tiles: net sales 450 (what Meesho pays: 600 − its charges 150)
    // − total costs 195 (products 120 + ads 75) = net profit 255, and the
    // RTO / returns. Delivered orders, not delivered + shipped.
    expect(find.text('Net sales · 2 delivered'), findsOneWidget);
    expect(find.text('₹450'), findsOneWidget);
    expect(find.text('Total costs'), findsWidgets); // tile + statement
    expect(find.text('₹195'), findsOneWidget);
    expect(find.text('Net profit · 56.7%'), findsOneWidget);
    expect(find.text('₹255'), findsOneWidget);
    expect(find.text('RTO / returns'), findsWidgets); // tile + statement
    expect(find.text('= In hand after ads'), findsNothing);
    // Net sales: sale price − Meesho charges.
    await tester.tap(find.text('Net sales · 2 delivered'));
    await tester.pumpAndSettle();
    expect(find.text('Sale price'), findsOneWidget);
    expect(find.text('₹600.00'), findsOneWidget);
    expect(find.text('₹450.00'), findsWidgets);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    // The statement: sales, product costs, Meesho's charges, ads.
    final list0 = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Profit & loss statement'),
      200,
      scrollable: list0,
    );
    expect(find.text('₹450.00'), findsWidgets); // net sales
    await tester.scrollUntilVisible(
      find.text('Gross profit'),
      200,
      scrollable: list0,
    );
    expect(find.text('₹330.00'), findsOneWidget); // gross profit
    await tester.scrollUntilVisible(
      find.text('Net profit'),
      200,
      scrollable: list0,
    );
    expect(find.text('− ₹100.00'), findsOneWidget); // T-shirt
    expect(find.text('− ₹195.00'), findsOneWidget); // Total costs

    final list = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Profit by product'),
      300,
      scrollable: list,
    );
    await tester.scrollUntilVisible(find.text('Frock'), 300, scrollable: list);
    // The short name; costs missing are flagged.
    expect(find.text('Product costs not set'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Product costs: edit one product and save (small phone)', (
    tester,
  ) async {
    _phone(tester, width: 360);
    final fake = _Fake();
    await tester.pumpWidget(_app(fake, SalesChannel.meesho));
    await tester.pumpAndSettle();

    // Frock has no costs: Product, Packing, Labour to start.
    await tester.scrollUntilVisible(
      find.text('Set costs'),
      300,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    // Clear of the floating bottom bar.
    await tester.drag(
      find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set costs'));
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
