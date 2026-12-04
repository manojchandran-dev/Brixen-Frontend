import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../shared/widgets/pill_segmented_control.dart';
import '../../../reports/presentation/superadmin/report_kit.dart';
import '../domain/channel_report.dart';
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
    // Order money − ads = what you get; split into received, dated
    // (coming soon) and not dated yet (after delivery), so it adds up.
    final youGet = r.received + r.comingSoon + r.afterDelivery;
    final pct = youGet > 0 ? ' · ${(r.received / youGet * 100).round()}%' : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportSummary([
          ReportStat(
            Icons.payments_rounded,
            '💰 Order money',
            rupeesPaise(r.orderMoney),
            AppColors.brand,
            allTime: true,
          ),
          ReportStat(
            Icons.campaign_rounded,
            '📢 Ads cut',
            '− ${rupeesPaise(r.adsCut)}',
            AppColors.dangerFill,
            allTime: true,
          ),
          ReportStat(
            Icons.savings_rounded,
            '🟰 You get (after ads)',
            rupeesPaise(youGet),
            AppColors.brandDeep,
            allTime: true,
          ),
          ReportStat(
            Icons.account_balance_rounded,
            '✅ Received in bank$pct',
            rupeesPaise(r.received),
            AppColors.positiveDeep,
            allTime: true,
          ),
          ReportStat(
            Icons.schedule_rounded,
            '⏳ Payment dated, not sent',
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
            Icons.inventory_2_rounded,
            '📦 Orders · ${r.delivered} delivered',
            '${r.orders}',
            AppColors.brandDeep,
            allTime: true,
          ),
        ]),
        gap,
        _MoneyFlow(r, youGet: youGet),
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
        _AdsCard(r),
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
          caption: 'Orders over time, by status',
          allTime: true,
          child: _OrdersChart(r.ordersByDate),
        ),
        if (r.products.isNotEmpty) ...[gap, _ProductsCard(r.products)],
        if (r.sizes.isNotEmpty) ...[
          gap,
          _SizesCard(r.sizes, missing: r.sizesMissing),
        ],
        gap,
        _RtoCard(r),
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
    double total(bool Function(BankDay) test) =>
        widget.days.where(test).fold(0.0, (a, d) => a + d.youGet);
    // Processing: the date has come, Meesho hasn't sent the money yet.
    final processing = widget.days.any((d) => d.processing);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _BankTotal(
              '✅ Received',
              total((d) => d.received),
              AppColors.positiveDeep,
            ),
            if (processing) ...[
              const SizedBox(width: 8),
              _BankTotal(
                '⌛ Processing',
                total((d) => d.processing),
                AppColors.brandDeep,
              ),
            ],
            const SizedBox(width: 8),
            _BankTotal(
              '⏳ Upcoming',
              total((d) => !d.received && !d.processing),
              AppColors.brand,
            ),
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
    final color = d.received
        ? AppColors.positiveDeep
        : d.processing
        ? AppColors.brandDeep
        : AppColors.brand;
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
                  '${d.received
                      ? 'Received'
                      : d.processing
                      ? 'Processing · not sent yet'
                      : 'Upcoming'}$ads',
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
            d.received
                ? Icons.check_circle_rounded
                : d.processing
                ? Icons.hourglass_top_rounded
                : Icons.schedule_rounded,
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

/// Orders over time as stacked bars, a segment per status: Day / Week /
/// Month (Month when the orders span more than a month). A light grid with
/// its numbers on the left, the total on each bar, the busiest period on
/// top and each status's orders in the legend. Few bars fill the width;
/// many scroll sideways, the latest showing first.
class _OrdersChart extends StatefulWidget {
  final List<Map<String, dynamic>> days;
  const _OrdersChart(this.days);

  @override
  State<_OrdersChart> createState() => _OrdersChartState();
}

class _OrdersChartState extends State<_OrdersChart> {
  static const _statuses = [
    'Delivered',
    'Shipped',
    'Cancelled',
    'RTO',
    'Returned',
    'Needs check',
  ];

  /// Chart colours, from the app's four: told apart by shade.
  static Color colorOf(String s) => switch (s) {
    'Delivered' => AppColors.positiveDeep,
    'Shipped' => AppColors.brandLight,
    'Cancelled' => AppColors.brandPale,
    'RTO' => AppColors.brandBlack,
    'Returned' => AppColors.brandDeep,
    _ => AppColors.positive,
  };

  late String _period;

  @override
  void initState() {
    super.initState();
    final dates = [for (final d in widget.days) DateTime.parse('${d['date']}')]
      ..sort();
    _period = dates.length > 1 && dates.last.difference(dates.first).inDays > 31
        ? 'month'
        : 'day';
  }

  /// The key and label of the bar a day goes in.
  (String, String) _bucket(DateTime d) => switch (_period) {
    'month' => (
      DateFormat('yyyy-MM').format(d),
      DateFormat('MMM yy').format(d),
    ),
    'week' => () {
      final monday = d.subtract(Duration(days: d.weekday - 1));
      return (
        DateFormat('yyyy-MM-dd').format(monday),
        DateFormat('d MMM').format(monday),
      );
    }(),
    _ => (DateFormat('yyyy-MM-dd').format(d), DateFormat('d MMM').format(d)),
  };

  @override
  Widget build(BuildContext context) {
    if (widget.days.isEmpty) return const ReportEmpty('No orders yet');
    // key -> (label, status -> orders), oldest first.
    final bars = <String, (String, Map<String, int>)>{};
    for (final d in widget.days) {
      final (key, label) = _bucket(DateTime.parse('${d['date']}'));
      final counts = bars.putIfAbsent(key, () => (label, {})).$2;
      for (final s in _statuses) {
        final n = (d[s] as num?)?.toInt() ?? 0;
        if (n > 0) counts[s] = (counts[s] ?? 0) + n;
      }
    }
    final keys = bars.keys.toList()..sort();
    int total(String k) => bars[k]!.$2.values.fold(0, (a, b) => a + b);
    final max = keys.fold<int>(1, (a, k) => total(k) > a ? total(k) : a);
    final busiest = keys.reduce((a, b) => total(b) > total(a) ? b : a);
    final perStatus = <String, int>{};
    for (final (_, c) in bars.values) {
      c.forEach((s, n) => perStatus[s] = (perStatus[s] ?? 0) + n);
    }
    final all = perStatus.values.fold(0, (a, b) => a + b);
    // A round top for the grid: 1, 2, 4, 5, 10, 20, …
    final top = _niceTop(max);
    const chartH = 150.0;
    final scroll = keys.length > 8;

    Widget bar(String k) {
      final (label, counts) = bars[k]!;
      final t = total(k);
      return SizedBox(
        width: scroll ? 34 : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: chartH,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    '$t',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6),
                    ),
                    child: SizedBox(
                      width: scroll ? 20 : 26,
                      height: (chartH - 26) * t / top,
                      child: Column(
                        children: [
                          // Delivered at the bottom.
                          for (final s in _statuses.reversed)
                            if ((counts[s] ?? 0) > 0)
                              Expanded(
                                flex: counts[s]!,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: colorOf(s),
                                    border: Border(
                                      top: BorderSide(
                                        color: AppColors.surface,
                                        width: 1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: k == busiest ? AppColors.ink : AppColors.textHint,
                fontSize: 10,
                fontWeight: k == busiest ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    final barsRow = scroll
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [for (final k in keys) bar(k)],
            ),
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [for (final k in keys) Expanded(child: bar(k))],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PillSegmentedControl<String>(
          height: 36,
          value: _period,
          onChanged: (p) => setState(() => _period = p),
          segments: const [
            PillSegment(value: 'day', label: 'Day'),
            PillSegment(value: 'week', label: 'Week'),
            PillSegment(value: 'month', label: 'Month'),
          ],
        ),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Busiest: '),
              TextSpan(
                text: _period == 'week'
                    ? 'week of ${bars[busiest]!.$1}'
                    : bars[busiest]!.$1,
                style: TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              TextSpan(text: ' · ${total(busiest)} of $all orders'),
            ],
          ),
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: chartH + 24,
          child: Stack(
            children: [
              // The grid: 0, half and the top, with their numbers.
              for (final f in const [0.0, 0.5, 1.0])
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 24 + (chartH - 26) * f,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        child: Text(
                          '${(top * f).round()}',
                          style: TextStyle(
                            color: AppColors.textHint,
                            fontSize: 9.5,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          height: 1,
                          color: AppColors.border.withValues(
                            alpha: f == 0 ? 1 : 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Positioned.fill(
                left: 24,
                child: Align(alignment: Alignment.bottomLeft, child: barsRow),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final s in _statuses)
              if ((perStatus[s] ?? 0) > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: colorOf(s),
                          borderRadius: BorderRadius.circular(3),
                          border: s == 'Cancelled'
                              ? Border.all(color: AppColors.brandLight)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '$s ${perStatus[s]}',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ],
    );
  }

  static int _niceTop(int max) {
    for (final m in [1, 2, 4, 5, 10]) {
      if (max <= m) return m;
    }
    var step = 10;
    while (true) {
      for (final m in [1, 2, 5]) {
        if (max <= m * step) return m * step;
      }
      step *= 10;
    }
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

/// A product in the Products card, compact: its short name (before the
/// first " | ") and orders, one bar split by status, the status counts in
/// one line, then sale value, what Meesho pays and its top size.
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
    final name = p.name.split(' | ').first.trim();
    final small = TextStyle(color: AppColors.textHint, fontSize: 11);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${p.orders}',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    TextSpan(text: ' orders', style: small),
                  ],
                ),
              ),
            ],
          ),
          if (p.sku != null) ...[
            const SizedBox(height: 2),
            Text(
              'SKU ${p.sku}'
              '${p.adOrders > 0 ? ' · ${p.adOrders} ad orders' : ''}',
              style: small,
            ),
          ],
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, c) => ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                width: c.maxWidth * p.orders / max,
                height: 6,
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
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 2,
            children: [
              for (final e in parts)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: meeshoStatusColor(e.$1),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${e.$2} ${e.$1}',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _MiniMoney('Sale value', rupeesPaise(p.saleValue)),
              ),
              Expanded(
                child: _MiniMoney('Meesho pays', rupeesPaise(p.meeshoPays)),
              ),
              if (p.sizes.isNotEmpty)
                Expanded(
                  child: _MiniMoney(
                    'Top size',
                    '${p.sizes.first.$1} · ${p.sizes.first.$2}',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniMoney extends StatelessWidget {
  final String label;
  final String value;
  const _MiniMoney(this.label, this.value);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TextStyle(color: AppColors.textHint, fontSize: 10)),
      Text(
        value,
        style: TextStyle(
          color: AppColors.ink,
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    ],
  );
}

/// Ads cost: the total and its share of the order money (as a bar), ads cut
/// by month, and ad orders next to normal orders. No per-piece figure: the
/// products sell at different prices.
/// Where Meesho's money is: order money − ads = you get, and how much of
/// that is in the bank, dated for payment, or waiting for delivery.
class _MoneyFlow extends StatelessWidget {
  final MeeshoReport r;
  final double youGet;
  const _MoneyFlow(this.r, {required this.youGet});

  @override
  Widget build(BuildContext context) {
    Widget line(String label, String value, Color color, {bool bold = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: bold ? AppColors.ink : AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: bold ? 15 : 13.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        );
    final parts = [
      ('Received in bank', r.received, AppColors.positiveDeep),
      ('Payment dated, not sent', r.comingSoon, AppColors.brand),
      ('After delivery', r.afterDelivery, AppColors.accentTeal),
    ];
    final positive = parts.where((p) => p.$2 > 0).toList();
    return ReportCard(
      title: 'Where your money is',
      caption: 'Order money less ads, and how much has reached the bank',
      allTime: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line('Order money', rupeesPaise(r.orderMoney), AppColors.ink),
          line('Ads cut', '− ${rupeesPaise(r.adsCut)}', AppColors.dangerFill),
          Divider(height: 12, color: Theme.of(context).dividerColor),
          line(
            'You get',
            rupeesPaise(youGet),
            AppColors.brandDeep,
            bold: true,
          ),
          if (positive.isNotEmpty) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 12,
                child: Row(
                  children: [
                    for (final p in positive)
                      Expanded(
                        flex: (p.$2 * 100).round().clamp(1, 1 << 30),
                        child: Container(color: p.$3),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          for (final p in parts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: p.$3,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      p.$1,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text(
                      youGet > 0 ? '${(p.$2 / youGet * 100).round()}%' : '—',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: AppColors.textHint,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    rupeesPaise(p.$2),
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _AdsCard extends StatelessWidget {
  final MeeshoReport r;
  const _AdsCard(this.r);

  static final _monthFmt = DateFormat('MMM yyyy');

  @override
  Widget build(BuildContext context) {
    final share = r.orderMoney > 0
        ? (r.adsCut / r.orderMoney).clamp(0.0, 1.0)
        : 0.0;
    // Ads cut per month (from the payment dates), newest first.
    final byMonth = <String, double>{};
    for (final d in r.bank) {
      if (d.adsCut <= 0) continue;
      final m = d.date.substring(0, 7);
      byMonth[m] = (byMonth[m] ?? 0) + d.adsCut;
    }
    final months = byMonth.keys.toList()..sort((a, b) => b.compareTo(a));
    final top = byMonth.values.fold<double>(0, (a, b) => b > a ? b : a);
    return ReportCard(
      title: 'Ads cost',
      caption: 'What Meesho cut for ads',
      allTime: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total ads',
                      style: TextStyle(
                        color: AppColors.textHint,
                        fontSize: 11.5,
                      ),
                    ),
                    Text(
                      rupeesPaise(r.adsCut),
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${(share * 100).round()}%',
                    style: TextStyle(
                      color: AppColors.brandDeep,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'of order money',
                    style: TextStyle(color: AppColors.textHint, fontSize: 11.5),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Order money: the ads part, then what's left.
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: Row(
                children: [
                  Expanded(
                    flex: (share * 1000).round(),
                    child: Container(color: AppColors.brandDeep),
                  ),
                  Expanded(
                    flex: ((1 - share) * 1000).round(),
                    child: Container(color: AppColors.positive),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Ads ${rupeesPaise(r.adsCut)}',
                  style: TextStyle(
                    color: AppColors.brandDeep,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                'Left ${rupeesPaise(r.orderMoney - r.adsCut)}',
                style: TextStyle(
                  color: AppColors.positiveDeep,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (months.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'ADS BY MONTH',
              style: TextStyle(
                color: AppColors.textHint,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            for (final m in months)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 70,
                      child: Text(
                        _monthFmt.format(DateTime.parse('$m-01')),
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, c) => Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: top == 0
                                ? 0
                                : c.maxWidth * byMonth[m]! / top,
                            height: 10,
                            decoration: BoxDecoration(
                              color: AppColors.brand,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 72,
                      child: Text(
                        rupeesPaise(byMonth[m]!),
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (r.adVsNormal.length == 2) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (i, t) in r.adVsNormal.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.type,
                            style: TextStyle(
                              color: i == 0
                                  ? AppColors.brandDeep
                                  : AppColors.positiveDeep,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${t.orders}',
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            '${t.delivered} delivered · '
                            '${rupeesPaise(t.meeshoPays)}',
                            style: TextStyle(
                              color: AppColors.textHint,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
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
        ],
      ),
    );
  }
}
