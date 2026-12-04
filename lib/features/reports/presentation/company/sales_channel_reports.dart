import 'package:flutter/material.dart';
import '../../../../shared/widgets/pill_segmented_control.dart';
import '../../../expenses/channels/presentation/channel_money_report.dart';
import '../../../sales/channels/domain/sales_channel.dart';
import '../../../sales/channels/presentation/channel_view.dart';
import 'company_report_pages.dart';

/// Reports → Sales, split like the Sales menu: Own Sale (the bills report),
/// Meesho (bank money, ads, order status, orders by date, RTO, ad vs normal)
/// and Flipkart / Amazon (coming soon).
class SalesChannelReports extends StatelessWidget {
  const SalesChannelReports({super.key});

  @override
  Widget build(BuildContext context) => ChannelSplitReport(
    own: const CompanySalesReport(),
    channel: (c) => ChannelReportSection(key: ValueKey(c.id), channel: c),
  );
}

/// Reports → Expenses: Own (expenses you enter, salaries) and each
/// channel's expenses (product costs, its charges, ads).
class ExpenseChannelReports extends StatelessWidget {
  const ExpenseChannelReports({super.key});

  @override
  Widget build(BuildContext context) => ChannelSplitReport(
    own: const CompanyExpenseReport(),
    channel: (c) => ChannelMoneyReport(key: ValueKey(c.id), channel: c),
  );
}

/// Reports → Profit: Own (bills − cost of goods − expenses) and each
/// channel's profit (sales − product costs, its charges, ads).
class ProfitChannelReports extends StatelessWidget {
  const ProfitChannelReports({super.key});

  @override
  Widget build(BuildContext context) => ChannelSplitReport(
    own: const CompanyProfitLossReport(),
    channel: (c) =>
        ChannelMoneyReport(key: ValueKey(c.id), channel: c, profit: true),
  );
}

/// A report split by sales channel: Own · Meesho · Flipkart · Amazon pills
/// on top, [own] or [channel]'s report under them.
class ChannelSplitReport extends StatefulWidget {
  final Widget own;
  final Widget Function(SalesChannel channel) channel;
  const ChannelSplitReport({
    super.key,
    required this.own,
    required this.channel,
  });

  @override
  State<ChannelSplitReport> createState() => _ChannelSplitReportState();
}

class _ChannelSplitReportState extends State<ChannelSplitReport>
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
              ? widget.own
              : widget.channel(_channel),
        ),
      ],
    );
  }
}
