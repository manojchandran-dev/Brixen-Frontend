import 'package:brixen/features/customers/domain/entities/customer.dart';
import 'package:brixen/features/customers/presentation/providers/customers_provider.dart';
import 'package:brixen/features/navigation/presentation/providers/nav_modules_provider.dart';
import 'package:brixen/features/permissions/presentation/providers/module_access_provider.dart';
import 'package:brixen/features/products/domain/entities/product.dart';
import 'package:brixen/features/products/presentation/providers/products_provider.dart';
import 'package:brixen/features/reports/presentation/company/sales_channel_reports.dart';
import 'package:brixen/features/reports/presentation/superadmin/report_date_range_sheet.dart';
import 'package:brixen/features/sales/channels/data/channel_datasource.dart';
import 'package:brixen/features/sales/channels/domain/channel_report.dart';
import 'package:brixen/features/sales/channels/presentation/channel_upload_sheet.dart';
import 'package:brixen/features/sales/channels/presentation/meesho_orders_view.dart';
import 'package:brixen/features/sales/domain/entities/sale.dart';
import 'package:brixen/features/sales/presentation/pages/sales_page.dart';
import 'package:brixen/features/sales/presentation/providers/sales_provider.dart';
import 'package:brixen/shared/providers/list_filter_options_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:brixen/shared/widgets/pill_segmented_control.dart';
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

class _Products extends ProductsNotifier {
  @override
  Future<List<Product>> build() async => const [];
}

class _Customers extends CustomersNotifier {
  @override
  Future<List<Customer>> build() async => const [];
}

final _orderRows = <Map<String, dynamic>>[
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
    // Only in a payment file: no size or state.
    'in_orders_file': false,
  },
  {
    'sub_order_no': '357000000011111111_1',
    'date': '2026-11-29',
    'product': 'Girls Cotton Frock',
    'size': '2-3Y',
    'state': 'Kerala',
    'is_ad': true,
    'status': 'Shipped',
    'payment': 'After delivery',
    'payment_date': null,
    'sale_price': 249,
    'meesho_pays': null,
  },
];

/// The orders API, in memory: search, status, payment, type, from/to, then
/// newest first and one page (offset/limit) — like the server.
class _FakeChannels extends ChannelDatasource {
  final List<Map<String, dynamic>> rows;
  final calls = <Map<String, String>>[];
  UploadSuggestions next;
  _FakeChannels(this.rows, {this.next = UploadSuggestions.none}) : super(Dio());

  int suggestionCalls = 0;

  @override
  Future<UploadSuggestions> suggestions(String channel, String today) async {
    suggestionCalls++;
    return next;
  }

  @override
  Future<ChannelOrdersPage> orders(
    String channel,
    Map<String, String> q,
  ) async {
    calls.add(q);
    final search = (q['search'] ?? '').toLowerCase();
    bool has(Object? v) => '${v ?? ''}'.toLowerCase().contains(search);
    final filtered = [
      for (final o in rows)
        if ((search.isEmpty ||
                has(o['sub_order_no']) ||
                has(o['product']) ||
                has(o['state'])) &&
            (q['status'] == null || o['status'] == q['status']) &&
            (q['payment'] == null || o['payment'] == q['payment']) &&
            (q['product'] == null || o['product'] == q['product']) &&
            (q['type'] != 'ad' || o['is_ad'] == true) &&
            (q['type'] != 'normal' || o['is_ad'] != true))
          o,
    ];
    final dated = [
      for (final o in filtered)
        if ((q['from'] == null ||
                (o['date'] as String).compareTo(q['from']!) >= 0) &&
            (q['to'] == null || (o['date'] as String).compareTo(q['to']!) <= 0))
          o,
    ]..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    final offset = int.parse(q['offset'] ?? '0');
    final limit = int.parse(q['limit'] ?? '10');
    final page = dated.skip(offset).take(limit).toList();
    return ChannelOrdersPage.fromJson({
      'empty': rows.isEmpty,
      'total': dated.length,
      'has_more': offset + page.length < dated.length,
      'counts': {'all': filtered.length, 'today': 0, 'week': 0, 'month': 0},
      'statuses': {for (final o in rows) o['status']}.toList(),
      'payments': {for (final o in rows) o['payment']}.toList(),
      'products': [
        for (final name in {for (final o in rows) o['product']})
          {
            'key': name,
            'product': name,
            'orders': rows.where((o) => o['product'] == name).length,
          },
      ],
      'orders': page,
    });
  }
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
    // In a Paid file but no Transaction ID yet: Meesho hasn't sent it.
    {
      'date': '2026-12-03',
      'status': 'processing',
      'orders': 1,
      'order_money': 316.73,
      'ads_cut': 100.56,
      'you_get': 216.17,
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
  'products': [
    {
      'sku': 'Dzx7ygjw',
      'key': 'Dzx7ygjw',
      'product': 'Kids Unisex Printed Daily Wear Shorts – Pack of 6',
      'orders': 12,
      'delivered': 8,
      'shipped': 1,
      'cancelled': 1,
      'rto': 1,
      'returned': 1,
      'ad_orders': 9,
      'sale_value': 3300,
      'meesho_pays': 2200.5,
    },
  ],
  'gst': {
    'sales': {'orders': 3, 'taxable': 900, 'tax': 45, 'invoice': 945},
    'returns': {'orders': 1, 'taxable': 300, 'tax': 15},
    'net_taxable': 600,
    'net_tax': 30,
    'by_rate': [
      {'rate': 5, 'orders': 3, 'taxable': 900, 'tax': 45},
    ],
    'by_state': [
      {'state': 'Kerala', 'orders': 2, 'taxable': 600, 'tax': 30},
    ],
  },
  'orders': _orderRows,
});

Widget _app(String? channel, {MeeshoReport? report, _FakeChannels? channels}) =>
    ProviderScope(
      overrides: [
        channelDatasourceProvider.overrideWithValue(
          channels ?? _FakeChannels(_orderRows),
        ),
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
        meeshoReportProvider.overrideWith((ref, query) async => report ?? _report),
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

// The page's own list (some report parts scroll sideways too).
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
  testWidgets('Own Sale is the default sub-module and shows the sales list', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(_app(null));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    // Each sub-module is its own page (picked in the menu): no tabs.
    expect(find.text('Own Sale'), findsOneWidget);
    expect(find.text('Bills and invoices you make'), findsOneWidget);
    expect(find.text('Meesho'), findsNothing);
    expect(find.text('₹9,450'), findsOneWidget);
    expect(find.text('Orders file'), findsNothing);
  });

  testWidgets(
    'Meesho: date tabs, search + filter sheet (status), numbered orders',
    (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app('meesho'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      // The charts are in Reports now; Own Sale's list isn't here either.
      expect(find.text('₹1,183.10'), findsNothing);
      expect(find.text('₹9,450'), findsNothing);

      // Date tabs on top.
      for (final t in ['All', 'Today', 'Week', 'Month', 'Custom']) {
        expect(find.text(t), findsOneWidget);
      }

      // Newest first, numbered: S.No 1 is the 29 Nov order.
      const newer = '11111111';
      const older = '92701763';
      expect(find.text(newer), findsOneWidget);
      expect(find.text(older), findsOneWidget);
      expect(
        tester.getTopLeft(find.text(newer)).dy,
        lessThan(tester.getTopLeft(find.text(older)).dy),
      );
      expect(find.text('You get · 9 Dec'), findsOneWidget);

      // An order only in a payment file says why size and state are empty.
      await tester.tap(find.widgetWithText(MeeshoOrderTile, older));
      await tester.pumpAndSettle();
      expect(find.text('Not uploaded'), findsNWidgets(2));
      expect(find.textContaining('only in a payment file'), findsOneWidget);
      expect(find.textContaining('covering 26 Nov 2026'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10)); // close the sheet
      await tester.pumpAndSettle();

      // Today: these orders are from November.
      await tester.tap(find.text('Today'));
      await tester.pump();
      expect(find.text('No orders match'), findsOneWidget);
      await tester.tap(find.text('All'));
      await tester.pump();
      await tester.ensureVisible(find.text('Custom'));
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      // Custom opens a date range bottom sheet.
      expect(find.byType(ReportDateRangeSheet), findsOneWidget);
      expect(find.text('Apply Range'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10)); // close it
      await tester.pumpAndSettle();
      expect(find.byType(ReportDateRangeSheet), findsNothing);
      expect(find.text(older), findsOneWidget);

      // Search.
      await tester.enterText(find.byType(TextField), 'nothing like this');
      // Search waits 350 ms after typing, then asks the server.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.text('No orders match'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '2701763');
      // Search waits 350 ms after typing, then asks the server.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(find.text(older), findsOneWidget);
      expect(find.text(newer), findsNothing);
      await tester.enterText(find.byType(TextField), '');
      // Search waits 350 ms after typing, then asks the server.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      // Filter opens a bottom sheet: order status, payment, order type.
      await tester.tap(find.byIcon(Icons.filter_list_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Filter orders'), findsOneWidget);
      // Products as rows with the whole name, no counts.
      expect(find.text('PRODUCT'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Kids Unisex Printed Daily Wear Shorts'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('…'), findsNothing);
      expect(find.text('ORDER STATUS'), findsOneWidget);
      expect(find.text('Delivered'), findsWidgets);
      expect(find.text('Ad orders'), findsOneWidget);
      await tester.tap(find.text('Shipped').last);
      await tester.tap(find.text('Apply filters'));
      await tester.pumpAndSettle();
      expect(find.text('Shipped orders'), findsOneWidget);
      expect(find.text(newer), findsOneWidget);
      expect(find.text(older), findsNothing);

      // + opens the one upload sheet, listing the files it takes.
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Upload Meesho files'), findsOneWidget);
      expect(find.text('Choose files'), findsOneWidget);
      for (final t in [
        'Orders',
        'Payments — Paid',
        'Payments — Upcoming',
        'Ads cost',
        'GST report',
      ]) {
        expect(find.text(t), findsOneWidget);
      }
      expect(find.textContaining('Last: 3 Dec'), findsOneWidget);
      expect(find.text('Not uploaded yet'), findsNWidgets(4));
      await tester.tapAt(const Offset(10, 10)); // close the sheet
      await tester.pumpAndSettle();

      // Tap an order = the detail sheet, with the full number to copy.
      await tester.tap(find.widgetWithText(MeeshoOrderTile, newer));
      await tester.pumpAndSettle();
      expect(find.text('357000000011111111_1'), findsOneWidget);
      expect(find.byTooltip('Copy order number'), findsOneWidget);
      // This one is in the Orders file: its size, and no note.
      expect(find.text('2-3Y'), findsWidgets);
      expect(find.textContaining('only in a payment file'), findsNothing);
      await tester.tapAt(const Offset(10, 10)); // close the sheet
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Orders load 10 at a time; the next 10 on scroll', (
    tester,
  ) async {
    _phone(tester);
    final channels = _FakeChannels([
      for (var i = 1; i <= 25; i++)
        {
          'sub_order_no': '3573519259927017${'$i'.padLeft(2, '0')}_1',
          'date': '2026-11-${'$i'.padLeft(2, '0')}',
          'product': 'Order $i',
          'is_ad': false,
          'status': 'Delivered',
          'payment': 'Paid',
          'sale_price': 207,
          'meesho_pays': 199.74,
        },
    ]);
    await tester.pumpWidget(_app('meesho', channels: channels));
    await tester.pump(const Duration(milliseconds: 300));
    // First request: 10 from the start, newest (25 Nov) first.
    expect(channels.calls.single['offset'], '0');
    expect(channels.calls.single['limit'], '10');
    expect(find.widgetWithText(MeeshoOrderTile, 'Order 25'), findsOneWidget);
    expect(find.text('All orders'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('All 25 orders shown'),
      400,
      scrollable: _vertical,
    );
    // Then 10 more, and the last 5.
    expect([for (final c in channels.calls) c['offset']], ['0', '10', '20']);
    expect(find.widgetWithText(MeeshoOrderTile, 'Order 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reports → Sales splits Own Sale / Meesho / Flipkart / Amazon', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          salesProvider.overrideWith(_Sales.new),
          productsProvider.overrideWith(_Products.new),
          meeshoReportProvider.overrideWith((ref, query) async => _report),
        ],
        child: const MaterialApp(home: Scaffold(body: SalesChannelReports())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    for (final t in ['Own Sale', 'Meesho', 'Flipkart', 'Amazon']) {
      expect(find.text(t), findsOneWidget);
    }
    await tester.tap(find.text('Meesho'));
    await tester.pumpAndSettle();
    // Numbers only: no "per pack" (products sell at different prices).
    expect(find.textContaining('per pack'), findsNothing);
    expect(find.textContaining('Left per'), findsNothing);
    // Sales only: order money on its tile and in "Where your money is";
    // no ads (they are in Reports → Expenses).
    // Received = what reached the bank (after Meesho took ads); order
    // money = received + dated + after delivery + kept for ads.
    expect(find.text('₹3,084.21'), findsNWidgets(2));
    expect(find.text('₹1,183.10'), findsNWidgets(2));
    expect(find.text('₹357.05'), findsNWidgets(2));
    expect(find.text('Kept by Meesho for ads'), findsOneWidget);
    // Tap Order money: where it is, adding up.
    await tester.tap(find.text('💰 Order money'));
    await tester.pumpAndSettle();
    expect(find.text('WHERE IT IS'), findsOneWidget);
    expect(find.text('Kept by Meesho for ads'), findsNWidgets(2));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    // Tap Received: each payment day.
    await tester.tap(find.text('✅ Received in bank'));
    await tester.pumpAndSettle();
    expect(find.text('EACH PAYMENT'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Where your money is'), findsOneWidget);
    expect(find.textContaining('You get'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('−₹58.86').first,
      300,
      scrollable: _vertical,
    );
    expect(find.textContaining('taken from your next payment'), findsOneWidget);
    // 3 Dec: in the Paid file but not sent yet -> Processing, not Received.
    expect(find.text('⌛ Processing'), findsOneWidget);
    expect(
      find.text('Processing · not sent yet · ads −₹100.56'),
      findsOneWidget,
    );
    // Bank payments by month: December (newest, upcoming) open, November
    // closed until tapped.
    expect(find.text('7 orders · ₹1,320.48'), findsNothing);
    await tester.ensureVisible(find.text('November 2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('November 2026'));
    await tester.pumpAndSettle();
    expect(find.text('7 orders · ₹1,320.48'), findsOneWidget);
    expect(find.text('Received · ads −₹760.93'), findsOneWidget);
    // Ad orders next to normal orders; no ads cost card.
    await tester.scrollUntilVisible(
      find.text('Ad orders'),
      300,
      scrollable: _vertical,
    );
    expect(find.text('Ad vs normal orders'), findsOneWidget);
    expect(find.text('Ads cost'), findsNothing);
    expect(find.text('ADS BY MONTH'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Orders by date'),
      300,
      scrollable: _vertical,
    );
    // The chart: Day / Week / Month, the busiest period, counts by status.
    await tester.scrollUntilVisible(
      find.textContaining('Busiest:'),
      200,
      scrollable: _vertical,
    );
    // Week / Month: the period tabs on top, and the chart's (found first).
    expect(find.text('Week'), findsNWidgets(2));
    expect(find.text('Delivered 1'), findsOneWidget);
    final chartMonth = find.descendant(
      of: find.byWidgetPredicate((w) => w is PillSegmentedControl<String>),
      matching: find.text('Month'),
    );
    await tester.ensureVisible(chartMonth);
    await tester.pumpAndSettle();
    await tester.tap(chartMonth);
    await tester.pumpAndSettle();
    expect(find.text('Nov 26'), findsOneWidget);
    // Orders by product (SKU), with how they ended.
    await tester.scrollUntilVisible(
      find.text('SKU Dzx7ygjw · 9 ad orders'),
      300,
      scrollable: _vertical,
    );
    expect(find.text('1 Returned'), findsOneWidget);
    expect(find.text('8 Delivered'), findsOneWidget);
    expect(find.text('Top size'), findsNothing); // no sizes in the fixture
    // Charts and numbers only: no order cards in the report.
    expect(find.byType(MeeshoOrderTile), findsNothing);
    // GST from the GST report, by rate and state.
    await tester.scrollUntilVisible(
      find.text('Net GST'),
      300,
      scrollable: _vertical,
    );
    expect(find.text('5% GST'), findsOneWidget);
    expect(find.text('Kerala'), findsOneWidget);
    // No upload button and no order list in Reports.
    expect(find.text('Upload files'), findsNothing);
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.text('Amazon'));
    await tester.pumpAndSettle();
    expect(
      find.text('Coming soon — upload support will be added'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Meesho fits a small phone (360 wide), sheets included', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app('meesho'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('92701763'), findsOneWidget);
    expect(find.text('Ordered 26 Nov 2026'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.filter_list_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Filter orders'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Choose files'), findsOneWidget);
    // The last kind scrolls into view on a short phone.
    await tester.scrollUntilVisible(
      find.text('GST report'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Suggest what to upload: only on tap, grouped by file with month chips',
    (tester) async {
      _phone(tester);
      UploadSuggestion s(String kind, String month, int count, String title) =>
          UploadSuggestion.fromJson({
            'kind': kind,
            'month': month,
            'count': count,
            'title': title,
            'reason': 'Because.',
          });
      final channels = _FakeChannels(
        _orderRows,
        next: UploadSuggestions([
          s('orders', '2026-05', 15, 'Upload the Orders file for May 2026'),
          s('orders', '2026-06', 2, 'Upload the Orders file for June 2026'),
          s('gst', '2026-11', 12, 'Upload the GST report for November 2026'),
        ], 3),
      );
      await tester.pumpWidget(_app('meesho', channels: channels));
      await tester.pumpAndSettle();
      // Nothing on the order list.
      expect(find.textContaining('Upload the Orders file'), findsNothing);

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      // Not checked until asked.
      expect(channels.suggestionCalls, 0);
      expect(find.text('What to upload next'), findsNothing);
      await tester.tap(find.text('Suggest what to upload'));
      await tester.pumpAndSettle();
      expect(channels.suggestionCalls, 1);
      expect(find.text('What to upload next'), findsOneWidget);
      // Orders for two months: one item, a chip per month with its orders.
      expect(find.text('1. Upload the Orders for 2 months'), findsOneWidget);
      expect(find.text('May 2026 · 15'), findsOneWidget);
      expect(find.text('Jun 2026 · 2'), findsOneWidget);
      // One month: its own title and reason.
      expect(
        find.text('2. Upload the GST report for November 2026'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Nothing missing: "all caught up" once asked', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('meesho'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('All caught up'), findsNothing);
    await tester.tap(find.text('Suggest what to upload'));
    await tester.pumpAndSettle();
    expect(find.textContaining('All caught up'), findsOneWidget);
  });

  testWidgets('No product chips on the list; Product filter picks one', (
    tester,
  ) async {
    _phone(tester);
    final channels = _FakeChannels(_orderRows);
    await tester.pumpWidget(_app('meesho', channels: channels));
    await tester.pumpAndSettle();
    expect(find.text('All products'), findsNothing);
    await tester.tap(find.byIcon(Icons.filter_list_rounded));
    await tester.pumpAndSettle();
    final row = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('Girls Cotton Frock'),
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(channels.calls.last['product'], 'Girls Cotton Frock');
    expect(
      find.widgetWithText(
        MeeshoOrderTile,
        'Kids Unisex Printed Daily Wear Shorts',
      ),
      findsNothing,
    );
  });

  test('upload preview: dates from the file name', () {
    // Through the preview's helper, via a Paid file's name.
    expect(
      describeFileDates(
        '3777222_SP_ORDER_ADS_REFERRAL_PAYMENT_FILE_PREVIOUS_PAYMENT_2026-12-01_2026-12-04.xlsx',
      ),
      '1 Dec – 4 Dec 2026',
    );
    expect(
      describeFileDates('x_OUTSTANDING_PAYMENT_2026-12-03.xlsx'),
      'As of 3 Dec 2026',
    );
    expect(describeFileDates('tcs_sales.xlsx'), isNull);
  });

  testWidgets('Empty Meesho report asks for the orders file', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('meesho', channels: _FakeChannels(const [])));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(
      find.text('Upload your Meesho orders file to start.'),
      300,
      scrollable: _vertical,
    );
    expect(find.text('Upload files'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('upload preview says how many rows are already saved', () {
    final again = UploadResult.fromJson({
      'kind': 'orders',
      'file_name': 'Orders.csv',
      'rows_found': 18,
      'already_saved': 18,
      'new_rows': 0,
      'bad_rows': [],
    });
    expect(again.alreadySaved, 18);
    expect(again.newRows, 0);
    // An older server doesn't send them.
    final old = UploadResult.fromJson({'kind': 'orders', 'rows_found': 2});
    expect(old.alreadySaved, isNull);
    expect(old.newRows, isNull);
  });

  test('one upload: each file says what it was read as, or why not', () {
    final ok = ChannelFileResult.fromJson({
      'file_name': 'gst_sales.xlsx',
      'from_zip': 'gst_report.zip',
      'kind': 'gst',
      'rows_found': 3,
      'bad_rows': [],
    });
    expect(ok.ok, isTrue);
    expect(ok.kind, 'gst');
    expect(ok.fromZip, 'gst_report.zip');
    expect(ok.result?.rowsFound, 3);
    final bad = ChannelFileResult.fromJson({
      'file_name': 'notes.csv',
      'error': 'We couldn\x27t tell what this file is.',
    });
    expect(bad.ok, isFalse);
    expect(bad.kind, isNull);
    expect(bad.result, isNull);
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
      expect(find.text('Orders'), findsNothing);
      // Nothing to upload yet: no +.
      expect(find.byIcon(Icons.add_rounded), findsNothing);
    }
  });
}
