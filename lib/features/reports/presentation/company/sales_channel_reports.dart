import 'package:flutter/material.dart';
import '../../../../shared/widgets/pill_segmented_control.dart';
import '../../../sales/channels/domain/sales_channel.dart';
import '../../../sales/channels/presentation/channel_view.dart';
import 'company_report_pages.dart';

/// Reports → Sales, split like the Sales menu: Own Sale (the bills report),
/// Meesho (bank money, ads, order status, orders by date, RTO, ad vs normal)
/// and Flipkart / Amazon (coming soon).
class SalesChannelReports extends StatefulWidget {
  const SalesChannelReports({super.key});

  @override
  State<SalesChannelReports> createState() => _SalesChannelReportsState();
}

class _SalesChannelReportsState extends State<SalesChannelReports>
    with AutomaticKeepAliveClientMixin {
  SalesChannel _channel = SalesChannel.own;

  // Keeps the picked channel when swiping between report tabs.
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
          child: PillSegmentedControl<SalesChannel>(
            value: _channel,
            height: 40,
            onChanged: (c) => setState(() => _channel = c),
            segments: [
              for (final c in SalesChannel.all)
                PillSegment(value: c, label: c.label),
            ],
          ),
        ),
        Expanded(
          child: _channel == SalesChannel.own
              ? const CompanySalesReport()
              : ChannelReportSection(
                  key: ValueKey(_channel.id),
                  channel: _channel,
                ),
        ),
      ],
    );
  }
}
