import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../reports/presentation/company/company_report_kit.dart';
import '../../../reports/presentation/company/company_reports_data.dart';
import '../../../reports/presentation/superadmin/report_kit.dart';
import '../../../reports/presentation/superadmin/superadmin_reports_data.dart';
import '../../../sales/channels/domain/sales_channel.dart';
import '../data/channel_expense_datasource.dart';
import '../domain/channel_expenses.dart';
import 'channel_money_sheets.dart';
import 'product_costs_sheet.dart';

/// A sales channel's expenses or profit, for Reports → Expenses and
/// Reports → Profit (the Meesho / Flipkart / Amazon tabs): numbers and
/// charts only, no order list. Expenses = your product costs (set once per
/// product in Expenses → channel), the channel's charges and ads; profit =
/// what customers paid − those expenses. Week · Month · Custom · All on
/// top (the same choice as the other report tabs).
class ChannelMoneyReport extends ConsumerStatefulWidget {
  final SalesChannel channel;

  /// Profit instead of expenses.
  final bool profit;
  const ChannelMoneyReport({
    super.key,
    required this.channel,
    this.profit = false,
  });

  @override
  ConsumerState<ChannelMoneyReport> createState() => _ChannelMoneyReportState();
}

class _ChannelMoneyReportState extends ConsumerState<ChannelMoneyReport> {
  (String, String) _key(ReportPeriod period) {
    // No order list: numbers only.
    final q = <String, String>{'limit': '0'};
    final (start, end) = periodBounds(period, DateTime.now());
    final day = DateFormat('yyyy-MM-dd');
    if (start != null) q['from'] = day.format(start);
    // [end] is the day after the last one.
    if (end != null) {
      q['to'] = day.format(DateTime(end.year, end.month, end.day - 1));
    }
    final keys = q.keys.toList()..sort();
    return (
      widget.channel.id,
      Uri(queryParameters: {for (final k in keys) k: q[k]!}).query,
    );
  }

  @override
  Widget build(BuildContext context) {
    final channel = widget.channel;
    if (channel.comingSoon) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 110),
        children: [_ComingSoon(channel: channel, profit: widget.profit)],
      );
    }
    final period = ref.watch(companyReportPeriodProvider);
    final key = _key(period);
    final async = ref.watch(channelExpensesProvider(key));
    // The same frame as the Own Sale reports: Week · Month · Custom · All,
    // coloured summary tiles, then cards.
    return CompanyReportScreen(
      loading: async.isLoading && !async.hasValue,
      error: async.hasValue ? null : async.error,
      onRetry: () {
        refreshChannelCosts(ref, channel.id);
        ref.invalidate(channelExpensesProvider(key));
      },
      body: (_) {
        final d = async.value;
        if (d == null) return const [];
        if (d.orders == 0 && d.ads == 0) {
          return [
            if (period.range == ReportRange.all)
              _NothingYet(channel: channel)
            else
              ReportEmpty('No ${channel.label} orders or ads in this period'),
          ];
        }
        final notes = [
          if (d.uncostedProducts > 0)
            _SetCostsCard(
              d: d,
              onTap: () => showProductCostsSheet(context, channel),
            ),
          if (d.chargesWaiting > 0)
            ReportNote(
              '${d.chargesWaiting} order${d.chargesWaiting == 1 ? ' is' : 's are'} '
              "not in a payment file yet: ${channel.label}'s charges for "
              '${d.chargesWaiting == 1 ? 'it' : 'them'} come later.',
            ),
        ];
        final gain = d.profit >= 0;
        if (widget.profit) {
          // Four tiles: net sales (what the channel pays for the orders,
          // after its charges: the Sales report's order money) − total
          // costs (product costs + ads) = net profit, and the RTO / returns.
          // The working is in the statement below.
          final costs = d.productCost + d.ads;
          final share = d.payout > 0
              ? ' · ${(d.profit / d.payout * 100).toStringAsFixed(1)}%'
              : '';
          return [
            ReportSummary([
              ReportStat(
                Icons.point_of_sale_rounded,
                'Net sales · ${d.deliveredOrders} delivered',
                rupees(d.payout),
                AppColors.brand,
                onTap: () => showNetSalesSheet(context, d, channel),
              ),
              ReportStat(
                Icons.receipt_long_rounded,
                'Total costs',
                rupees(costs),
                AppColors.brandDeep,
                onTap: () => showTotalCostsSheet(context, d, channel),
              ),
              ReportStat(
                gain ? Icons.savings_rounded : Icons.trending_down_rounded,
                '${gain ? 'Net profit' : 'Net loss'}$share',
                rupees(d.profit),
                gain ? AppColors.positiveDeep : AppColors.brandBlack,
                onTap: () => showNetProfitSheet(context, d, channel),
              ),
              ReportStat(
                Icons.keyboard_return_rounded,
                'RTO / returns',
                '${d.returnedOrders}',
                AppColors.brandBlack,
                onTap: () => showReturnsSheet(context, d, channel),
              ),
            ]),
            ...notes,
            _Statement(d: d, channel: channel),
            if (d.months.length > 1) _ProfitMonths(d.months),
            if (d.byProduct.isNotEmpty)
              _ProductProfits(d.byProduct, channel: channel),
          ];
        }
        return [
          ReportSummary([
            ReportStat(
              Icons.receipt_long_rounded,
              'Total expenses',
              rupees(d.total),
              AppColors.brand,
              onTap: () => showTotalExpensesSheet(context, d, channel),
            ),
            ReportStat(
              Icons.checkroom_rounded,
              'Product costs',
              rupees(d.productCost),
              AppColors.positive,
              onTap: () => showProductCostsDetail(context, d, channel),
            ),
            ReportStat(
              Icons.storefront_rounded,
              '${channel.label} charges',
              rupees(d.charges),
              AppColors.brandDeep,
              onTap: () => showChargesSheet(context, d, channel),
            ),
            ReportStat(
              Icons.campaign_rounded,
              'Ads',
              rupees(d.ads),
              AppColors.brandLight,
              onTap: () => showAdsSheet(context, d, channel),
            ),
            ReportStat(
              Icons.inventory_2_rounded,
              'Orders · ${d.returnedOrders} RTO / returns',
              '${d.orders}',
              AppColors.positiveDeep,
              onTap: () => showOrdersSheet(context, d),
            ),
            ReportStat(
              Icons.functions_rounded,
              'Expenses per order',
              rupees(d.orders > 0 ? d.total / d.orders : 0),
              AppColors.brandBlack,
              onTap: () => showPerOrderSheet(context, d),
            ),
          ]),
          ...notes,
          if (d.breakdown.isNotEmpty) _Breakdown(d: d, channel: channel),
          if (d.months.length > 1) _Months(months: d.months),
        ];
      },
    );
  }
}

final _monthFmt = DateFormat('MMM yyyy');
String _monthLabel(String ym) => _monthFmt.format(DateTime.parse('$ym-01'));

/// Products without costs: their orders count as ₹0.
class _SetCostsCard extends StatelessWidget {
  final ChannelExpenses d;
  final VoidCallback onTap;
  const _SetCostsCard({required this.d, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final n = d.uncostedProducts;
    return Material(
      color: AppColors.positive.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(
                Icons.edit_note_rounded,
                color: AppColors.positiveDeep,
                size: 26,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Set costs for $n product${n == 1 ? '' : 's'}',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${d.uncostedOrders} order${d.uncostedOrders == 1 ? '' : 's'} '
                      'count as ₹0 until you enter what one piece costs '
                      '(e.g. T-shirt ₹100, packing ₹5, labour ₹5).',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: AppColors.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardBox extends StatelessWidget {
  final String title;
  final Widget child;
  const _CardBox({required this.title, required this.child});

  @override
  Widget build(BuildContext context) => ReportCard(title: title, child: child);
}

// Product costs green, the channel's charges blue, ads light blue.
Color _sliceColor(ExpenseSlice s, int i) => switch (s.kind) {
  'charges' => AppColors.brand,
  'ads' => AppColors.brandLight,
  _ => [AppColors.positiveDeep, AppColors.positive][i % 2],
};

/// Where the money goes: one bar per cost name, the channel's charges, ads.
class _Breakdown extends StatelessWidget {
  final ChannelExpenses d;
  final SalesChannel channel;
  const _Breakdown({required this.d, required this.channel});

  @override
  Widget build(BuildContext context) {
    final total = d.breakdown.fold<double>(0, (a, b) => a + b.amount);
    final top = d.breakdown.fold<double>(
      0,
      (a, b) => b.amount > a ? b.amount : a,
    );
    return _CardBox(
      title: 'Where the money goes',
      child: Column(
        children: [
          for (var i = 0; i < d.breakdown.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => switch (d.breakdown[i].kind) {
                'charges' => showChargesSheet(context, d, channel),
                'ads' => showAdsSheet(context, d, channel),
                _ => showCostItemSheet(context, d.breakdown[i]),
              },
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10, top: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            d.breakdown[i].kind == 'charges'
                                ? '${channel.label} charges'
                                : d.breakdown[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          rupeesExact(d.breakdown[i].amount),
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(
                          width: 44,
                          child: Text(
                            total > 0
                                ? '${(d.breakdown[i].amount / total * 100).round()}%'
                                : '',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: AppColors.textHint,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.textHint,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: top > 0 ? d.breakdown[i].amount / top : 0,
                        minHeight: 8,
                        backgroundColor: AppColors.surfaceElevated,
                        color: _sliceColor(d.breakdown[i], i),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Text(
            'Tap a row to see how it adds up.',
            style: TextStyle(color: AppColors.textHint, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

/// Each month's total as a bar split into product costs, charges and ads.
class _Months extends StatelessWidget {
  final List<ExpenseMonth> months;
  const _Months({required this.months});

  @override
  Widget build(BuildContext context) {
    final top = months.fold<double>(0, (a, m) => m.total > a ? m.total : a);
    Widget legend(String label, Color c) => Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
    return _CardBox(
      title: 'By month',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            runSpacing: 4,
            children: [
              legend('Product costs', AppColors.positiveDeep),
              legend('Charges', AppColors.brand),
              legend('Ads', AppColors.brandLight),
            ],
          ),
          const SizedBox(height: 12),
          for (final m in months)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      _monthLabel(m.month),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final w = top > 0 ? c.maxWidth * m.total / top : 0.0;
                        Widget seg(double v, Color col) =>
                            m.total <= 0 || v <= 0
                            ? const SizedBox()
                            : Container(
                                width: w * v / m.total,
                                height: 14,
                                color: col,
                              );
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                seg(m.productCost, AppColors.positiveDeep),
                                seg(m.charges, AppColors.brand),
                                seg(m.ads, AppColors.brandLight),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  SizedBox(
                    width: 84,
                    child: Text(
                      rupeesExact(m.total),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                      ),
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

class _NothingYet extends StatelessWidget {
  final SalesChannel channel;
  const _NothingYet({required this.channel});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      children: [
        Icon(Icons.receipt_long_rounded, size: 42, color: AppColors.brand),
        const SizedBox(height: 10),
        Text(
          'No ${channel.label} orders yet',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Upload your ${channel.label} files in Sales → ${channel.label}. '
          'Each order is then costed here from your product costs.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: () => showProductCostsSheet(context, channel),
          icon: const Icon(Icons.tune_rounded, size: 18),
          label: const Text('Set product costs'),
        ),
      ],
    ),
  );
}

/// The profit & loss statement: sales, the channel's charges, what it pays
/// you, each of your product costs, ads, and the net profit or loss.
class _Statement extends StatelessWidget {
  final ChannelExpenses d;
  final SalesChannel channel;
  const _Statement({required this.d, required this.channel});

  @override
  Widget build(BuildContext context) {
    final gain = d.profit >= 0;
    final costs = [
      for (final b in d.breakdown)
        if (b.kind == 'product') b,
    ];
    Widget heading(String text, IconData icon, Color c) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, size: 13, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                color: c,
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
    Widget row(
      String label,
      double amount, {
      bool minus = false,
      String? note,
      bool strong = false,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(width: 30),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: strong ? FontWeight.w900 : FontWeight.w600,
                  ),
                ),
                if (note != null)
                  Text(
                    note,
                    style: TextStyle(color: AppColors.textHint, fontSize: 11),
                  ),
              ],
            ),
          ),
          Text(
            minus ? '− ${rupeesPaise(amount)}' : rupeesPaise(amount),
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 13,
              fontWeight: strong ? FontWeight.w900 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    Widget total(String label, double amount, Color c) => Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Text(
            rupeesPaise(amount),
            style: TextStyle(
              color: c == AppColors.brandBlack ? AppColors.ink : c,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
    return _CardBox(
      title: 'Profit & loss statement',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading('INCOME', Icons.payments_rounded, AppColors.positiveDeep),
          row(
            'Net sales',
            d.payout,
            note:
                'What ${channel.label} pays: sales ${rupeesExact(d.sales)} − '
                '${channel.label} charges ${rupeesExact(d.charges)}',
          ),
          if (d.returnedOrders > 0)
            row(
              'RTO / returns',
              0,
              note:
                  '${d.returnedOrders} order${d.returnedOrders == 1 ? '' : 's'}'
                  ' · ${rupeesExact(d.returnedValue)} not sold',
            ),
          heading(
            'COST OF GOODS',
            Icons.checkroom_rounded,
            AppColors.positiveDeep,
          ),
          if (costs.isEmpty)
            row(
              'Product costs',
              0,
              minus: true,
              note: 'Not set: add them in Expenses → ${channel.label}',
            ),
          for (final c in costs) row(c.name, c.amount, minus: true),
          if (d.uncostedOrders > 0)
            Padding(
              padding: const EdgeInsets.only(left: 30, top: 2),
              child: Text(
                '${d.uncostedOrders} order${d.uncostedOrders == 1 ? ' has' : 's have'} '
                'no product costs set (counted as ₹0).',
                style: TextStyle(color: AppColors.textHint, fontSize: 11),
              ),
            ),
          total(
            'Gross profit',
            d.payout - d.productCost,
            AppColors.positiveDeep,
          ),
          heading('EXPENSES', Icons.receipt_long_rounded, AppColors.brand),
          row('Ads', d.ads, minus: true, note: 'Charged per day'),
          const SizedBox(height: 6),
          Divider(color: AppColors.border),
          row(
            'Total costs',
            d.productCost + d.ads,
            minus: true,
            strong: true,
            note: 'Product costs + ads',
          ),
          total(
            gain ? 'Net profit' : 'Net loss',
            d.profit,
            gain ? AppColors.positiveDeep : AppColors.brandBlack,
          ),
        ],
      ),
    );
  }
}

/// Each month: sales and expenses as bars, profit on the right.
class _ProfitMonths extends StatelessWidget {
  final List<ExpenseMonth> months;
  const _ProfitMonths(this.months);

  @override
  Widget build(BuildContext context) {
    final top = months.fold<double>(
      0,
      (a, m) => [
        a,
        m.sales - m.charges,
        m.total - m.charges,
      ].reduce((x, y) => x > y ? x : y),
    );
    Widget bar(double v, Color c) => LayoutBuilder(
      builder: (context, box) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: top > 0 ? box.maxWidth * (v / top).clamp(0, 1) : 0,
          height: 7,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
    Widget legend(String label, Color c) => Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
    return _CardBox(
      title: 'Profit by month',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            children: [
              legend('Sales', AppColors.positiveDeep),
              legend('Costs', AppColors.brandLight),
            ],
          ),
          const SizedBox(height: 12),
          for (final m in months)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      _monthLabel(m.month),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        bar(m.sales - m.charges, AppColors.positiveDeep),
                        const SizedBox(height: 3),
                        bar(m.total - m.charges, AppColors.brandLight),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 88,
                    child: Text(
                      rupeesExact(m.profit),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: m.profit >= 0
                            ? AppColors.positiveDeep
                            : AppColors.ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                      ),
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

/// Profit per product, before ads (ads are per day, not per product).
class _ProductProfits extends StatelessWidget {
  final List<ProductProfit> products;
  final SalesChannel channel;
  const _ProductProfits(this.products, {required this.channel});

  @override
  Widget build(BuildContext context) {
    return _CardBox(
      title: 'Profit by product',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Before ads: ads are charged per day, not per product.',
            style: TextStyle(color: AppColors.textHint, fontSize: 11.5),
          ),
          for (var i = 0; i < products.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: AppColors.border.withValues(alpha: 0.6),
              ),
            _ProductProfitRow(products[i], channel: channel),
          ],
        ],
      ),
    );
  }
}

class _ProductProfitRow extends StatelessWidget {
  final ProductProfit p;
  final SalesChannel channel;
  const _ProductProfitRow(this.p, {required this.channel});

  @override
  Widget build(BuildContext context) {
    final gain = p.profit >= 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  productTitle(p.product).$1,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    '${p.orders} order${p.orders == 1 ? '' : 's'}',
                    if (p.returned > 0) '${p.returned} RTO / returns',
                  ].join(' · '),
                  style: TextStyle(color: AppColors.textHint, fontSize: 11.5),
                ),
                const SizedBox(height: 3),
                Text(
                  'Net sales ${rupeesExact(p.sales - p.charges)} · '
                  'Costs ${rupeesExact(p.productCost)}',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
                if (!p.hasCost) ...[
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.positive.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Product costs not set',
                      style: TextStyle(
                        color: AppColors.positiveDeep,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                rupeesExact(p.profit),
                style: TextStyle(
                  color: gain ? AppColors.positiveDeep : AppColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                gain ? 'profit' : 'loss',
                style: TextStyle(color: AppColors.textHint, fontSize: 10.5),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Flipkart / Amazon: no orders yet.
class _ComingSoon extends StatelessWidget {
  final SalesChannel channel;
  final bool profit;
  const _ComingSoon({required this.channel, required this.profit});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      children: [
        Icon(channel.icon, size: 44, color: AppColors.brand),
        const SizedBox(height: 12),
        Text(
          '${channel.label} ${profit ? 'profit' : 'expenses'}',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Coming soon — once ${channel.label} orders can be uploaded. Set '
          'your product costs now in Expenses → ${channel.label}.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
      ],
    ),
  );
}
