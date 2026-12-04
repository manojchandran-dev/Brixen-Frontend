import 'package:flutter/material.dart';

/// A kind of file a channel takes (all go through one upload; the server
/// tells them apart): what it's called, where to download it, its look.
class ChannelUpload {
  /// orders · paid · upcoming · ads · gst (the API's kinds).
  final String kind;
  final String title;

  /// Where the seller downloads the file.
  final String howTo;
  final IconData icon;
  const ChannelUpload({
    required this.kind,
    required this.title,
    required this.howTo,
    required this.icon,
  });
}

/// A sales channel. Own Sale is the existing Sales list; an online channel
/// has its files (one upload for all) and a report. Adding Flipkart or Amazon means filling in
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
        title: 'Orders',
        howTo: 'Orders → Download (.csv)',
        icon: Icons.inventory_2_rounded,
      ),
      ChannelUpload(
        kind: 'paid',
        title: 'Payments — Paid',
        howTo: 'Payments → Previous payments (.zip or .xlsx)',
        icon: Icons.account_balance_rounded,
      ),
      ChannelUpload(
        kind: 'upcoming',
        title: 'Payments — Upcoming',
        howTo: 'Payments → Outstanding payments (.zip or .xlsx)',
        icon: Icons.schedule_rounded,
      ),
      ChannelUpload(
        kind: 'ads',
        title: 'Ads cost',
        howTo: 'Ads → Ads cost (.xlsx or .csv)',
        icon: Icons.campaign_rounded,
      ),
      ChannelUpload(
        kind: 'gst',
        title: 'GST report',
        howTo: 'GST → GST report (.zip, .xlsx or .csv)',
        icon: Icons.receipt_rounded,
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
