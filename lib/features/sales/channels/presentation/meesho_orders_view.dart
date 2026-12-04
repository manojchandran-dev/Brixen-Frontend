import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../shared/widgets/chip_filter_sheet.dart';
import '../../../../shared/widgets/list_count_bar.dart';
import '../../../../shared/widgets/rich_card_shell.dart';
import '../../../../shared/widgets/search_field.dart';
import '../../../reports/presentation/superadmin/report_date_range_sheet.dart';
import '../../../../shared/widgets/error_state.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../data/channel_datasource.dart';
import '../domain/channel_report.dart';
import 'meesho_report_view.dart';
import 'meesho_style.dart';

/// One order as a card tinted with its status colour (green Delivered,
/// blue Shipped, black RTO…), with a solid edge in that colour: a badge
/// (S.No, or the status icon), the full product name and order date, the
/// status pill, chips (order no, size, state, Ad, payment) and the money
/// row. Nothing is cut off with "…": long text wraps. Tap = all details
/// ([showMeeshoOrder]).
class MeeshoOrderTile extends StatelessWidget {
  final ChannelOrder o;

  /// In the RTO card: no payment chip and no "You get".
  final bool compact;

  /// Its number in the order list (1 = newest), shown in the badge.
  final int? sno;
  const MeeshoOrderTile(this.o, {super.key, this.compact = false, this.sno});

  @override
  Widget build(BuildContext context) {
    final color = meeshoStatusColor(o.status);
    final muted = AppColors.ink.withValues(alpha: 0.6);
    final pays = o.meeshoPays;
    return RichCardShell(
      accentColor: color,
      backgroundColor: Color.lerp(
        AppColors.surface,
        color,
        AppColors.cardTintBlend(color),
      ),
      backgroundGradient: AppColors.cardTintGradient(color),
      edgeColor: color,
      showAccentBar: false,
      onTap: () => showMeeshoOrder(context, o),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppColors.accentGradient(color),
                    ),
                    shape: BoxShape.circle,
                    boxShadow: AppColors.shadows([
                      BoxShadow(
                        color: color.withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ]),
                  ),
                  child: sno == null
                      ? Icon(
                          meeshoStatusIcon(o.status),
                          size: 20,
                          color: AppColors.white,
                        )
                      : FittedBox(
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Text(
                              '$sno',
                              style: const TextStyle(
                                color: AppColors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        o.product ?? 'Order',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      if (o.date != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Ordered ${meeshoDate(o.date)}',
                          style: TextStyle(color: muted, fontSize: 11.5),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _StatusPill(o.status, color),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _Chip(
                  Icons.tag_rounded,
                  meeshoShortNo(o.subOrderNo).substring(1),
                  color,
                ),
                if (o.size != null)
                  _Chip(Icons.straighten_rounded, o.size!, color),
                if (o.state != null)
                  _Chip(Icons.place_outlined, o.state!, color),
                if (o.isAd) _Chip(Icons.campaign_rounded, 'Ad order', color),
                if (!compact)
                  _Chip(
                    Icons.payments_outlined,
                    o.payment,
                    meeshoPaymentColor(o.payment),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sale price',
                          style: TextStyle(color: muted, fontSize: 10.5),
                        ),
                        Text(
                          rupeesPaise(o.salePrice),
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!compact && pays != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          o.paymentDate == null
                              ? 'You get'
                              : 'You get · ${DateFormat('d MMM').format(DateTime.parse(o.paymentDate!))}',
                          style: TextStyle(color: muted, fontSize: 10.5),
                        ),
                        Text(
                          rupeesPaise(pays),
                          style: TextStyle(
                            color: pays > 0
                                ? AppColors.positiveDeep
                                : AppColors.textHint,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The order's status, filled with its colour.
class _StatusPill extends StatelessWidget {
  final String status;
  final Color color;
  const _StatusPill(this.status, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      gradient: LinearGradient(colors: AppColors.accentGradient(color)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      status,
      style: const TextStyle(
        color: AppColors.white,
        fontSize: 11,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

/// A small tinted chip: icon + text (wraps, never "…").
class _Chip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Chip(this.icon, this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.ink.withValues(alpha: 0.6)),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Everything about one order, with the full order number to copy.
Future<void> showMeeshoOrder(BuildContext context, ChannelOrder o) {
  final color = meeshoStatusColor(o.status);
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
    // Flush with the bottom of the screen, like the app's other sheets: only
    // the top corners are rounded, and the phone's bottom bar is padding.
    builder: (sheet) => SafeArea(
      bottom: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          18,
          10,
          18,
          16 + MediaQuery.viewPaddingOf(sheet).bottom,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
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
                    child: Icon(meeshoStatusIcon(o.status), color: color),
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
                  meeshoPill(o.status, color),
                  meeshoPill(o.payment, meeshoPaymentColor(o.payment)),
                  if (o.isAd) meeshoPill('Ad order', AppColors.accentViolet),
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
              row('Order date', meeshoDate(o.date)),
              row('Size', o.size ?? (o.inOrdersFile ? '—' : 'Not uploaded')),
              row(
                'Customer state',
                o.state ?? (o.inOrdersFile ? '—' : 'Not uploaded'),
              ),
              row('Sale price', rupeesPaise(o.salePrice)),
              row(
                'Meesho pays',
                o.meeshoPays == null ? '—' : rupeesPaise(o.meeshoPays!),
                valueColor: AppColors.positiveDeep,
              ),
              row(
                'Payment date',
                o.paymentDate == null
                    ? (o.payment == 'After delivery' ? 'After delivery' : '—')
                    : meeshoDate(o.paymentDate),
              ),
              if (!o.inOrdersFile) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.accentGold.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: AppColors.accentGold,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'This order is only in a payment file. Size and '
                          'state come from the Orders file — upload the '
                          'Orders file${o.date == null ? '' : ' covering ${meeshoDate(o.date)}'} '
                          'to see them.',
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Meesho's order list on the Sales page: date tabs (All · Today · Week ·
/// Month · Custom, with counts), a search bar with a filter button (bottom
/// sheet: order status, payment, ad/normal), then the orders numbered
/// S.No 1… newest first. Tap one for its details.
///
/// The server does the work: search, filters and dates go to
/// GET /sales/channels/meesho/orders, which sends 10 orders a time; the next
/// 10 load when you scroll near the end. With nothing uploaded yet it shows
/// the "upload your files" card ([onUpload] opens the upload sheet).
class MeeshoOrdersView extends ConsumerStatefulWidget {
  final VoidCallback? onUpload;
  const MeeshoOrdersView({super.key, this.onUpload});

  @override
  ConsumerState<MeeshoOrdersView> createState() => _MeeshoOrdersViewState();
}

class _MeeshoOrdersViewState extends ConsumerState<MeeshoOrdersView> {
  static const _channel = 'meesho';

  /// Orders per request.
  static const pageSize = 10;

  final _searchCtrl = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  String _search = '';

  /// The date tab: all · today · week · month · custom.
  String _period = 'all';

  /// The picked range for the Custom tab.
  DateFilter? _custom;

  /// The filter sheet's choices: status, payment, type (null = All).
  Map<String, Object?> _filters = {};

  // What's loaded so far.
  final List<ChannelOrder> _orders = [];
  ChannelOrdersPage? _last;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;

  /// Bumped on every new search/filter, so a slow older reply is ignored.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  static final _ymd = DateFormat('yyyy-MM-dd');

  /// A tab's dates: Today, Week = the last 7 days, Month = this month.
  DateFilter? _range(String period) {
    final p = DateFilter.presets();
    return switch (period) {
      'today' => p[0],
      'week' => p[1],
      'month' => p[3],
      'custom' => _custom,
      _ => null,
    };
  }

  Map<String, String> _query(int offset) {
    final r = _range(_period);
    return {
      'offset': '$offset',
      'limit': '$pageSize',
      // The phone's own date, for the Today / Week / Month counts.
      'today': _ymd.format(DateTime.now()),
      if (_search.trim().isNotEmpty) 'search': _search.trim(),
      if (r != null) ...r.params,
      for (final k in const ['product', 'status', 'payment', 'type'])
        if (_filters[k] != null) k: '${_filters[k]}',
    };
  }

  /// From the first page again (new search, tab or filter; pull to refresh).
  Future<void> _reload() async {
    final gen = ++_generation;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
    });
    try {
      final page = await ref
          .read(channelDatasourceProvider)
          .orders(_channel, _query(0));
      if (!mounted || gen != _generation) return;
      setState(() {
        _orders
          ..clear()
          ..addAll(page.orders);
        _last = page;
        _loading = false;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } catch (e) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// The next 10.
  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !(_last?.hasMore ?? false)) return;
    final gen = _generation;
    setState(() => _loadingMore = true);
    try {
      final page = await ref
          .read(channelDatasourceProvider)
          .orders(_channel, _query(_orders.length));
      if (!mounted || gen != _generation) return;
      setState(() {
        _orders.addAll(page.orders);
        _last = page;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || gen != _generation) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't load more orders")),
      );
    }
  }

  void _onScroll() {
    final p = _scroll.position;
    if (p.pixels >= p.maxScrollExtent - 300) _loadMore();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted || v.trim() == _search.trim()) return;
      _search = v;
      _reload();
    });
  }

  Future<void> _pickCustom() async {
    // A bottom sheet: quick picks + a calendar to tap the first and last day.
    final picked = await showReportDateRangeSheet(
      context,
      initial: _custom == null
          ? null
          : DateTimeRange(start: _custom!.from, end: _custom!.to),
    );
    if (picked == null || !mounted) return;
    _custom = DateFilter.custom(picked);
    _period = 'custom';
    _reload();
  }

  void _openFilter() {
    final last = _last;
    showChipFilterSheet(
      context,
      title: 'Filter orders',
      sections: [
        FilterSection(
          key: 'product',
          title: 'Product',
          options: [
            for (final p in last?.products ?? const <ProductOption>[])
              (
                p.key,
                '${p.name.length > 32 ? '${p.name.substring(0, 30)}…' : p.name}'
                    ' · ${p.orders}',
              ),
          ],
        ),
        FilterSection(
          key: 'status',
          title: 'Order status',
          options: [for (final s in last?.statuses ?? const []) (s, s)],
        ),
        FilterSection(
          key: 'payment',
          title: 'Payment',
          options: [for (final p in last?.payments ?? const []) (p, p)],
        ),
        const FilterSection(
          key: 'type',
          title: 'Order type',
          options: [('ad', 'Ad orders'), ('normal', 'Normal orders')],
        ),
      ],
      selected: _filters,
      onApply: (v) {
        _filters = v;
        _reload();
      },
      onClear: () {
        _filters = {};
        _reload();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // An upload elsewhere (the + sheet): load again.
    ref.listen(channelOrdersVersionProvider(_channel), (_, _) => _reload());
    final last = _last;

    // Nothing uploaded yet: the upload card instead of the list.
    if (last != null && last.empty && !_loading) {
      return RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
          children: [
            MeeshoReportView(
              report: MeeshoReport.fromJson(const {'empty': true}),
              onUpload: widget.onUpload,
            ),
          ],
        ),
      );
    }

    final counts = last?.counts ?? const {};
    final status = _filters['status'] as String?;
    return Column(
      children: [
        _PeriodTabs(
          value: _period,
          tabs: [
            ('all', 'All', counts['all']),
            ('today', 'Today', counts['today']),
            ('week', 'Week', counts['week']),
            ('month', 'Month', counts['month']),
            (
              'custom',
              _custom?.label ?? 'Custom',
              _period == 'custom' ? last?.total : null,
            ),
          ],
          onChanged: (p) {
            if (p == 'custom') {
              _pickCustom();
            } else if (p != _period) {
              _period = p;
              _reload();
            }
          },
        ),
        SearchFilterBar(
          controller: _searchCtrl,
          hintText: 'Search order no, product, state',
          onChanged: _onSearch,
          filterActive: _filters.values.any((v) => v != null),
          onFilter: _openFilter,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        ),
        // One chip per product (with its orders): tap to see only its orders.
        if ((last?.products.length ?? 0) > 1)
          _ProductChips(
            products: last!.products,
            selected: _filters['product'] as String?,
            onChanged: (key) {
              _filters = {..._filters, 'product': key};
              _reload();
            },
          ),
        if (last != null)
          ListCountBar(label: '${status ?? 'All'} orders', count: last.total),
        Expanded(child: _list()),
      ],
    );
  }

  Widget _list() {
    if (_loading && _orders.isEmpty) return const SkeletonListView();
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [ErrorCard(error: _error!, onRetry: _reload)],
      );
    }
    final hasMore = _last?.hasMore ?? false;
    return RefreshIndicator(
      onRefresh: _reload,
      child: _orders.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 40, 16, 110),
              children: [
                Icon(
                  Icons.search_off_rounded,
                  size: 48,
                  color: AppColors.textHint,
                ),
                const SizedBox(height: 10),
                Text(
                  'No orders match',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            )
          : ListView.separated(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
              // The orders, then a loader (more to come) or an end note.
              itemCount: _orders.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                if (i < _orders.length) {
                  return MeeshoOrderTile(_orders[i], sno: i + 1);
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Center(
                    child: hasMore
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          )
                        : Text(
                            'All ${_orders.length} orders shown',
                            style: TextStyle(
                              color: AppColors.textHint,
                              fontSize: 12,
                            ),
                          ),
                  ),
                );
              },
            ),
    );
  }
}

/// "All products" then one chip per product with its orders, in a row that
/// scrolls sideways; the selected one is filled. [onChanged] gets the
/// product's key, or null for all.
class _ProductChips extends StatelessWidget {
  final List<ProductOption> products;
  final String? selected;
  final ValueChanged<String?> onChanged;
  const _ProductChips({
    required this.products,
    required this.selected,
    required this.onChanged,
  });

  static String _short(String name) =>
      name.length > 26 ? '${name.substring(0, 24).trimRight()}…' : name;

  @override
  Widget build(BuildContext context) {
    final total = products.fold<int>(0, (a, p) => a + p.orders);
    Widget chip(String? key, String label, int count) {
      final on = selected == key;
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Material(
          color: on ? AppColors.brandDeep : AppColors.surface,
          shape: StadiumBorder(
            side: BorderSide(
              color: on ? AppColors.brandDeep : AppColors.border,
            ),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => onChanged(on ? null : key),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (key != null) ...[
                    Icon(
                      Icons.checkroom_rounded,
                      size: 14,
                      color: on ? Colors.white : AppColors.brand,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      color: on ? Colors.white : AppColors.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: on
                          ? Colors.white.withValues(alpha: 0.22)
                          : AppColors.brand.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        color: on ? Colors.white : AppColors.brandDeep,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 2, 10, 6),
        children: [
          chip(null, 'All products · ${products.length}', total),
          for (final p in products) chip(p.key, _short(p.name), p.orders),
        ],
      ),
    );
  }
}

/// All · Today · Week · Month · Custom, each with its count (Custom shows
/// its dates once picked; tapping it again picks new ones). Each tab has its
/// own colour: its count badge is tinted with it, and the selected tab is
/// filled with it.
class _PeriodTabs extends StatelessWidget {
  final String value;
  final List<(String, String, int?)> tabs;
  final ValueChanged<String> onChanged;
  const _PeriodTabs({
    required this.value,
    required this.tabs,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
    child: Row(
      children: [
        for (final (key, label, n) in tabs)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _tab(key, label, n),
          ),
      ],
    ),
  );

  /// Each tab its own colour, like the order statuses (green, blue, black…).
  static const _colors = {
    'all': AppColors.brandDeep,
    'today': AppColors.positiveDeep,
    'week': AppColors.brand,
    'month': AppColors.brandBlack,
    'custom': AppColors.brandLight,
  };

  Widget _tab(String key, String label, int? n) {
    final on = value == key;
    final color = _colors[key] ?? AppColors.brand;
    return Material(
      color: on ? color : AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => onChanged(key),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? color : AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (key == 'custom') ...[
                Icon(
                  Icons.date_range_rounded,
                  size: 15,
                  color: on ? Colors.white : AppColors.textSecondary,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  color: on ? Colors.white : AppColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (n != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: on
                        ? Colors.white.withValues(alpha: 0.25)
                        : color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$n',
                    style: TextStyle(
                      color: on ? Colors.white : color,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
