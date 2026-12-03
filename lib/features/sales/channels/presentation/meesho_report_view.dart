import 'package:flutter/material.dart';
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

/// The Meesho report below the upload cards: a one-line summary, money KPIs,
/// bank payments by date, order status, orders by date, RTO loss, ad vs
/// normal orders and every order.
class MeeshoReportView extends StatelessWidget {
  final MeeshoReport report;
  const MeeshoReportView({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    final r = report;
    if (r.empty) {
      return const ReportCard(
        title: 'Meesho report',
        allTime: true,
        child: ReportEmpty('Upload your Meesho orders file to start.'),
      );
    }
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
              : _BankTable(r.bank),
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
          child: _Grid(
            headers: const [
              'S.No',
              'Type',
              'Orders',
              'Delivered',
              'Meesho pays',
            ],
            numeric: const {0, 2, 3, 4},
            rows: [
              for (final (i, t) in r.adVsNormal.indexed)
                [
                  _txt('${i + 1}'),
                  _txt(t.type, bold: true),
                  _txt('${t.orders}'),
                  _txt('${t.delivered}'),
                  _txt(_rs(t.meeshoPays)),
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

Widget _txt(String s, {bool bold = false, Color? color}) => Text(
  s,
  style: TextStyle(
    color: color ?? AppColors.ink,
    fontSize: 12.5,
    fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
  ),
);

Widget _pill(String s, Color c) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(
    color: c.withValues(alpha: 0.13),
    borderRadius: BorderRadius.circular(20),
  ),
  child: Text(
    s,
    style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w800),
  ),
);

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

/// A table that scrolls sideways on narrow screens.
class _Grid extends StatelessWidget {
  final List<String> headers;
  final List<List<Widget>> rows;

  /// Column indexes aligned right.
  final Set<int> numeric;
  const _Grid({
    required this.headers,
    required this.rows,
    this.numeric = const {},
  });

  @override
  Widget build(BuildContext context) {
    Widget cell(Widget w, int col) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      child: Align(
        alignment: numeric.contains(col)
            ? Alignment.centerRight
            : Alignment.centerLeft,
        child: w,
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            children: [
              for (final (i, h) in headers.indexed)
                cell(
                  Text(
                    h,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  i,
                ),
            ],
          ),
          for (final row in rows)
            TableRow(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.border)),
              ),
              children: [for (final (i, w) in row.indexed) cell(w, i)],
            ),
        ],
      ),
    );
  }
}

class _BankTable extends StatelessWidget {
  final List<BankDay> days;
  const _BankTable(this.days);

  @override
  Widget build(BuildContext context) {
    final negative = days.any((d) => d.youGet < 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Grid(
          headers: const [
            'S.No',
            'Date',
            'Status',
            'Orders',
            'Order money',
            'Ads cut',
            'You get',
          ],
          numeric: const {0, 3, 4, 5, 6},
          rows: [
            for (final (i, d) in days.indexed)
              [
                _txt('${i + 1}'),
                _txt(_date(d.date)),
                _pill(
                  d.received ? '✅ Received' : '⏳ Upcoming',
                  d.received ? AppColors.positiveDeep : AppColors.brand,
                ),
                _txt('${d.orders}'),
                _txt(_rs(d.orderMoney)),
                _txt(_rs(d.adsCut)),
                _txt(
                  _rs(d.youGet),
                  bold: true,
                  color: d.youGet < 0 ? AppColors.dangerFill : null,
                ),
              ],
          ],
        ),
        if (negative) ...[
          const SizedBox(height: 10),
          const ReportNote('A negative day is taken from your next payment.'),
        ],
      ],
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
                SizedBox(width: 92, child: _txt(e.key, bold: true)),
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
              stat('Ad money wasted (estimate)', _rs(r.rtoAdWaste)),
            ],
          ),
          const SizedBox(height: 8),
          const ReportNote(
            'Ad money wasted is an estimate: average ad cost per ad order × '
            'RTO ad orders.',
          ),
          if (r.rtoList.isNotEmpty) ...[
            const SizedBox(height: 10),
            _Grid(
              headers: const [
                'S.No',
                'Date',
                'Order',
                'Product',
                'Size',
                'Price',
                'Ad',
              ],
              numeric: const {0, 5},
              rows: [
                for (final (i, o) in r.rtoList.indexed)
                  [
                    _txt('${i + 1}'),
                    _txt(_date(o.date)),
                    _OrderNo(o.subOrderNo),
                    _Product(o.product),
                    _txt(o.size ?? '—'),
                    _txt(_rs(o.salePrice)),
                    _txt(o.isAd ? 'Yes' : 'No'),
                  ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The last 8 digits of a sub order no; the full one on hover / long press.
class _OrderNo extends StatelessWidget {
  final String no;
  const _OrderNo(this.no);

  @override
  Widget build(BuildContext context) {
    final base = no.split('_').first;
    final short = base.length > 8
        ? '…${base.substring(base.length - 8)}'
        : base;
    return Tooltip(message: no, child: _txt(short, bold: true));
  }
}

class _Product extends StatelessWidget {
  final String? name;
  const _Product(this.name);

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 180),
    child: Tooltip(
      message: name ?? '',
      child: Text(
        name ?? '—',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: AppColors.ink, fontSize: 12.5),
      ),
    ),
  );
}

class _AllOrders extends StatefulWidget {
  final List<ChannelOrder> orders;
  const _AllOrders(this.orders);

  @override
  State<_AllOrders> createState() => _AllOrdersState();
}

class _AllOrdersState extends State<_AllOrders> {
  static const _page = 50;
  int _shown = _page;

  @override
  Widget build(BuildContext context) {
    final list = widget.orders.take(_shown).toList();
    return ReportCard(
      title: 'All orders',
      caption: '${widget.orders.length} orders, newest first',
      allTime: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Grid(
            headers: const [
              'S.No',
              'Date',
              'Order',
              'Product',
              'Size',
              'Status',
              'Payment',
              'Pay date',
              'Price',
              'Meesho pays',
              'Ad',
              'State',
            ],
            numeric: const {0, 8, 9},
            rows: [
              for (final (i, o) in list.indexed)
                [
                  _txt('${i + 1}'),
                  _txt(_date(o.date)),
                  _OrderNo(o.subOrderNo),
                  _Product(o.product),
                  _txt(o.size ?? '—'),
                  _pill(o.status, _statusColor(o.status)),
                  _pill(o.payment, _paymentColor(o.payment)),
                  _txt(_date(o.paymentDate)),
                  _txt(_rs(o.salePrice)),
                  _txt(o.meeshoPays == null ? '—' : _rs(o.meeshoPays!)),
                  _txt(o.isAd ? 'Ad' : '—'),
                  _txt(o.state ?? '—'),
                ],
            ],
          ),
          if (widget.orders.length > _shown)
            TextButton(
              onPressed: () => setState(() => _shown += _page),
              child: Text('Show ${widget.orders.length - _shown} more'),
            ),
        ],
      ),
    );
  }
}
