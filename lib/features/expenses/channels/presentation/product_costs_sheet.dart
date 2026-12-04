import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../shared/widgets/error_state.dart';
import '../../../../shared/widgets/rich_card_shell.dart';
import '../../../sales/channels/domain/sales_channel.dart';
import '../data/channel_expense_datasource.dart';
import '../domain/channel_expenses.dart';

/// A long product name split for display: the part before the first " | "
/// as the title, the rest as details ("Pack of 5 Sets · Daily Wear").
(String, String?) productTitle(String name) {
  final parts = name
      .split('|')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.length < 2) return (name.trim(), null);
  return (parts.first, parts.skip(1).join(' · '));
}

/// After a product's costs change: the cost list and every expenses page of
/// the channel load again.
void refreshChannelCosts(WidgetRef ref, String channel) {
  ref.invalidate(channelProductCostsProvider(channel));
  ref.invalidate(channelExpensesProvider);
}

Widget _sheetShell(BuildContext sheet, Widget child, {double height = 0.9}) =>
    SafeArea(
      bottom: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheet).height * height,
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          16 + MediaQuery.viewPaddingOf(sheet).bottom,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: child,
      ),
    );

Widget _handle() => Center(
  child: Container(
    width: 36,
    height: 4,
    decoration: BoxDecoration(
      color: AppColors.border,
      borderRadius: BorderRadius.circular(2),
    ),
  ),
);

/// The channel's products and what each costs you; tap one to set its
/// costs. Costs are entered once and apply to every order of the product.
Future<void> showProductCostsSheet(
  BuildContext context,
  SalesChannel channel,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (sheet) => _sheetShell(sheet, ProductCostsList(channel: channel)),
);

/// The product list with costs (in a sheet, or on the page of a channel
/// whose orders can't be uploaded yet: [inPage]).
class ProductCostsList extends ConsumerWidget {
  final SalesChannel channel;
  final bool inPage;
  const ProductCostsList({
    super.key,
    required this.channel,
    this.inPage = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(channelProductCostsProvider(channel.id));
    final list = async.valueOrNull;
    final hasOrders = list?.hasOrders ?? !channel.comingSoon;
    final children = <Widget>[
      if (!inPage) ...[_handle(), const SizedBox(height: 14)],
      Text(
        'Product costs',
        style: TextStyle(
          color: AppColors.ink,
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
      ),
      const SizedBox(height: 3),
      Text(
        hasOrders
            ? 'Enter what one piece costs you, once per product. Every '
                  '${channel.label} order of it is costed for you.'
            : 'Enter what one piece costs you, once per product. When '
                  '${channel.label} orders can be uploaded, each one is '
                  'costed for you.',
        style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
      ),
      const SizedBox(height: 14),
      async.when(
        skipLoadingOnRefresh: true,
        loading: () => const Padding(
          padding: EdgeInsets.all(28),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => ErrorCard(
          error: e,
          onRetry: () =>
              ref.invalidate(channelProductCostsProvider(channel.id)),
        ),
        data: (d) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (d.products.isEmpty)
              _EmptyProducts(hasOrders: d.hasOrders, channel: channel)
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _CostsSummary(products: d.products),
              ),
            for (var i = 0; i < d.products.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ProductRow(
                  index: i + 1,
                  product: d.products[i],
                  onTap: () =>
                      showCostEditor(context, channel, product: d.products[i]),
                ),
              ),
          ],
        ),
      ),
      // Flipkart and Amazon: products are added by hand.
      if (!hasOrders) ...[
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: () => showCostEditor(context, channel),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Add a product'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
      const SizedBox(height: 10),
      _HowItWorks(channel: channel),
    ];
    if (inPage) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _EmptyProducts extends StatelessWidget {
  final bool hasOrders;
  final SalesChannel channel;
  const _EmptyProducts({required this.hasOrders, required this.channel});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    margin: const EdgeInsets.only(bottom: 10),
    decoration: BoxDecoration(
      color: AppColors.surfaceElevated,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      hasOrders
          ? 'No products yet: upload your ${channel.label} files in '
                'Sales → ${channel.label}, and they show here.'
          : 'No products yet. Add the products you sell on '
                '${channel.label} and what each costs you.',
      textAlign: TextAlign.center,
      style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
    ),
  );
}

// Colours for a product's costs, in order.
const _costColors = [
  AppColors.positiveDeep,
  AppColors.brand,
  AppColors.positive,
  AppColors.brandLight,
  AppColors.brandDeep,
  AppColors.brandBlack,
];

/// How many products have costs, the average cost of a piece, and how many
/// orders are costed.
class _CostsSummary extends StatelessWidget {
  final List<ProductCost> products;
  const _CostsSummary({required this.products});

  @override
  Widget build(BuildContext context) {
    final set = products.where((p) => p.hasCost).toList();
    final orders = products.fold<int>(0, (a, p) => a + p.orders);
    final costed = set.fold<int>(0, (a, p) => a + p.orders);
    final avg = set.isEmpty
        ? 0.0
        : set.fold<double>(0, (a, p) => a + p.perPiece) / set.length;
    final done = set.length == products.length;
    Widget stat(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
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
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: done
                      ? AppColors.positive
                      : Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  done ? Icons.verified_rounded : Icons.pending_actions_rounded,
                  size: 19,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${set.length} of ${products.length} products costed',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      done
                          ? 'Every order is costed for you'
                          : 'Orders of the others count as ₹0',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: products.isEmpty ? 0 : set.length / products.length,
              minHeight: 7,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              color: AppColors.positive,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              stat('Avg cost / piece', rupeesExact(avg)),
              stat('Orders costed', '$costed of $orders'),
              stat('Products', '${products.length}'),
            ],
          ),
        ],
      ),
    );
  }
}

/// One product card: number, name and details, orders and SKU; its costs
/// with a share bar and "lost on return" marks; per piece and per return.
/// No costs yet: a "Set costs" button.
class _ProductRow extends StatelessWidget {
  final int index;
  final ProductCost product;
  final VoidCallback onTap;
  const _ProductRow({
    required this.index,
    required this.product,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = product;
    final (title, details) = productTitle(p.name);
    final total = p.items.fold<double>(0, (a, i) => a + i.amount);
    Widget tag(IconData icon, String text, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Color.alphaBlend(c.withValues(alpha: 0.1), AppColors.surface),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: c),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: c,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
    // The same tinted card, accent edge and rotating colour as the other
    // modules' lists; the number badge takes the card's accent.
    final accent = RichCardShell.accentFor(index - 1);
    return RichCardShell.tinted(
      index: index - 1,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Name, details, orders and SKU.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(13),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Text(
                    '$index',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          height: 1.25,
                        ),
                      ),
                      if (details != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          details,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11.5,
                            height: 1.3,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (p.orders > 0)
                            tag(
                              Icons.shopping_bag_rounded,
                              '${p.orders} order${p.orders == 1 ? '' : 's'}',
                              AppColors.brand,
                            ),
                          if (p.sku != null && p.sku != p.name)
                            tag(
                              Icons.qr_code_2_rounded,
                              p.sku!,
                              AppColors.brandBlack,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.brand.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.edit_rounded,
                    size: 16,
                    color: AppColors.brand,
                  ),
                ),
              ],
            ),
          ),
          if (p.hasCost) ...[
            // The costs on a white panel (readable on every card tint):
            // share bar, one row per cost with aligned % and ₹, then per
            // piece and per return.
            Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.border.withValues(alpha: 0.7),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 8,
                      child: Row(
                        children: [
                          for (var i = 0; i < p.items.length; i++)
                            if (p.items[i].amount > 0)
                              Expanded(
                                flex: (p.items[i].amount / total * 1000)
                                    .round()
                                    .clamp(1, 1000),
                                child: Container(
                                  color: _costColors[i % _costColors.length],
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (var i = 0; i < p.items.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        color: AppColors.border.withValues(alpha: 0.5),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: _costColors[i % _costColors.length],
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Text(
                                  p.items[i].name,
                                  style: TextStyle(
                                    color: AppColors.ink,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (p.items[i].onReturn)
                                  tag(
                                    Icons.keyboard_return_rounded,
                                    'on return',
                                    AppColors.positiveDeep,
                                  ),
                              ],
                            ),
                          ),
                          SizedBox(
                            width: 40,
                            child: Text(
                              total > 0
                                  ? '${(p.items[i].amount / total * 100).round()}%'
                                  : '',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 72,
                            child: Text(
                              rupeesExact(p.items[i].amount),
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: AppColors.ink,
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: _Figure(
                          icon: Icons.local_shipping_rounded,
                          label: 'Each delivered piece',
                          value: rupeesExact(p.perPiece),
                          color: AppColors.brand,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _Figure(
                          icon: Icons.keyboard_return_rounded,
                          label: 'Each RTO / return',
                          value: rupeesExact(p.perReturn),
                          color: AppColors.positiveDeep,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ] else
            Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              decoration: BoxDecoration(
                color: AppColors.brand.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'No costs yet: its orders count as ₹0.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  FilledButton(
                    onPressed: onTap,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Set costs'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A figure tile: icon, value and what it is, on a soft tint of [color].
class _Figure extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  const _Figure({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Row(
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 16, color: Colors.white),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _HowItWorks extends StatelessWidget {
  final SalesChannel channel;
  const _HowItWorks({required this.channel});

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, String text, [Color c = AppColors.brand]) =>
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                child: Icon(icon, size: 13, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        );
    return RichCardShell(
      accentColor: AppColors.brand,
      backgroundColor: AppColors.surface,
      edgeColor: AppColors.brand,
      showAccentBar: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'How each order is costed',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
              ),
            ),
            line(
              Icons.check_rounded,
              'Delivered and shipped orders: every cost × pieces.',
              AppColors.positiveDeep,
            ),
            line(
              Icons.keyboard_return_rounded,
              'RTO and returns: only costs marked "on return" '
              '(packing, labour). The piece comes back to stock.',
            ),
            line(
              Icons.close_rounded,
              'Cancelled orders: nothing.',
              AppColors.brandBlack,
            ),
          ],
        ),
      ),
    );
  }
}

/// Edits one product's costs (or adds a product, for a channel without
/// orders: [product] null). Saves on the server and refreshes the lists.
Future<void> showCostEditor(
  BuildContext context,
  SalesChannel channel, {
  ProductCost? product,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (sheet) => Padding(
    // Above the keyboard.
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
    child: _sheetShell(
      sheet,
      _CostEditor(channel: channel, product: product),
      height: 0.92,
    ),
  ),
);

class _Row {
  final TextEditingController name;
  final TextEditingController amount;
  bool onReturn;
  _Row(String n, double? a, this.onReturn)
    : name = TextEditingController(text: n),
      amount = TextEditingController(
        text: a == null
            ? ''
            : a == a.roundToDouble()
            ? a.toStringAsFixed(0)
            : a.toStringAsFixed(2),
      );

  double get value => double.tryParse(amount.text.trim()) ?? 0;

  void dispose() {
    name.dispose();
    amount.dispose();
  }
}

class _CostEditor extends ConsumerStatefulWidget {
  final SalesChannel channel;
  final ProductCost? product;
  const _CostEditor({required this.channel, this.product});

  @override
  ConsumerState<_CostEditor> createState() => _CostEditorState();
}

class _CostEditorState extends ConsumerState<_CostEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.product?.name ?? '',
  );
  late final List<_Row> _rows = widget.product?.hasCost == true
      ? [
          for (final i in widget.product!.items)
            _Row(i.name, i.amount, i.onReturn),
        ]
      // A start: the piece itself, packing and labour.
      : [
          _Row('Product', null, false),
          _Row('Packing', null, true),
          _Row('Labour', null, true),
        ];
  bool _saving = false;
  String? _error;

  static const _suggested = [
    ('Product', false),
    ('Packing', true),
    ('Labour', true),
    ('Printing', false),
    ('Courier bag', true),
    ('Tag & label', true),
  ];

  @override
  void dispose() {
    _name.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  bool get _isNew => widget.product == null;

  Future<void> _save({bool clear = false}) async {
    final name = _name.text.trim();
    if (_isNew && name.isEmpty) {
      setState(() => _error = 'Enter the product name');
      return;
    }
    final items = clear
        ? <CostItem>[]
        : [
            for (final r in _rows)
              if (r.amount.text.trim().isNotEmpty)
                CostItem(
                  name: r.name.text.trim(),
                  amount: r.value,
                  onReturn: r.onReturn,
                ),
          ];
    if (!clear && items.any((i) => i.name.isEmpty)) {
      setState(() => _error = 'Give every cost a name');
      return;
    }
    if (!clear && items.isEmpty) {
      setState(() => _error = 'Add at least one cost');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(channelExpenseDatasourceProvider)
          .saveProduct(
            widget.channel.id,
            widget.product?.key ?? name,
            name.isEmpty ? (widget.product?.name ?? '') : name,
            items,
          );
      if (!mounted) return;
      refreshChannelCosts(ref, widget.channel.id);
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      messenger?.showSnackBar(
        SnackBar(content: Text(clear ? 'Costs removed' : 'Costs saved')),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final perPiece = _rows.fold<double>(0, (a, r) => a + r.value);
    final perReturn = _rows
        .where((r) => r.onReturn)
        .fold<double>(0, (a, r) => a + r.value);
    final names = {for (final r in _rows) r.name.text.trim().toLowerCase()};
    final more = [
      for (final s in _suggested)
        if (!names.contains(s.$1.toLowerCase())) s,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _handle(),
        const SizedBox(height: 14),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _isNew ? 'Add a product' : 'Costs per piece',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                if (_isNew)
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 4),
                    child: TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Product name',
                        isDense: true,
                      ),
                    ),
                  )
                else ...[
                  Text(
                    productTitle(widget.product!.name).$1,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                    ),
                  ),
                  if (productTitle(widget.product!.name).$2 != null)
                    Text(
                      productTitle(widget.product!.name).$2!,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                        height: 1.3,
                      ),
                    ),
                ],
                const SizedBox(height: 14),
                // The costs, one card with a row each.
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < _rows.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: AppColors.border.withValues(alpha: 0.6),
                          ),
                        _CostRowField(
                          key: ObjectKey(_rows[i]),
                          row: _rows[i],
                          onChanged: () => setState(() {}),
                          onRemove: _rows.length == 1
                              ? null
                              : () =>
                                    setState(() => _rows.removeAt(i).dispose()),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_rows.length < 12) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in more.take(3))
                        _AddPill(
                          label: s.$1,
                          onTap: () =>
                              setState(() => _rows.add(_Row(s.$1, null, s.$2))),
                        ),
                      _AddPill(
                        label: 'Other cost',
                        onTap: () =>
                            setState(() => _rows.add(_Row('', null, false))),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _Totals(perPiece: perPiece, perReturn: perReturn),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            if (widget.product?.hasCost == true) ...[
              TextButton(
                onPressed: _saving ? null : () => _save(clear: true),
                child: const Text('Remove costs'),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : const Text('Save costs'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// "+ Packing": adds a cost row.
class _AddPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _AddPill({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.brand.withValues(alpha: 0.08),
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add_rounded, size: 16, color: AppColors.brand),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.brand,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// One cost: its name, "lost on return" under it, ₹ per piece, remove.
class _CostRowField extends StatelessWidget {
  final _Row row;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;
  const _CostRowField({
    super.key,
    required this.row,
    required this.onChanged,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final on = row.onReturn;
    final tone = on ? AppColors.brand : AppColors.textHint;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: row.name,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => onChanged(),
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                  decoration: InputDecoration.collapsed(
                    hintText: 'Cost name',
                    hintStyle: TextStyle(
                      color: AppColors.textHint,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                // Tap to switch: lost on RTO / return, or not.
                GestureDetector(
                  onTap: () {
                    row.onReturn = !row.onReturn;
                    onChanged();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: on
                          ? AppColors.brand.withValues(alpha: 0.1)
                          : AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          on
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 14,
                          color: tone,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Lost on RTO / return',
                            style: TextStyle(
                              color: on
                                  ? AppColors.brand
                                  : AppColors.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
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
          const SizedBox(width: 10),
          SizedBox(
            width: 96,
            child: TextField(
              controller: row.amount,
              textAlign: TextAlign.right,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              onChanged: (_) => onChanged(),
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
              decoration: InputDecoration(
                prefixText: '₹ ',
                prefixStyle: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                hintText: '0',
                hintStyle: TextStyle(color: AppColors.textHint),
                isDense: true,
                filled: true,
                fillColor: AppColors.surfaceElevated,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: AppColors.brand,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Remove',
            visualDensity: VisualDensity.compact,
            onPressed: onRemove,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: onRemove == null ? Colors.transparent : AppColors.textHint,
            ),
          ),
        ],
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  final double perPiece;
  final double perReturn;
  const _Totals({required this.perPiece, required this.perReturn});

  @override
  Widget build(BuildContext context) {
    Widget cell(String label, double v, Color c) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
            ),
            const SizedBox(height: 2),
            Text(
              rupeesExact(v),
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
    return Row(
      children: [
        cell('Each delivered piece', perPiece, AppColors.positiveDeep),
        const SizedBox(width: 10),
        cell('Each RTO / return', perReturn, AppColors.brand),
      ],
    );
  }
}
