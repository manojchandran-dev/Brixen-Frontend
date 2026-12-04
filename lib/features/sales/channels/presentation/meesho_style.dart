import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';

// Colours and small bits shared by the Meesho report and order list.

final _day = DateFormat('d MMM yyyy');

/// "26 Nov 2026" from YYYY-MM-DD; "—" when missing.
String meeshoDate(String? ymd) =>
    ymd == null ? '—' : _day.format(DateTime.parse(ymd));

const meeshoStatusColors = {
  'Delivered': AppColors.positiveDeep,
  'Shipped': AppColors.brand,
  'Cancelled': AppColors.accentSlate,
  'RTO': AppColors.dangerFill,
  // Delivered, then sent back by the customer.
  'Returned': AppColors.accentViolet,
  'Needs check': AppColors.accentGold,
};
Color meeshoStatusColor(String s) =>
    meeshoStatusColors[s] ?? AppColors.accentGold;

Color meeshoPaymentColor(String p) => switch (p) {
  'Paid' => AppColors.positiveDeep,
  'Scheduled' => AppColors.brand,
  'After delivery' => AppColors.accentTeal,
  'Returned (₹0)' => AppColors.dangerFill,
  'Not applicable' => AppColors.accentSlate,
  _ => AppColors.accentGold,
};

Widget meeshoPill(String s, Color c) => Container(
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
String meeshoShortNo(String no) {
  final base = no.split('_').first;
  return '#${base.length > 8 ? base.substring(base.length - 8) : base}';
}

IconData meeshoStatusIcon(String s) => switch (s) {
  'Delivered' => Icons.check_circle_rounded,
  'Shipped' => Icons.local_shipping_rounded,
  'Cancelled' => Icons.cancel_rounded,
  'RTO' => Icons.assignment_return_rounded,
  'Returned' => Icons.keyboard_return_rounded,
  _ => Icons.help_rounded,
};
