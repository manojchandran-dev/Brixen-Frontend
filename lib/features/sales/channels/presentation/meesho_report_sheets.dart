import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../reports/presentation/company/calc_sheet.dart';
import '../domain/channel_report.dart';

// Sheets that show where each tile in Reports → Sales → Meesho comes from.

String _p(double v) => rupeesPaise(v);
final _day = DateFormat('d MMM yyyy');
String _date(String ymd) {
  final d = DateTime.tryParse(ymd);
  return d == null ? ymd : _day.format(d);
}

String _orders(int n) => '$n order${n == 1 ? '' : 's'}';

/// One line per bank day: the date, "N orders · order money − ads".
CalcLine _bankLine(BankDay d) => CalcLine.plus(
  _date(d.date),
  _p(d.youGet),
  note: d.orders == 0
      ? 'Ads only: − ${_p(d.adsCut)}'
      : '${_orders(d.orders)} · ${_p(d.orderMoney)}'
            '${d.adsCut > 0 ? ' − ads ${_p(d.adsCut)}' : ''}',
);

Future<void> showOrderMoneySheet(BuildContext context, MeeshoReport r) =>
    showCalcSheet(
      context,
      title: 'Order money',
      icon: Icons.payments_rounded,
      color: AppColors.brand,
      value: _p(r.orderMoney),
      subtitle: 'What Meesho pays for your orders, after its charges',
      sections: [
        CalcSection('Where it is', [
          CalcLine.plus(
            'Received in bank',
            _p(r.received),
            note: 'Sent by Meesho (after it took ads out)',
          ),
          CalcLine.plus(
            'Payment dated',
            _p(r.comingSoon),
            note: 'Has a payment date, not sent yet',
          ),
          CalcLine.plus(
            'After delivery',
            _p(r.afterDelivery),
            note: 'No payment date yet',
          ),
          CalcLine.plus(
            'Kept by Meesho for ads',
            _p(r.adsCut),
            note: 'Taken out of the payments',
          ),
          CalcLine.equals('Order money', _p(r.orderMoney)),
        ]),
      ],
      footnote:
          'Order money is the "Final settlement" in the payment files: the '
          'sale price less Meesho commission, shipping, fees and TCS / TDS. '
          'Reports → Profit & Loss → Meesho shows it as net sales.',
    );

Future<void> showReceivedSheet(BuildContext context, MeeshoReport r) {
  final days = r.bank.where((d) => d.received).toList();
  return showCalcSheet(
    context,
    title: 'Received in bank',
    icon: Icons.account_balance_rounded,
    color: AppColors.positiveDeep,
    value: _p(r.received),
    subtitle: '${days.length} payment${days.length == 1 ? '' : 's'}',
    sections: [
      CalcSection('Each payment', [
        for (final d in days) _bankLine(d),
        CalcLine.equals('Received in bank', _p(r.received)),
      ]),
    ],
    footnote:
        'A payment counts as received once the Paid file has its '
        'Transaction ID. Meesho takes the ads out before sending, so each '
        "day's money is its order money less that day's ads.",
  );
}

Future<void> showDatedSheet(BuildContext context, MeeshoReport r) {
  final days = r.bank.where((d) => !d.received).toList();
  return showCalcSheet(
    context,
    title: 'Payment dated',
    icon: Icons.schedule_rounded,
    color: AppColors.brandDeep,
    value: _p(r.comingSoon),
    subtitle: 'Has a payment date, not in the bank yet',
    sections: [
      CalcSection('Each payment date', [
        for (final d in days)
          CalcLine.plus(
            '${_date(d.date)}${d.processing ? ' · processing' : ''}',
            _p(d.youGet),
            note: _bankLine(d).note,
          ),
        CalcLine.equals('Payment dated', _p(r.comingSoon)),
      ]),
    ],
    footnote:
        'Processing: the date has passed but Meesho has not sent it yet '
        '(no Transaction ID). Upcoming: the date is still ahead.',
  );
}

Future<void> showAfterDeliverySheet(BuildContext context, MeeshoReport r) =>
    showCalcSheet(
      context,
      title: 'After delivery',
      icon: Icons.local_shipping_rounded,
      color: AppColors.accentTeal,
      value: _p(r.afterDelivery),
      subtitle: 'Order money with no payment date yet',
      sections: [
        CalcSection('Orders', [
          CalcLine('Shipped (on the way)', '${r.statusCounts['Shipped'] ?? 0}'),
          CalcLine.equals('Order money waiting', _p(r.afterDelivery)),
        ]),
      ],
      footnote:
          'Meesho gives a payment date once an order is delivered and the '
          'return window ends. Then it moves to Payment dated.',
    );

Future<void> showOrderCountSheet(BuildContext context, MeeshoReport r) {
  const order = ['Delivered', 'Shipped', 'RTO', 'Returned', 'Cancelled'];
  final keys = [
    ...order.where(r.statusCounts.containsKey),
    ...r.statusCounts.keys.where((k) => !order.contains(k)),
  ];
  const notes = {
    'Delivered': 'Reached the customer',
    'Shipped': 'On the way',
    'RTO': 'Came back before delivery',
    'Returned': 'Returned by the customer',
    'Cancelled': 'Never sent',
    'Needs check': 'Status not clear in the files',
  };
  return showCalcSheet(
    context,
    title: 'Orders',
    icon: Icons.inventory_2_rounded,
    color: AppColors.brandDeep,
    value: '${r.orders}',
    subtitle: 'All orders placed in this period',
    sections: [
      CalcSection('By status', [
        for (final k in keys)
          if ((r.statusCounts[k] ?? 0) > 0)
            CalcLine.plus(k, '${r.statusCounts[k]}', note: notes[k]),
        CalcLine.equals('Orders', '${r.orders}'),
      ]),
    ],
  );
}

Future<void> showDeliveredSheet(BuildContext context, MeeshoReport r) {
  final rto = r.statusCounts['RTO'] ?? 0;
  final returned = r.statusCounts['Returned'] ?? 0;
  final cancelled = r.statusCounts['Cancelled'] ?? 0;
  final sent = r.orders - cancelled;
  String pct(int n) => sent > 0 ? '${(n / sent * 100).round()}%' : '—';
  return showCalcSheet(
    context,
    title: 'Delivered',
    icon: Icons.check_circle_rounded,
    color: AppColors.positiveDeep,
    value: '${r.delivered}',
    subtitle: '${pct(r.delivered)} of the orders sent',
    sections: [
      CalcSection('Orders sent', [
        CalcLine('All orders', '${r.orders}'),
        CalcLine.minus('Cancelled', '$cancelled', note: 'Never sent'),
        CalcLine.equals('Sent', '$sent'),
      ]),
      CalcSection('How they ended', [
        CalcLine('Delivered', '${r.delivered} · ${pct(r.delivered)}'),
        CalcLine(
          'Shipped',
          '${r.statusCounts['Shipped'] ?? 0} · '
              '${pct(r.statusCounts['Shipped'] ?? 0)}',
        ),
        CalcLine('RTO', '$rto · ${pct(rto)}'),
        if (returned > 0) CalcLine('Returned', '$returned · ${pct(returned)}'),
      ]),
    ],
  );
}
