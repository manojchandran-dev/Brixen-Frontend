import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../reports/presentation/company/calc_sheet.dart';
import '../../../sales/channels/domain/sales_channel.dart';
import '../domain/channel_expenses.dart';
import 'product_costs_sheet.dart';

// Sheets that show where each number in a channel's Expenses / Profit
// report comes from: tap a tile (or a "Where the money goes" row).

String _p(double v) => rupeesPaise(v);
String _n(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';
String _month(String ym) =>
    DateFormat('MMMM yyyy').format(DateTime.parse('$ym-01'));

/// Product costs lost on RTOs / returns (the costs marked "lost on return").
double _returnCosts(ChannelExpenses d) => [
  for (final s in d.breakdown)
    for (final p in s.products) p.each * p.returnedPieces,
].fold(0.0, (a, b) => a + b);

List<CalcLine> _costNames(ChannelExpenses d) => [
  for (final s in d.breakdown)
    if (s.kind == 'product')
      CalcLine.plus(
        s.name,
        _p(s.amount),
        note: s.products.isEmpty
            ? null
            : '${_n(s.products.fold(0, (a, p) => a + p.pieces), 'piece')} '
                  'across ${_n(s.products.length, 'product')}',
      ),
];

// ---------------------------------------------------------------- Expenses

Future<void> showTotalExpensesSheet(
  BuildContext context,
  ChannelExpenses d,
  SalesChannel c,
) => showCalcSheet(
  context,
  title: 'Total expenses',
  icon: Icons.receipt_long_rounded,
  color: AppColors.brand,
  value: _p(d.total),
  subtitle: '${_n(d.orders, 'order')} in this period',
  sections: [
    CalcSection("How it's worked out", [
      CalcLine.plus(
        'Product costs',
        _p(d.productCost),
        note: 'Your costs per piece × pieces sent',
      ),
      CalcLine.plus(
        '${c.label} charges',
        _p(d.charges),
        note: 'What ${c.label} kept from the order money',
      ),
      CalcLine.plus('Ads', _p(d.ads), note: 'Ad cost for these days'),
      CalcLine.equals('Total expenses', _p(d.total)),
    ]),
  ],
  footnote: 'Tap Product costs, ${c.label} charges or Ads for their details.',
);

Future<void> showProductCostsDetail(
  BuildContext context,
  ChannelExpenses d,
  SalesChannel c,
) => showCalcSheet(
  context,
  title: 'Product costs',
  icon: Icons.checkroom_rounded,
  color: AppColors.positiveDeep,
  value: _p(d.productCost),
  subtitle: 'From the costs you set for each product',
  sections: [
    CalcSection("How it's worked out", [
      ..._costNames(d),
      CalcLine.equals('Product costs', _p(d.productCost)),
    ]),
  ],
  extra: [
    for (final s in d.breakdown)
      if (s.kind == 'product' && s.products.isNotEmpty) SliceProducts(s),
  ],
  footnote:
      'Each delivered or shipped piece gets every cost. An RTO or return '
      'gets only the costs marked "lost on return". Cancelled orders get '
      'nothing.${d.uncostedOrders > 0 ? ' ${_n(d.uncostedOrders, 'order')} '
                'of products without costs count as ₹0.' : ''}',
);

/// One cost name (e.g. "Printing"): each product, pieces × cost.
Future<void> showCostItemSheet(BuildContext context, ExpenseSlice s) =>
    showCalcSheet(
      context,
      title: s.name,
      icon: Icons.checkroom_rounded,
      color: AppColors.positiveDeep,
      value: _p(s.amount),
      subtitle: s.products.isEmpty
          ? null
          : '${_n(s.products.fold(0, (a, p) => a + p.pieces), 'piece')} across '
                '${_n(s.products.length, 'product')}',
      sections: [
        CalcSection("How it's worked out", [
          for (final p in s.products)
            CalcLine.plus(
              productTitle(p.product).$1,
              _p(p.amount),
              note: '${_n(p.pieces, 'piece')} × ${_p(p.each)}',
            ),
          CalcLine.equals(s.name, _p(s.amount)),
        ]),
      ],
      extra: [SliceProducts(s, title: 'Pieces by product')],
      footnote:
          'Pieces = delivered and shipped pieces, plus RTO / returned pieces '
          'when "${s.name}" is marked lost on return.',
    );

Future<void> showChargesSheet(
  BuildContext context,
  ChannelExpenses d,
  SalesChannel c,
) => showCalcSheet(
  context,
  title: '${c.label} charges',
  icon: Icons.storefront_rounded,
  color: AppColors.brandDeep,
  value: _p(d.charges),
  subtitle: 'What ${c.label} kept from your order money',
  sections: [
    CalcSection("How it's worked out", [
      CalcLine.plus(
        'Sale price of paid orders',
        _p(d.salesPaid),
        note: 'Orders whose ${c.label} payment is in (RTOs count ₹0)',
      ),
      CalcLine.minus(
        'What ${c.label} paid for them',
        _p(d.salesPaid - d.charges),
        note: 'From the payment files (less on RTOs: return shipping)',
      ),
      CalcLine.equals('${c.label} charges', _p(d.charges)),
    ]),
  ],
  footnote:
      'Charges are commission, shipping, fees, TCS / TDS and return '
      'shipping.${d.chargesWaiting > 0 ? ' ${_n(d.chargesWaiting, 'order')} '
                'not in a payment file yet: their charges come later.' : ''}',
);

Future<void> showAdsSheet(
  BuildContext context,
  ChannelExpenses d,
  SalesChannel c,
) {
  final months = [
    for (final m in d.months)
      if (m.ads > 0) m,
  ];
  return showCalcSheet(
    context,
    title: 'Ads',
    icon: Icons.campaign_rounded,
    color: AppColors.brandLight,
    value: _p(d.ads),
    subtitle: 'From your ${c.label} ads cost file',
    sections: [
      CalcSection('By month', [
        for (final m in months) CalcLine.plus(_month(m.month), _p(m.ads)),
        CalcLine.equals('Ads', _p(d.ads)),
      ]),
    ],
    footnote:
        '${c.label} charges ads per day, not per order, so they are counted '
        'by the ad day and are not split by product.',
  );
}

Future<void> showOrdersSheet(BuildContext context, ChannelExpenses d) {
  final returned = d.returnedOrders - d.rtoOrders;
  return showCalcSheet(
    context,
    title: 'Orders',
    icon: Icons.inventory_2_rounded,
    color: AppColors.positiveDeep,
    value: '${d.orders}',
    subtitle: 'Orders with expenses (not cancelled)',
    sections: [
      CalcSection("How it's worked out", [
        CalcLine.plus('Delivered', '${d.deliveredOrders}'),
        if (d.shippedOrders > 0)
          CalcLine.plus(
            'Shipped',
            '${d.shippedOrders}',
            note: 'On the way: not delivered yet',
          ),
        if (d.rtoOrders > 0)
          CalcLine.plus(
            'RTO',
            '${d.rtoOrders}',
            note: 'Came back before delivery',
          ),
        if (returned > 0)
          CalcLine.plus(
            'Returned',
            '$returned',
            note: 'Returned by the customer',
          ),
        CalcLine.equals('Orders', '${d.orders}'),
      ]),
      if (d.cancelledOrders > 0)
        CalcSection('Not counted', [
          CalcLine(
            'Cancelled',
            '${d.cancelledOrders}',
            note: 'Never sent: no sale, no costs',
          ),
        ]),
    ],
  );
}

Future<void> showPerOrderSheet(BuildContext context, ChannelExpenses d) {
  final per = d.orders > 0 ? d.total / d.orders : 0.0;
  return showCalcSheet(
    context,
    title: 'Expenses per order',
    icon: Icons.functions_rounded,
    color: AppColors.brandBlack,
    value: _p(per),
    sections: [
      CalcSection("How it's worked out", [
        CalcLine('Total expenses', _p(d.total)),
        CalcLine('÷ Orders', '${d.orders}'),
        CalcLine.equals('Per order', _p(per)),
      ]),
    ],
    footnote: 'An average over all orders, RTOs and returns included.',
  );
}

// ------------------------------------------------------------------ Profit

Future<void> showNetSalesSheet(
  BuildContext context,
  ChannelExpenses d,
  SalesChannel c,
) => showCalcSheet(
  context,
  title: 'Net sales',
  icon: Icons.point_of_sale_rounded,
  color: AppColors.brand,
  value: _p(d.payout),
  subtitle: 'What ${c.label} pays you for the orders',
  sections: [
    CalcSection("How it's worked out", [
      CalcLine.plus(
        'Sale price',
        _p(d.sales),
        note:
            '${_n(d.deliveredOrders, 'delivered order')}'
            '${d.shippedOrders > 0 ? ' + ${d.shippedOrders} shipped' : ''}',
      ),
      CalcLine.minus(
        '${c.label} charges',
        _p(d.charges),
        note: 'Commission, shipping, fees, return shipping',
      ),
      CalcLine.equals('Net sales', _p(d.payout)),
    ]),
    if (d.returnedOrders > 0)
      CalcSection('Not in sales', [
        CalcLine(
          'RTO / returns',
          _n(d.returnedOrders, 'order'),
          note: 'Would have sold for ${_p(d.returnedValue)}',
        ),
      ]),
  ],
  footnote:
      'The same as the order money in Reports → Sales → ${c.label} for '
      'the same days.',
);

Future<void> showTotalCostsSheet(
  BuildContext context,
  ChannelExpenses d,
  SalesChannel c,
) => showCalcSheet(
  context,
  title: 'Total costs',
  icon: Icons.receipt_long_rounded,
  color: AppColors.brandDeep,
  value: _p(d.productCost + d.ads),
  subtitle: 'Your costs: products and ads',
  sections: [
    CalcSection("How it's worked out", [
      ..._costNames(d),
      CalcLine.plus('Ads', _p(d.ads)),
      CalcLine.equals('Total costs', _p(d.productCost + d.ads)),
    ]),
  ],
  footnote:
      '${c.label} charges are not here: they are already taken out of net '
      'sales.',
);

Future<void> showNetProfitSheet(
  BuildContext context,
  ChannelExpenses d,
  SalesChannel c,
) {
  final gain = d.profit >= 0;
  final margin = d.payout > 0 ? d.profit / d.payout * 100 : 0.0;
  final sold = d.deliveredOrders + d.shippedOrders;
  return showCalcSheet(
    context,
    title: gain ? 'Net profit' : 'Net loss',
    icon: gain ? Icons.savings_rounded : Icons.trending_down_rounded,
    color: gain ? AppColors.positiveDeep : AppColors.brandBlack,
    value: _p(d.profit),
    subtitle: '${margin.toStringAsFixed(1)}% of net sales',
    sections: [
      CalcSection("How it's worked out", [
        CalcLine.plus('Net sales', _p(d.payout), note: 'What ${c.label} pays'),
        CalcLine.minus('Product costs', _p(d.productCost)),
        CalcLine.minus('Ads', _p(d.ads)),
        CalcLine.equals(gain ? 'Net profit' : 'Net loss', _p(d.profit)),
      ]),
      if (sold > 0)
        CalcSection('Per order', [
          CalcLine(
            'Profit per sold order',
            _p(d.profit / sold),
            note: '${_p(d.profit)} ÷ ${_n(sold, 'sold order')}',
          ),
        ]),
    ],
  );
}

Future<void> showReturnsSheet(
  BuildContext context,
  ChannelExpenses d,
  SalesChannel c,
) {
  final returned = d.returnedOrders - d.rtoOrders;
  final lost = _returnCosts(d);
  return showCalcSheet(
    context,
    title: 'RTO / returns',
    icon: Icons.keyboard_return_rounded,
    color: AppColors.brandBlack,
    value: '${d.returnedOrders}',
    subtitle: 'Orders that came back',
    sections: [
      CalcSection('Orders', [
        CalcLine.plus('RTO', '${d.rtoOrders}', note: 'Back before delivery'),
        CalcLine.plus('Returned', '$returned', note: 'Returned by customer'),
        CalcLine.equals('RTO / returns', '${d.returnedOrders}'),
      ]),
      CalcSection('What they cost you', [
        CalcLine(
          'Sales lost',
          _p(d.returnedValue),
          note: 'Their sale price: counted as ₹0 in sales',
        ),
        CalcLine(
          'Product costs lost',
          _p(lost),
          note: 'Only the costs marked "lost on return"',
        ),
      ]),
    ],
    footnote: "${c.label}'s return shipping on these is in ${c.label} charges.",
  );
}

/// A card listing a cost name's products: pieces (sold / returned) × the
/// cost of one piece = the amount.
class SliceProducts extends StatelessWidget {
  final ExpenseSlice slice;
  final String? title;
  const SliceProducts(this.slice, {super.key, this.title});

  @override
  Widget build(BuildContext context) => CalcCard(
    title: title ?? slice.name,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < slice.products.length; i++) ...[
          if (i > 0) Divider(height: 1, color: AppColors.border),
          _ProductLine(slice.products[i]),
        ],
        if (slice.products.length > 1) ...[
          Divider(height: 1, color: AppColors.border),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Total',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  _p(slice.amount),
                  style: TextStyle(
                    color: AppColors.positiveDeep,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

class _ProductLine extends StatelessWidget {
  final SliceProduct p;
  const _ProductLine(this.p);

  @override
  Widget build(BuildContext context) {
    final (title, details) = productTitle(p.product);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
                if (details != null && details.isNotEmpty)
                  Text(
                    details,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.textHint, fontSize: 11),
                  ),
                const SizedBox(height: 3),
                Text(
                  [
                    '${p.soldPieces} sold',
                    if (p.returnedPieces > 0)
                      '${p.returnedPieces} RTO / return',
                  ].join(' + '),
                  style: TextStyle(
                    color: AppColors.textSecondary,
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
                _p(p.amount),
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                '${p.pieces} × ${_p(p.each)}',
                style: TextStyle(color: AppColors.textHint, fontSize: 11.5),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
