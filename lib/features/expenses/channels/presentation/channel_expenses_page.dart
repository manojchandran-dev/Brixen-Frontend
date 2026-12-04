import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../shared/widgets/app_bottom_nav.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../../../shared/widgets/error_state.dart';
import '../../../../shared/widgets/module_title.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../sales/channels/domain/sales_channel.dart';
import '../../../sales/channels/presentation/meesho_style.dart';
import '../data/channel_expense_datasource.dart';
import '../domain/channel_expenses.dart';
import 'product_costs_sheet.dart';

/// Expenses → Meesho / Flipkart / Amazon (picked in the menu). Meesho's
/// expenses are worked out per order from its uploads: your product costs
/// (entered once per product), Meesho's charges, and ads. Flipkart and
/// Amazon have no orders yet: their product costs can be set now.
class ChannelExpensesPage extends ConsumerStatefulWidget {
  final SalesChannel channel;
  const ChannelExpensesPage({super.key, required this.channel});

  @override
  ConsumerState<ChannelExpensesPage> createState() =>
      _ChannelExpensesPageState();
}

class _ChannelExpensesPageState extends ConsumerState<ChannelExpensesPage> {
  /// YYYY-MM, or null for all time.
  String? _month;

  /// A product key, or null for all.
  String? _product;
  int _limit = 20;

  /// Months with orders, from the all-time load (the chips stay put when
  /// one is picked).
  List<ExpenseMonth> _months = const [];

  String get _channel => widget.channel.id;

  (String, String) get _key {
    final q = <String, String>{'limit': '$_limit'};
    if (_month != null) {
      final start = DateTime.parse('$_month-01');
      final end = DateTime(start.year, start.month + 1, 0);
      q['from'] = '$_month-01';
      q['to'] = DateFormat('yyyy-MM-dd').format(end);
    }
    if (_product != null) q['product'] = _product!;
    final keys = q.keys.toList()..sort();
    return (
      _channel,
      Uri(queryParameters: {for (final k in keys) k: q[k]!}).query,
    );
  }

  Future<void> _refresh() async {
    refreshChannelCosts(ref, _channel);
    await ref
        .read(channelExpensesProvider(_key).future)
        .then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final channel = widget.channel;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      extendBody: true,
      drawer: const AppDrawer(),
      bottomNavigationBar: const AppBottomNav(activeIndex: 3),
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: Theme.of(context).dividerColor),
        ),
        leading: Builder(
          builder: (ctx) => GestureDetector(
            onTap: () => Scaffold.of(ctx).openDrawer(),
            child: Container(
              width: 40,
              height: 40,
              margin: const EdgeInsets.all(8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isDark ? cs.surfaceContainerHighest : AppColors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: AppColors.shadows([
                  BoxShadow(
                    color: AppColors.shadowDark.withValues(alpha: 0.10),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: AppColors.highlightShadow(0.8),
                    blurRadius: 4,
                    offset: const Offset(-2, -2),
                  ),
                ]),
              ),
              child: Icon(Icons.menu_rounded, size: 18, color: AppColors.ink),
            ),
          ),
        ),
        title: ModuleTitle(
          title: '${channel.label} expenses',
          subtitle: channel.comingSoon
              ? 'Product costs, ready for orders'
              : 'Costs per order, worked out for you',
        ),
        actions: [
          if (!channel.comingSoon)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: IconButton.filledTonal(
                tooltip: 'Product costs',
                onPressed: () => showProductCostsSheet(context, channel),
                icon: const Icon(Icons.tune_rounded, size: 20),
              ),
            ),
        ],
      ),
      body: channel.comingSoon
          ? RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(channelProductCostsProvider(_channel));
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
                children: [
                  _SoonBanner(channel: channel),
                  const SizedBox(height: 16),
                  ProductCostsList(channel: channel, inPage: true),
                ],
              ),
            )
          : RefreshIndicator(onRefresh: _refresh, child: _body()),
    );
  }

  Widget _body() {
    final async = ref.watch(channelExpensesProvider(_key));
    final data = async.valueOrNull;
    if (data != null && _month == null && _product == null) {
      _months = data.months;
    }
    const gap = SizedBox(height: 14);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      children: [
        if (_months.length > 1 || _month != null) ...[
          _MonthChips(
            months: _months,
            value: _month,
            onPick: (m) => setState(() {
              _month = m;
              _limit = 20;
            }),
          ),
          const SizedBox(height: 12),
        ],
        async.when(
          skipLoadingOnRefresh: true,
          skipLoadingOnReload: true,
          loading: () => Shimmer(
            child: Column(
              children: [
                for (final h in const [150.0, 90.0, 170.0, 120.0])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SkeletonBox(
                      width: double.infinity,
                      height: h,
                      radius: 20,
                    ),
                  ),
              ],
            ),
          ),
          error: (e, _) => ErrorCard(
            error: e,
            onRetry: () => ref.invalidate(channelExpensesProvider(_key)),
          ),
          data: (d) {
            if (d.orders == 0 && d.ads == 0 && _month == null) {
              return _NothingYet(channel: widget.channel);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TotalCard(d: d, channel: widget.channel),
                if (d.uncostedProducts > 0) ...[
                  gap,
                  _SetCostsCard(
                    d: d,
                    onTap: () => showProductCostsSheet(context, widget.channel),
                  ),
                ],
                if (d.breakdown.isNotEmpty) ...[gap, _Breakdown(d: d)],
                if (_month == null &&
                    d.months.length > 1 &&
                    _product == null) ...[
                  gap,
                  _Months(months: d.months),
                ],
                gap,
                _OrdersHeader(
                  d: d,
                  product: _product,
                  onProduct: (p) => setState(() {
                    _product = p;
                    _limit = 20;
                  }),
                ),
                const SizedBox(height: 10),
                if (d.items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'No orders here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textHint),
                    ),
                  ),
                for (final o in d.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _OrderTile(o: o, channel: widget.channel),
                  ),
                if (d.items.length < d.count)
                  Center(
                    child: TextButton.icon(
                      onPressed: async.isLoading
                          ? null
                          : () => setState(() => _limit += 20),
                      icon: const Icon(Icons.expand_more_rounded),
                      label: Text(
                        'Show more (${d.count - d.items.length} left)',
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

final _monthFmt = DateFormat('MMM yyyy');
String _monthLabel(String ym) => _monthFmt.format(DateTime.parse('$ym-01'));

class _MonthChips extends StatelessWidget {
  final List<ExpenseMonth> months;
  final String? value;
  final ValueChanged<String?> onPick;
  const _MonthChips({
    required this.months,
    required this.value,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, String? v) {
      final on = v == value;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: on,
          showCheckmark: false,
          onSelected: (_) => onPick(v),
          labelStyle: TextStyle(
            color: on ? AppColors.white : AppColors.ink,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
          selectedColor: AppColors.brand,
          backgroundColor: AppColors.surface,
          side: BorderSide(color: on ? AppColors.brand : AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      );
    }

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip('All time', null),
          for (final m in months) chip(_monthLabel(m.month), m.month),
        ],
      ),
    );
  }
}

/// The total and its three parts.
class _TotalCard extends StatelessWidget {
  final ChannelExpenses d;
  final SalesChannel channel;
  const _TotalCard({required this.d, required this.channel});

  @override
  Widget build(BuildContext context) {
    Widget part(String label, double v, IconData icon) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                rupeesExact(v),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
    final sub = [
      '${d.orders} order${d.orders == 1 ? '' : 's'}',
      if (d.returnedOrders > 0) '${d.returnedOrders} RTO / returns',
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.brand, AppColors.brandDeep],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total expenses',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            rupeesPaise(d.total),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            sub,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              part('Product costs', d.productCost, Icons.checkroom_rounded),
              const SizedBox(width: 8),
              part(
                '${channel.label} charges',
                d.charges,
                Icons.storefront_rounded,
              ),
              const SizedBox(width: 8),
              part('Ads', d.ads, Icons.campaign_rounded),
            ],
          ),
          if (d.chargesWaiting > 0) ...[
            const SizedBox(height: 10),
            Text(
              '${d.chargesWaiting} order${d.chargesWaiting == 1 ? ' is' : 's are'} '
              "not in a payment file yet, so ${channel.label}'s charges for "
              '${d.chargesWaiting == 1 ? 'it' : 'them'} come later.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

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
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

Color _sliceColor(ExpenseSlice s, int i) => switch (s.kind) {
  'charges' => AppColors.brandLight,
  'ads' => AppColors.ink,
  _ => [
    AppColors.brand,
    AppColors.positiveDeep,
    AppColors.brandDeep,
    AppColors.positive,
  ][i % 4],
};

/// Where the money goes: one bar per cost name, the channel's charges, ads.
class _Breakdown extends StatelessWidget {
  final ChannelExpenses d;
  const _Breakdown({required this.d});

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
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          d.breakdown[i].name,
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
              legend('Product costs', AppColors.brand),
              legend('Charges', AppColors.brandLight),
              legend('Ads', AppColors.ink),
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
                                seg(m.productCost, AppColors.brand),
                                seg(m.charges, AppColors.brandLight),
                                seg(m.ads, AppColors.ink),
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

/// "Orders · 62" and the product filter.
class _OrdersHeader extends StatelessWidget {
  final ChannelExpenses d;
  final String? product;
  final ValueChanged<String?> onProduct;
  const _OrdersHeader({
    required this.d,
    required this.product,
    required this.onProduct,
  });

  @override
  Widget build(BuildContext context) {
    final name = product == null
        ? 'All products'
        : d.products
              .firstWhere(
                (p) => p.$1 == product,
                orElse: () => (product!, product!, 0),
              )
              .$2;
    return Row(
      children: [
        Text(
          'Orders',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(width: 8),
        meeshoPill('${d.count}', AppColors.brand),
        const Spacer(),
        if (d.products.length > 1 || product != null)
          Flexible(
            flex: 3,
            child: PopupMenuButton<String>(
              tooltip: 'Product',
              onSelected: (v) => onProduct(v.isEmpty ? null : v),
              itemBuilder: (_) => [
                const PopupMenuItem(value: '', child: Text('All products')),
                for (final p in d.products)
                  PopupMenuItem(
                    value: p.$1,
                    child: Text(
                      '${p.$2} (${p.$3})',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: product == null
                      ? AppColors.surface
                      : AppColors.brand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: product == null ? AppColors.border : AppColors.brand,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.filter_list_rounded,
                      size: 15,
                      color: AppColors.brand,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// One order: product, date, status; its costs as small lines; total.
class _OrderTile extends StatelessWidget {
  final ExpenseOrder o;
  final SalesChannel channel;
  const _OrderTile({required this.o, required this.channel});

  @override
  Widget build(BuildContext context) {
    final sc = meeshoStatusColor(o.status);
    Widget line(String label, String value, {bool faint = false}) => Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: faint ? AppColors.textHint : AppColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: faint ? AppColors.textHint : AppColors.ink,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      o.product ?? 'Unknown product',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        meeshoDate(o.date),
                        meeshoShortNo(o.subOrderNo),
                        if (o.size != null) o.size!,
                        if (o.quantity > 1) '${o.quantity} pcs',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textHint,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    rupeesPaise(o.total),
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  meeshoPill(o.status, sc),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(height: 1, color: AppColors.border.withValues(alpha: 0.5)),
          const SizedBox(height: 5),
          if (!o.hasCost)
            line('Product cost', 'Not set', faint: true)
          else if (o.lines.isEmpty)
            line('Product cost', '₹0', faint: true)
          else
            for (final l in o.lines) line(l.$1, rupeesPaise(l.$2)),
          line(
            '${channel.label} charges',
            o.charges == null ? 'After payment file' : rupeesPaise(o.charges!),
            faint: o.charges == null,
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

class _SoonBanner extends StatelessWidget {
  final SalesChannel channel;
  const _SoonBanner({required this.channel});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.brand.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Icon(channel.icon, color: AppColors.brand, size: 26),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            '${channel.label} order uploads are coming soon. Set your '
            "product costs now: once orders come in, each one's expenses "
            'are added here for you.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
              height: 1.3,
            ),
          ),
        ),
      ],
    ),
  );
}
