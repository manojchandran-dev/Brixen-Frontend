import 'package:flutter/material.dart';

/// An online channel's upload card: which file it takes and where to get it.
class ChannelUpload {
  /// orders · paid · upcoming (the API's upload kinds).
  final String kind;
  final String title;

  /// Where the seller downloads the file, step by step.
  final String howTo;
  final List<String> extensions;
  final IconData icon;
  const ChannelUpload({
    required this.kind,
    required this.title,
    required this.howTo,
    required this.extensions,
    required this.icon,
  });

  /// orders → `orders`; paid/upcoming → `payments?kind=`.
  bool get isPayment => kind != 'orders';
}

/// A sales channel tab. Own Sale is the existing Sales list; an online channel
/// has upload cards and a report. Adding Flipkart or Amazon means filling in
/// its uploads here and a parser on the server, not a new page.
class SalesChannel {
  final String id;
  final String label;

  /// One line under its name in the menu and the page title.
  final String description;
  final IconData icon;
  final List<ChannelUpload> uploads;

  /// Shown instead of uploads while the channel isn't supported yet.
  final bool comingSoon;
  const SalesChannel({
    required this.id,
    required this.label,
    required this.description,
    required this.icon,
    this.uploads = const [],
    this.comingSoon = false,
  });

  static const own = SalesChannel(
    id: 'own',
    label: 'Own Sale',
    description: 'Bills and invoices you make',
    icon: Icons.receipt_long_rounded,
  );

  static const meesho = SalesChannel(
    id: 'meesho',
    label: 'Meesho',
    description: 'Orders, payments and ads',
    icon: Icons.storefront_rounded,
    uploads: [
      ChannelUpload(
        kind: 'orders',
        title: 'Orders file',
        howTo: 'Supplier panel → Orders → Download (.csv)',
        extensions: ['csv', 'xlsx'],
        icon: Icons.inventory_2_rounded,
      ),
      ChannelUpload(
        kind: 'paid',
        title: 'Payment file — Paid',
        howTo:
            'Payments → Download → Previous payments → unzip '
            '(PREVIOUS_PAYMENT .xlsx)',
        extensions: ['xlsx'],
        icon: Icons.account_balance_rounded,
      ),
      ChannelUpload(
        kind: 'upcoming',
        title: 'Payment file — Upcoming',
        howTo:
            'Payments → Download → Outstanding payments → unzip '
            '(OUTSTANDING_PAYMENT .xlsx)',
        extensions: ['xlsx'],
        icon: Icons.schedule_rounded,
      ),
    ],
  );

  static const flipkart = SalesChannel(
    id: 'flipkart',
    label: 'Flipkart',
    description: 'Coming soon',
    icon: Icons.shopping_bag_rounded,
    comingSoon: true,
  );

  static const amazon = SalesChannel(
    id: 'amazon',
    label: 'Amazon',
    description: 'Coming soon',
    icon: Icons.local_shipping_rounded,
    comingSoon: true,
  );

  static const all = [own, meesho, flipkart, amazon];

  /// The channel for a `?channel=` value; Own Sale when missing or unknown.
  static SalesChannel byId(String? id) =>
      all.firstWhere((c) => c.id == id, orElse: () => own);
}
