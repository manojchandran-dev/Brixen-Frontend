import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../reports/presentation/superadmin/report_kit.dart';
import '../domain/channel_report.dart';
import 'meesho_orders_view.dart';
import 'meesho_style.dart';

/// The Meesho report: a one-line summary, money KPIs, bank payments by date,
/// order status, orders by date, RTO loss and ad vs normal orders — as
/// cards, for a phone. The order list is on the Sales page (MeeshoOrdersView). [onUpload] opens the upload sheet.
class MeeshoReportView extends StatelessWidget {
  final MeeshoReport report;
  final VoidCallback? onUpload;
  const MeeshoReportView({super.key, required this.report, this.onUpload});

  @override
  Widget build(BuildContext context) {
    final r = report;
    if (r.empty) return _Empty(onUpload: onUpload);
    const gap = SizedBox(height: 14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (r.adsShare != null && r.leftPerPack != null)
          _SummaryLine(adsShare: r.adsShare!, leftPerPack: r.leftPerPack!),
        gap,
        ReportSummary([
          ReportStat(
            Icons.account_balance_rounded,
            '✅ Received in bank',
            rupeesPaise(r.received),
            AppColors.positiveDeep,
            allTime: true,
          ),
          ReportStat(
            Icons.schedule_rounded,
            '⏳ Coming soon',
            rupeesPaise(r.comingSoon),
            AppColors.brand,
            allTime: true,
          ),
          ReportStat(
            Icons.local_shipping_rounded,
            '🚚 After delivery',
            rupeesPaise(r.afterDelivery),
            AppColors.accentTeal,
            allTime: true,
          ),
          ReportStat(
            Icons.campaign_rounded,
            '📢 Ads cut',
            rupeesPaise(r.adsCut),
            AppColors.dangerFill,
            allTime: true,
          ),
          ReportStat(
            Icons.inventory_2_rounded,
            '📦 Orders · ${r.delivered} delivered',
            '${r.orders}',
            AppColors.brandDeep,
            allTime: true,
          ),
          ReportStat(
            Icons.savings_rounded,
            'Left per pack',
            r.leftPerPack == null ? '—' : rupeesPaise(r.leftPerPack!),
            AppColors.accentIndigo,
            allTime: true,
          ),
        ]),
        gap,
        ReportCard(
          title: 'Bank payments',
          caption: 'Order money less ads, per payment date',
          allTime: true,
          child: r.bank.isEmpty
              ? const ReportEmpty('Upload a payment file to see payments')
              : _BankPayments(r.bank),
        ),
        gap,
        ReportCard(
          title: 'Order status',
          caption: '${r.orders} orders',
          allTime: true,
          child: _StatusBars(r.statusCounts),
        ),
        gap,
        ReportCard(
          title: 'Orders by date',
          caption: 'Per day, by status',
          allTime: true,
          child: _StackedDays(r.ordersByDate),
        ),
        if (r.products.isNotEmpty) ...[gap, _ProductsCard(r.products)],
        if (r.sizes.isNotEmpty) ...[
          gap,
          _SizesCard(r.sizes, missing: r.sizesMissing),
        ],
        gap,
        _RtoCard(r),
        gap,
        ReportCard(
          title: 'Ad orders vs normal orders',
          allTime: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, t) in r.adVsNormal.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _TypeTile(
                    t,
                    i == 0 ? AppColors.accentViolet : AppColors.brand,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (r.gst != null) ...[gap, _GstCard(r.gst!)],
      ],
    );
  }
}

/// GST from Meesho's GST report: sales, returns, net tax, by rate and by state.
class _GstCard extends StatelessWidget {
  final MeeshoGst g;
  const _GstCard(this.g);

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, String value, Color color) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
    Widget heading(String t) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(
        t,
        style: TextStyle(
          color: AppColors.textHint,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
    Widget row(GstGroup x) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              x.label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            '${x.orders} · ',
            style: TextStyle(color: AppColors.textHint, fontSize: 11.5),
          ),
          Text(
            '${rupeesPaise(x.taxable)} + ${rupeesPaise(x.tax)}',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
    return ReportCard(
      title: 'GST',
      caption: 'From the GST report files',
      allTime: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              stat(
                'Sales · ${g.salesOrders}',
                rupeesPaise(g.taxable),
                AppColors.brand,
              ),
              const SizedBox(width: 8),
              stat('GST on sales', rupeesPaise(g.tax), AppColors.brand),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              stat(
                'Returns · ${g.returnsOrders}',
                rupeesPaise(g.returnsTaxable),
                AppColors.dangerFill,
              ),
              const SizedBox(width: 8),
              stat(
                'GST on returns',
                rupeesPaise(g.returnsTax),
                AppColors.dangerFill,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              stat(
                'Net taxable',
                rupeesPaise(g.netTaxable),
                AppColors.positiveDeep,
              ),
              const SizedBox(width: 8),
              stat('Net GST', rupeesPaise(g.netTax), AppColors.positiveDeep),
            ],
          ),
          if (g.byRate.isNotEmpty) ...[
            heading('BY GST RATE · ORDERS · TAXABLE + TAX'),
            for (final x in g.byRate) row(x),
          ],
          if (g.byState.isNotEmpty) ...[
            heading('TOP STATES'),
            for (final x in g.byState) row(x),
          ],
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final VoidCallback? onUpload;
  const _Empty({this.onUpload});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: AppColors.brand.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.cloud_upload_rounded,
            size: 32,
            color: AppColors.brand,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Upload your Meesho orders file to start.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Then add the payment, ads and GST files — all in one upload — to '
          'see your bank money, ads, RTO loss and GST.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
        ),
        if (onUpload != null) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onUpload,
            icon: const Icon(Icons.upload_rounded, size: 18),
            label: const Text('Upload files'),
          ),
        ],
      ],
    ),
  );
}

class _SummaryLine extends StatelessWidget {
  final int adsShare;
  final double leftPerPack;
  const _SummaryLine({required this.adsShare, required this.leftPerPack});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: AppColors.accentGradient(AppColors.brandDeep),
      ),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Text(
      'Ads took $adsShare% of your order money. After Meesho\'s deductions '
      'and ads, each pack sold leaves you ${rupeesPaise(leftPerPack)} before your '
      'making cost.',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        height: 1.4,
      ),
    ),
  );
}

/// Bank payments, short: received / upcoming totals on top, then one section
/// per month (newest first) that opens and closes; the newest month and any
/// month with upcoming money start open. Each payment is one compact row.
class _BankPayments extends StatefulWidget {
  final List<BankDay> days;
  const _BankPayments(this.days);

  @override
  State<_BankPayments> createState() => _BankPaymentsState();
}

class _BankPaymentsState extends State<_BankPayments> {
  static final _monthFmt = DateFormat('MMMM yyyy');
  late final Set<String> _open;

  /// Month (YYYY-MM) → its days, newest month and day first.
  late final List<(String, List<BankDay>)> _months;

  @override
  void initState() {
    super.initState();
    final byMonth = <String, List<BankDay>>{};
    for (final d in widget.days) {
      byMonth.putIfAbsent(d.date.substring(0, 7), () => []).add(d);
    }
    _months = [
      for (final e in byMonth.entries)
        (e.key, [...e.value]..sort((a, b) => b.date.compareTo(a.date))),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    _open = {
      if (_months.isNotEmpty) _months.first.$1,
      for (final m in _months)
        if (m.$2.any((d) => !d.received)) m.$1,
    };
  }

  @override
  Widget build(BuildContext context) {
    double total(bool received) => widget.days
        .where((d) => d.received == received)
        .fold(0.0, (a, d) => a + d.youGet);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _BankTotal('✅ Received', total(true), AppColors.positiveDeep),
            const SizedBox(width: 8),
            _BankTotal('⏳ Upcoming', total(false), AppColors.brand),
          ],
        ),
        const SizedBox(height: 10),
        for (final (month, days) in _months)
          _monthSection(month, days, _open.contains(month)),
        if (widget.days.any((d) => d.youGet < 0))
          const ReportNote('A negative day is taken from your next payment.'),
      ],
    );
  }

  Widget _monthSection(String month, List<BankDay> days, bool open) {
    final sum = days.fold<double>(0, (a, d) => a + d.youGet);
    final upcoming = days.any((d) => !d.received);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () =>
                setState(() => open ? _open.remove(month) : _open.add(month)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _monthFmt.format(DateTime.parse('$month-01')),
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          '${days.length} payment${days.length == 1 ? '' : 's'}'
                          '${upcoming ? ' · some upcoming' : ''}',
                          style: TextStyle(
                            color: upcoming
                                ? AppColors.brand
                                : AppColors.textHint,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    rupeesPaise(sum),
                    style: TextStyle(
                      color: sum < 0 ? AppColors.dangerFill : AppColors.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Icon(
                    open
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppColors.textHint,
                  ),
                ],
              ),
            ),
          ),
          if (open) ...[
            Divider(height: 1, color: AppColors.border),
            for (final (i, d) in days.indexed) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  indent: 12,
                  endIndent: 12,
                  color: AppColors.border.withValues(alpha: 0.6),
                ),
              _BankRow(d),
            ],
          ],
        ],
      ),
    );
  }
}

class _BankTotal extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _BankTotal(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            rupeesPaise(value),
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    ),
  );
}

/// One payment date in one line: the day, its orders and ads, what you get
/// and a received / upcoming mark.
class _BankRow extends StatelessWidget {
  final BankDay d;
  const _BankRow(this.d);

  @override
  Widget build(BuildContext context) {
    final color = d.received ? AppColors.positiveDeep : AppColors.brand;
    final day = DateTime.parse(d.date);
    final ads = d.adsCut > 0 ? ' · ads −${rupeesPaise(d.adsCut)}' : '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          // The day as a small calendar tile.
          Container(
            width: 38,
            padding: const EdgeInsets.symmetric(vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Column(
              children: [
                Text(
                  '${day.day}',
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                Text(
                  DateFormat('MMM').format(day),
                  style: TextStyle(
                    color: color,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.orders == 0
                      ? 'Ads only'
                      : '${d.orders} order${d.orders == 1 ? '' : 's'} · '
                            '${rupeesPaise(d.orderMoney)}',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${d.received ? 'Received' : 'Upcoming'}$ads',
                  style: TextStyle(color: AppColors.textHint, fontSize: 11),
                ),
              ],
            ),
          ),
          Text(
            rupeesPaise(d.youGet),
            style: TextStyle(
              color: d.youGet < 0 ? AppColors.dangerFill : AppColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            d.received ? Icons.check_circle_rounded : Icons.schedule_rounded,
            size: 16,
            color: color,
          ),
        ],
      ),
    );
  }
}

class _StatusBars extends StatelessWidget {
  final Map<String, int> counts;
  const _StatusBars(this.counts);

  @override
  Widget build(BuildContext context) {
    final max = counts.values.fold<int>(1, (a, b) => b > a ? b : a);
    return Column(
      children: [
        for (final e in counts.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 92,
                  child: Text(
                    e.key,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        height: 16,
                        width: e.value == 0 ? 4 : c.maxWidth * e.value / max,
                        decoration: BoxDecoration(
                          color: meeshoStatusColor(e.key),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 34,
                  child: Text(
                    '${e.value}',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One stacked bar per day, a segment per status.
class _StackedDays extends StatelessWidget {
  final List<Map<String, dynamic>> days;
  const _StackedDays(this.days);

  static const _order = [
    'Delivered',
    'Shipped',
    'Cancelled',
    'RTO',
    'Returned',
    'Needs check',
  ];

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return const ReportEmpty('No orders yet');
    int total(Map<String, dynamic> d) =>
        _order.fold(0, (a, s) => a + ((d[s] as num?)?.toInt() ?? 0));
    final max = days.fold<int>(1, (a, d) => total(d) > a ? total(d) : a);
    const h = 120.0;
    final used = {
      for (final s in _order)
        if (days.any((d) => ((d[s] as num?) ?? 0) > 0)) s,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final d in days)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${total(d)}',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      SizedBox(
                        height: h,
                        width: 22,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            for (final s in _order.reversed)
                              if (((d[s] as num?) ?? 0) > 0)
                                Container(
                                  height: h * (d[s] as num) / max,
                                  decoration: BoxDecoration(
                                    color: meeshoStatusColor(s),
                                    border: Border.all(
                                      color: AppColors.surface,
                                      width: 0.5,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        DateFormat(
                          'd MMM',
                        ).format(DateTime.parse('${d['date']}')),
                        style: TextStyle(
                          color: AppColors.textHint,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final s in used)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: meeshoStatusColor(s),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    s,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// Orders split by product (SKU): how many, how they ended, and the money.
class _ProductsCard extends StatelessWidget {
  final List<ProductRow> products;
  const _ProductsCard(this.products);

  @override
  Widget build(BuildContext context) {
    final max = products.fold<int>(1, (a, p) => p.orders > a ? p.orders : a);
    final n = products.length;
    return ReportCard(
      title: 'Products',
      caption: '$n product${n == 1 ? '' : 's'} · orders by product',
      allTime: true,
      child: Column(
        children: [
          for (final (i, p) in products.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            _ProductTile(p, max),
          ],
        ],
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  final ProductRow p;
  final int max;
  const _ProductTile(this.p, this.max);

  @override
  Widget build(BuildContext context) {
    final parts = [
      ('Delivered', p.delivered),
      ('Shipped', p.shipped),
      ('Cancelled', p.cancelled),
      ('RTO', p.rto),
      ('Returned', p.returned),
    ].where((e) => e.$2 > 0).toList();
    Widget money(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: AppColors.textHint, fontSize: 10.5),
          ),
          Text(
            value,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
    final ads = p.adOrders == 0
        ? ''
        : ' · ${p.adOrders} ad order${p.adOrders == 1 ? '' : 's'}';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border(left: BorderSide(color: AppColors.brand, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  p.name,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${p.orders}',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'orders',
                    style: TextStyle(color: AppColors.textHint, fontSize: 10.5),
                  ),
                ],
              ),
            ],
          ),
          if (p.sku != null) ...[
            const SizedBox(height: 2),
            Text(
              'SKU ${p.sku}$ads',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
            ),
          ],
          const SizedBox(height: 8),
          // The bar's length is the product's orders; split by status.
          LayoutBuilder(
            builder: (context, c) => ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: c.maxWidth * p.orders / max,
                height: 10,
                child: Row(
                  children: [
                    for (final e in parts)
                      Expanded(
                        flex: e.$2,
                        child: Container(color: meeshoStatusColor(e.$1)),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in parts)
                meeshoPill('${e.$1} ${e.$2}', meeshoStatusColor(e.$1)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              money('Sale value', rupeesPaise(p.saleValue)),
              money('Meesho pays', rupeesPaise(p.meeshoPays)),
            ],
          ),
          if (p.sizes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'TOP SIZES',
              style: TextStyle(
                color: AppColors.textHint,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (i, s) in p.sizes.take(4).indexed)
                  meeshoPill(
                    '${i == 0 ? '★ ' : ''}${s.$1} · ${s.$2}',
                    i == 0 ? AppColors.positiveDeep : AppColors.brand,
                  ),
                if (p.sizes.length > 4)
                  meeshoPill(
                    '+${p.sizes.length - 4} more',
                    AppColors.accentSlate,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Which sizes sell most: the best seller on top, then one bar per size
/// (its length by orders, split by how they ended).
class _SizesCard extends StatelessWidget {
  final List<SizeRow> sizes;
  final int missing;
  const _SizesCard(this.sizes, {required this.missing});

  @override
  Widget build(BuildContext context) {
    final best = sizes.first;
    final max = best.orders == 0 ? 1 : best.orders;
    final total = sizes.fold<int>(0, (a, s) => a + s.orders);
    return ReportCard(
      title: 'Sizes',
      caption: 'Which sizes sell most',
      allTime: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: AppColors.accentGradient(AppColors.positiveDeep),
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.emoji_events_rounded,
                  color: Colors.white,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Best-selling size',
                        style: TextStyle(color: Colors.white70, fontSize: 11.5),
                      ),
                      Text(
                        best.size,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${best.orders} of $total\norders',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final s in sizes) _SizeBar(s, max),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final l in const ['Delivered', 'RTO', 'Returned', 'Other'])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: _SizeBar.color(l),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      l,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (missing > 0) ...[
            const SizedBox(height: 8),
            ReportNote(
              '$missing order${missing == 1 ? ' has' : 's have'} no size: '
              "they're only in payment files. Upload the Orders file for "
              'their months to count them.',
            ),
          ],
        ],
      ),
    );
  }
}

class _SizeBar extends StatelessWidget {
  final SizeRow s;
  final int max;
  const _SizeBar(this.s, this.max);

  static Color color(String part) => part == 'Other'
      ? AppColors.accentSlate.withValues(alpha: 0.5)
      : meeshoStatusColor(part);

  @override
  Widget build(BuildContext context) {
    final other = s.orders - s.delivered - s.rto - s.returned;
    final parts = [
      ('Delivered', s.delivered),
      ('RTO', s.rto),
      ('Returned', s.returned),
      ('Other', other),
    ].where((e) => e.$2 > 0).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(
              s.size,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => Align(
                alignment: Alignment.centerLeft,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: SizedBox(
                    width: c.maxWidth * s.orders / max,
                    height: 14,
                    child: Row(
                      children: [
                        for (final e in parts)
                          Expanded(
                            flex: e.$2,
                            child: Container(color: color(e.$1)),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 30,
            child: Text(
              '${s.orders}',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RtoCard extends StatelessWidget {
  final MeeshoReport r;
  const _RtoCard(this.r);

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, String value) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.dangerFill.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
    return ReportCard(
      title: 'RTO loss',
      caption: 'Orders returned to you',
      allTime: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              stat('RTO orders', '${r.rtoOrders}'),
              const SizedBox(width: 8),
              stat('Sales lost', rupeesPaise(r.rtoSalesLost)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              stat('Meesho return charge', rupeesPaise(r.rtoCharge)),
              const SizedBox(width: 8),
              stat('Ad money wasted (est.)', rupeesPaise(r.rtoAdWaste)),
            ],
          ),
          const SizedBox(height: 8),
          const ReportNote(
            'Ad money wasted is an estimate: average ad cost per ad order × '
            'RTO ad orders.',
          ),
          for (final o in r.rtoList) ...[
            const SizedBox(height: 8),
            MeeshoOrderTile(o, compact: true),
          ],
        ],
      ),
    );
  }
}

class _TypeTile extends StatelessWidget {
  final OrderTypeRow t;
  final Color color;
  const _TypeTile(this.t, this.color);

  @override
  Widget build(BuildContext context) {
    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.type,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${t.orders}',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            'orders',
            style: TextStyle(color: AppColors.textHint, fontSize: 11),
          ),
          line('Delivered', '${t.delivered}'),
          line('Meesho pays', rupeesPaise(t.meeshoPays)),
        ],
      ),
    );
  }
}
