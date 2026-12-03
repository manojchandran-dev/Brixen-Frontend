import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../reports/presentation/superadmin/report_kit.dart';
import '../domain/channel_report.dart';

final _day = DateFormat('d MMM yyyy');
String _date(String? ymd) =>
    ymd == null ? '—' : _day.format(DateTime.parse(ymd));
String _rs(double v) => rupeesPaise(v);

const _statusColors = {
  'Delivered': AppColors.positiveDeep,
  'Shipped': AppColors.brand,
  'Cancelled': AppColors.accentSlate,
  'RTO': AppColors.dangerFill,
  'Needs check': AppColors.accentGold,
};
Color _statusColor(String s) => _statusColors[s] ?? AppColors.accentGold;

Color _paymentColor(String p) => switch (p) {
  'Paid' => AppColors.positiveDeep,
  'Scheduled' => AppColors.brand,
  'After delivery' => AppColors.accentTeal,
  'Returned (₹0)' => AppColors.dangerFill,
  'Not applicable' => AppColors.accentSlate,
  _ => AppColors.accentGold,
};

/// The Meesho report: a one-line summary, money KPIs, bank payments by date,
/// order status, orders by date, RTO loss, ad vs normal orders and every
/// order — as cards, for a phone. [onUpload] opens the upload sheet.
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
            _rs(r.received),
            AppColors.positiveDeep,
            allTime: true,
          ),
          ReportStat(
            Icons.schedule_rounded,
            '⏳ Coming soon',
            _rs(r.comingSoon),
            AppColors.brand,
            allTime: true,
          ),
          ReportStat(
            Icons.local_shipping_rounded,
            '🚚 After delivery',
            _rs(r.afterDelivery),
            AppColors.accentTeal,
            allTime: true,
          ),
          ReportStat(
            Icons.campaign_rounded,
            '📢 Ads cut',
            _rs(r.adsCut),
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
            r.leftPerPack == null ? '—' : _rs(r.leftPerPack!),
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
              : Column(
                  children: [
                    for (final d in r.bank) _BankDayTile(d),
                    if (r.bank.any((d) => d.youGet < 0)) ...[
                      const SizedBox(height: 4),
                      const ReportNote(
                        'A negative day is taken from your next payment.',
                      ),
                    ],
                  ],
                ),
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
        gap,
        _AllOrders(r.allOrders),
      ],
    );
  }
}

Widget _pill(String s, Color c) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(
    color: c.withValues(alpha: 0.13),
    borderRadius: BorderRadius.circular(20),
  ),
  child: Text(
    s,
    style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w800),
  ),
);

/// The last 8 digits of a sub order no, e.g. "#92701763".
String _shortNo(String no) {
  final base = no.split('_').first;
  return '#${base.length > 8 ? base.substring(base.length - 8) : base}';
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
          'Then add the Paid and Upcoming payment files to see your bank '
          'money, ads and RTO loss.',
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
      'and ads, each pack sold leaves you ${_rs(leftPerPack)} before your '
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

/// One payment date: received/upcoming, what you get, and how it's made up.
class _BankDayTile extends StatelessWidget {
  final BankDay d;
  const _BankDayTile(this.d);

  @override
  Widget build(BuildContext context) {
    final color = d.received ? AppColors.positiveDeep : AppColors.brand;
    final negative = d.youGet < 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Wraps on a narrow phone instead of overflowing.
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      _date(d.date),
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    _pill(d.received ? '✅ Received' : '⏳ Upcoming', color),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  '${d.orders} order${d.orders == 1 ? '' : 's'} '
                  '${_rs(d.orderMoney)} − ads ${_rs(d.adsCut)}',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'You get',
                style: TextStyle(color: AppColors.textHint, fontSize: 10.5),
              ),
              Text(
                _rs(d.youGet),
                style: TextStyle(
                  color: negative ? AppColors.dangerFill : AppColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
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
                          color: _statusColor(e.key),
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
                                    color: _statusColor(s),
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
                      color: _statusColor(s),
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
              stat('Sales lost', _rs(r.rtoSalesLost)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              stat('Meesho return charge', _rs(r.rtoCharge)),
              const SizedBox(width: 8),
              stat('Ad money wasted (est.)', _rs(r.rtoAdWaste)),
            ],
          ),
          const SizedBox(height: 8),
          const ReportNote(
            'Ad money wasted is an estimate: average ad cost per ad order × '
            'RTO ad orders.',
          ),
          for (final o in r.rtoList) ...[
            const SizedBox(height: 8),
            _OrderTile(o, compact: true),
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
          line('Meesho pays', _rs(t.meeshoPays)),
        ],
      ),
    );
  }
}

IconData _statusIcon(String s) => switch (s) {
  'Delivered' => Icons.check_circle_rounded,
  'Shipped' => Icons.local_shipping_rounded,
  'Cancelled' => Icons.cancel_rounded,
  'RTO' => Icons.assignment_return_rounded,
  _ => Icons.help_rounded,
};

/// One order: a status badge, the product, "#last8 · size · state" and the
/// pills, with the sale price and what Meesho pays on the right. Tap = all
/// details ([showOrderDetail]).
class _OrderTile extends StatelessWidget {
  final ChannelOrder o;

  /// In the RTO card: the date in the meta line, no payment pill.
  final bool compact;
  const _OrderTile(this.o, {this.compact = false});

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(o.status);
    final meta = [
      _shortNo(o.subOrderNo),
      if (compact && o.date != null)
        DateFormat('d MMM').format(DateTime.parse(o.date!)),
      if (o.size != null) o.size!,
      if (o.state != null) o.state!,
    ].join(' · ');
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showOrderDetail(context, o),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(_statusIcon(o.status), size: 20, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      o.product ?? 'Order',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        _pill(o.status, color),
                        if (!compact)
                          _pill(o.payment, _paymentColor(o.payment)),
                        if (o.isAd) _pill('Ad', AppColors.accentViolet),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _rs(o.salePrice),
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (!compact && o.meeshoPays != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      o.paymentDate == null
                          ? 'You get'
                          : 'You get · ${DateFormat('d MMM').format(DateTime.parse(o.paymentDate!))}',
                      style: TextStyle(color: AppColors.textHint, fontSize: 10),
                    ),
                    Text(
                      _rs(o.meeshoPays!),
                      style: TextStyle(
                        color: o.meeshoPays! > 0
                            ? AppColors.positiveDeep
                            : AppColors.textHint,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Everything about one order, with the full order number to copy.
Future<void> _showOrderDetail(BuildContext context, ChannelOrder o) {
  final color = _statusColor(o.status);
  Widget row(String label, String value, {Color? valueColor}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: valueColor ?? AppColors.ink,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheet) => SafeArea(
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(26),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(_statusIcon(o.status), color: color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      o.product ?? 'Order',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _pill(o.status, color),
                  _pill(o.payment, _paymentColor(o.payment)),
                  if (o.isAd) _pill('Ad order', AppColors.accentViolet),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        o.subOrderNo,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy order number',
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: o.subOrderNo));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Order number copied')),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              row('Order date', _date(o.date)),
              row('Size', o.size ?? '—'),
              row('Customer state', o.state ?? '—'),
              row('Sale price', _rs(o.salePrice)),
              row(
                'Meesho pays',
                o.meeshoPays == null ? '—' : _rs(o.meeshoPays!),
                valueColor: AppColors.positiveDeep,
              ),
              row(
                'Payment date',
                o.paymentDate == null
                    ? (o.payment == 'After delivery' ? 'After delivery' : '—')
                    : _date(o.paymentDate),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Every order, grouped by day (newest first) with a header per day, plus
/// search and status / payment filters.
class _AllOrders extends StatefulWidget {
  final List<ChannelOrder> orders;
  const _AllOrders(this.orders);

  @override
  State<_AllOrders> createState() => _AllOrdersState();
}

class _AllOrdersState extends State<_AllOrders> {
  static const _page = 30;
  int _shown = _page;
  String? _status;
  String? _payment;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final all = widget.orders;
    final statuses = _statusColors.keys
        .where((s) => all.any((o) => o.status == s))
        .toList();
    final payments = {for (final o in all) o.payment}.toList()..sort();
    final q = _search.trim().toLowerCase();
    final filtered = [
      for (final o in all)
        if ((_status == null || o.status == _status) &&
            (_payment == null || o.payment == _payment) &&
            (q.isEmpty ||
                o.subOrderNo.toLowerCase().contains(q) ||
                (o.product ?? '').toLowerCase().contains(q) ||
                (o.state ?? '').toLowerCase().contains(q)))
          o,
    ];
    final shown = filtered.take(_shown).toList();
    // Days in order, each with its orders (already newest first).
    final days = <String, List<ChannelOrder>>{};
    for (final o in shown) {
      days.putIfAbsent(o.date ?? '', () => []).add(o);
    }

    Widget chip(String? s, String label, int n) {
      final on = _status == s;
      final color = s == null ? AppColors.brandDeep : _statusColor(s);
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          label: Text('$label · $n'),
          selected: on,
          showCheckmark: false,
          selectedColor: color,
          side: BorderSide(color: on ? color : AppColors.border),
          labelStyle: TextStyle(
            color: on ? Colors.white : AppColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
          onSelected: (_) => setState(() {
            _status = s;
            _shown = _page;
          }),
        ),
      );
    }

    return ReportCard(
      title: 'All orders',
      caption: '${all.length} orders, newest first · tap one for details',
      allTime: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() {
                    _search = v;
                    _shown = _page;
                  }),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Search order no, product, state',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String?>(
                tooltip: 'Filter by payment',
                initialValue: _payment,
                onSelected: (v) => setState(() {
                  _payment = v == '' ? null : v;
                  _shown = _page;
                }),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: '', child: Text('Any payment')),
                  for (final p in payments)
                    PopupMenuItem(value: p, child: Text(p)),
                ],
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: _payment == null
                        ? AppColors.background
                        : _paymentColor(_payment!).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.payments_rounded,
                    size: 20,
                    color: _payment == null
                        ? AppColors.textSecondary
                        : _paymentColor(_payment!),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                chip(null, 'All', all.length),
                for (final s in statuses)
                  chip(s, s, all.where((o) => o.status == s).length),
              ],
            ),
          ),
          if (_payment != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  'Payment: ',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                _pill(_payment!, _paymentColor(_payment!)),
                const Spacer(),
                TextButton(
                  onPressed: () => setState(() => _payment = null),
                  child: const Text('Clear'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          if (filtered.isEmpty)
            const ReportEmpty('No orders match')
          else
            for (final e in days.entries) ...[
              _DayHeader(
                e.key,
                e.value,
                // The whole day's count, not just the orders shown.
                filtered.where((o) => (o.date ?? '') == e.key).length,
              ),
              for (final o in e.value) ...[
                _OrderTile(o),
                const SizedBox(height: 8),
              ],
            ],
          if (filtered.length > _shown)
            TextButton(
              onPressed: () => setState(() => _shown += _page),
              child: Text('Show ${filtered.length - _shown} more'),
            ),
        ],
      ),
    );
  }
}

/// "Wed, 26 Nov · 3 orders" and what Meesho pays for them.
class _DayHeader extends StatelessWidget {
  final String date;
  final List<ChannelOrder> orders;
  final int count;
  const _DayHeader(this.date, this.orders, this.count);

  @override
  Widget build(BuildContext context) {
    final pays = orders.fold<double>(0, (a, o) => a + (o.meeshoPays ?? 0));
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                text: date.isEmpty
                    ? 'No date'
                    : DateFormat('EEE, d MMM').format(DateTime.parse(date)),
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
                children: [
                  TextSpan(
                    text: '  ·  $count order${count == 1 ? '' : 's'}',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (pays > 0)
            Text(
              _rs(pays),
              style: TextStyle(
                color: AppColors.positiveDeep,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
        ],
      ),
    );
  }
}
