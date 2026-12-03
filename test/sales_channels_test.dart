import 'package:brixen/features/customers/domain/entities/customer.dart';
import 'package:brixen/features/customers/presentation/providers/customers_provider.dart';
import 'package:brixen/features/navigation/presentation/providers/nav_modules_provider.dart';
import 'package:brixen/features/permissions/presentation/providers/module_access_provider.dart';
import 'package:brixen/features/sales/channels/data/channel_datasource.dart';
import 'package:brixen/features/sales/channels/domain/channel_report.dart';
import 'package:brixen/features/sales/domain/entities/sale.dart';
import 'package:brixen/features/sales/presentation/pages/sales_page.dart';
import 'package:brixen/features/sales/presentation/providers/sales_provider.dart';
import 'package:brixen/shared/providers/list_filter_options_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Sales extends SalesNotifier {
  @override
  Future<List<Sale>> build() async => [
    Sale(
      id: 's1',
      customerName: 'Fathima Beevi',
      billDate: DateTime(2026, 9, 22),
      invoiceType: 'Tax Invoice',
      subtotal: 9450,
      taxAmount: 0,
      totalAmount: 9450,
      paymentStatus: 'Paid',
      amountPaid: 9450,
      createdAt: DateTime(2026, 9, 22),
    ),
  ];
}

class _Customers extends CustomersNotifier {
  @override
  Future<List<Customer>> build() async => const [];
}

// A report as the server sends it (shape of GET /sales/channels/meesho/report).
final _report = MeeshoReport.fromJson({
  'empty': false,
  'summary': {'ads_share': 34, 'left_per_pack': 146.09},
  'kpis': {
    'received': 1183.1,
    'coming_soon': 357.05,
    'after_delivery': 505.09,
    'ads_cut': 1038.97,
    'orders': 19,
    'delivered': 12,
    'order_money': 3084.21,
    'left_per_pack': 146.09,
  },
  'bank_payments': [
    {
      'date': '2026-11-25',
      'status': 'received',
      'orders': 7,
      'order_money': 1320.48,
      'ads_cut': 760.93,
      'you_get': 559.55,
    },
    {
      'date': '2026-12-04',
      'status': 'upcoming',
      'orders': 0,
      'order_money': 0,
      'ads_cut': 58.86,
      'you_get': -58.86,
    },
  ],
  'status_counts': {'Delivered': 12, 'Shipped': 2, 'Cancelled': 3, 'RTO': 2},
  'orders_by_date': [
    {
      'date': '2026-11-26',
      'Delivered': 1,
      'Shipped': 0,
      'Cancelled': 0,
      'RTO': 0,
      'Needs check': 0,
    },
  ],
  'rto': {
    'orders': 2,
    'sales_lost': 330,
    'meesho_charge': 0,
    'ad_waste_estimate': 122.23,
    'list': [],
  },
  'ad_vs_normal': [
    {'type': 'Ad orders', 'orders': 17, 'delivered': 10, 'meesho_pays': 2500},
    {
      'type': 'Normal orders',
      'orders': 2,
      'delivered': 2,
      'meesho_pays': 584.21,
    },
  ],
  'orders': [
    {
      'sub_order_no': '357351925992701763_1',
      'date': '2026-11-26',
      'product': 'Kids Unisex Printed Daily Wear Shorts',
      'size': null,
      'state': null,
      'is_ad': false,
      'status': 'Delivered',
      'payment': 'Scheduled',
      'payment_date': '2026-12-09',
      'sale_price': 207,
      'meesho_pays': 199.74,
    },
  ],
});

Widget _app(String? channel, {MeeshoReport? report}) => ProviderScope(
  overrides: [
    salesProvider.overrideWith(_Sales.new),
    customersProvider.overrideWith(_Customers.new),
    navModulesProvider.overrideWith((ref) async => const []),
    listFilterOptionsProvider.overrideWith((ref, _) async => const {}),
    moduleAccessProvider.overrideWith(
      (ref, _) => const ModuleAccess(
        view: true,
        create: true,
        edit: true,
        delete: true,
      ),
    ),
    meeshoReportProvider.overrideWith((ref) async => report ?? _report),
    channelUploadsProvider.overrideWith(
      (ref, _) async => {
        'orders': LastUpload.fromJson({
          'file_name': 'Orders.csv',
          'rows_saved': 18,
          'rows_skipped': 0,
          'uploaded_at': '2026-12-03T10:00:00Z',
        }),
        'paid': null,
        'upcoming': null,
      },
    ),
  ],
  child: MaterialApp(home: SalesPage(channel: channel)),
);

// The page's own list (the report's tables scroll sideways too).
final _vertical = find
    .byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    )
    .first;

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Own Sale is the default tab and shows the sales list', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_app(null));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    for (final t in ['Own Sale', 'Meesho', 'Flipkart', 'Amazon']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text('₹9,450'), findsOneWidget);
    expect(find.text('Orders file'), findsNothing);
  });

  testWidgets('Meesho tab: three upload cards, summary and money in paise', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_app('meesho'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('Orders file'), findsOneWidget);
    expect(find.text('Payment file — Paid'), findsOneWidget);
    expect(find.text('Payment file — Upcoming'), findsOneWidget);
    expect(find.text('Not uploaded yet'), findsNWidgets(2));
    expect(find.textContaining('Last uploaded: 3 Dec 2026'), findsOneWidget);
    expect(
      find.textContaining('Ads took 34% of your order money'),
      findsOneWidget,
    );
    expect(find.textContaining('leaves you ₹146.09'), findsOneWidget);
    expect(find.text('₹1,183.10'), findsOneWidget);
    expect(find.text('₹357.05'), findsOneWidget);
    // Own Sale's list and + button aren't on this tab.
    expect(find.text('₹9,450'), findsNothing);
    expect(find.byIcon(Icons.add_rounded), findsNothing);

    await tester.scrollUntilVisible(
      find.text('−₹58.86').first,
      300,
      scrollable: _vertical,
    );
    expect(find.text('25 Nov 2026'), findsOneWidget);
    expect(find.textContaining('taken from your next payment'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('All orders'),
      300,
      scrollable: _vertical,
    );
    expect(find.text('…92701763'), findsOneWidget); // last 8 digits
    expect(tester.takeException(), isNull);
  });

  testWidgets('Empty Meesho report asks for the orders file', (tester) async {
    _phone(tester);
    await tester.pumpWidget(
      _app('meesho', report: MeeshoReport.fromJson({'empty': true})),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(
      find.text('Upload your Meesho orders file to start.'),
      300,
      scrollable: _vertical,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Flipkart and Amazon are coming soon', (tester) async {
    _phone(tester);
    for (final c in ['flipkart', 'amazon']) {
      await tester.pumpWidget(_app(c));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('Coming soon — upload support will be added'),
        findsOneWidget,
      );
      expect(find.text('Orders file'), findsNothing);
    }
  });
}
