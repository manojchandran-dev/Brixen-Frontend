import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../shared/widgets/error_state.dart';
import '../../../sales/channels/domain/sales_channel.dart';
import '../data/channel_expense_datasource.dart';
import '../domain/channel_expenses.dart';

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
              _EmptyProducts(hasOrders: d.hasOrders, channel: channel),
            for (final p in d.products)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ProductRow(
                  product: p,
                  onTap: () => showCostEditor(context, channel, product: p),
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

/// One product: name, its costs per piece, or "Set costs".
class _ProductRow extends StatelessWidget {
  final ProductCost product;
  final VoidCallback onTap;
  const _ProductRow({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = product;
    final set = p.hasCost;
    final c = set ? AppColors.positiveDeep : AppColors.brand;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  set ? Icons.check_rounded : Icons.edit_note_rounded,
                  size: 20,
                  color: c,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (p.orders > 0)
                          '${p.orders} order${p.orders == 1 ? '' : 's'}',
                        if (p.sku != null && p.sku != p.name) 'SKU ${p.sku}',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textHint,
                        fontSize: 11.5,
                      ),
                    ),
                    if (set) ...[
                      const SizedBox(height: 6),
                      Text(
                        p.items
                            .map((i) => '${i.name} ${rupeesExact(i.amount)}')
                            .join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    set ? rupeesExact(p.perPiece) : 'Set costs',
                    style: TextStyle(
                      color: set ? AppColors.ink : AppColors.brand,
                      fontSize: set ? 15 : 12.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (set)
                    Text(
                      'per piece',
                      style: TextStyle(
                        color: AppColors.textHint,
                        fontSize: 10.5,
                      ),
                    ),
                ],
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.textHint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  final SalesChannel channel;
  const _HowItWorks({required this.channel});

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: AppColors.brand),
          const SizedBox(width: 8),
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
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.brand.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          line(
            Icons.check_circle_rounded,
            'Delivered and shipped orders: every cost × pieces.',
          ),
          line(
            Icons.assignment_return_rounded,
            'RTO and returns: only costs marked "lost on return" '
            '(packing, labour). The piece comes back to stock.',
          ),
          line(Icons.cancel_rounded, 'Cancelled orders: nothing.'),
        ],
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
                else
                  Text(
                    widget.product!.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                const SizedBox(height: 14),
                for (var i = 0; i < _rows.length; i++)
                  _CostRowField(
                    key: ObjectKey(_rows[i]),
                    row: _rows[i],
                    onChanged: () => setState(() {}),
                    onRemove: _rows.length == 1
                        ? null
                        : () => setState(() => _rows.removeAt(i).dispose()),
                  ),
                if (_rows.length < 12)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in more.take(3))
                        ActionChip(
                          avatar: const Icon(Icons.add_rounded, size: 16),
                          label: Text(s.$1),
                          onPressed: () =>
                              setState(() => _rows.add(_Row(s.$1, null, s.$2))),
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Other cost'),
                        onPressed: () =>
                            setState(() => _rows.add(_Row('', null, false))),
                      ),
                    ],
                  ),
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

/// One cost: name, ₹ per piece, remove; "lost on return" under it.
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
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 5,
                child: TextField(
                  controller: row.name,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => onChanged(),
                  decoration: const InputDecoration(
                    hintText: 'Cost name',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: TextField(
                  controller: row.amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d{0,2}'),
                    ),
                  ],
                  onChanged: (_) => onChanged(),
                  decoration: const InputDecoration(
                    prefixText: '₹ ',
                    hintText: '0',
                    isDense: true,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Remove',
                onPressed: onRemove,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: onRemove == null
                      ? Colors.transparent
                      : AppColors.textHint,
                ),
              ),
            ],
          ),
          InkWell(
            onTap: () {
              row.onReturn = !row.onReturn;
              onChanged();
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(
                    row.onReturn
                        ? Icons.check_box_rounded
                        : Icons.check_box_outline_blank_rounded,
                    size: 18,
                    color: row.onReturn ? AppColors.brand : AppColors.textHint,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Also lost on RTO / return',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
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
