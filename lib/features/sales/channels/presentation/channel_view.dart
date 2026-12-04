import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../reports/presentation/company/company_report_kit.dart';
import '../../../reports/presentation/company/company_reports_data.dart';
import '../../../reports/presentation/superadmin/report_kit.dart';
import '../../../reports/presentation/superadmin/superadmin_reports_data.dart';
import '../../../permissions/presentation/providers/module_access_provider.dart';
import '../data/channel_datasource.dart';
import '../domain/sales_channel.dart';
import 'channel_upload_sheet.dart';
import 'meesho_orders_view.dart';
import 'meesho_report_view.dart';

/// An online channel's page in Sales (picked in the menu): its order list
/// — status tabs, search and filter — or the "upload your files" card when
/// nothing is uploaded yet. The app bar's + opens the upload sheet. The
/// charts are in Reports → Sales ([ChannelReportSection]). A channel not
/// supported yet shows "Coming soon".
class ChannelView extends ConsumerWidget {
  final SalesChannel channel;
  const ChannelView({super.key, required this.channel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (channel.comingSoon) return ChannelComingSoon(channel);
    final canUpload = ref.watch(moduleAccessProvider('Sales')).create;
    // Meesho is the only channel with orders so far. The list loads its own
    // pages from the server.
    return MeeshoOrdersView(
      onUpload: canUpload
          ? () => showChannelUploadSheet(context, ref, channel)
          : null,
    );
  }
}

/// A channel's charts for Reports → Sales: the Meesho report, or "Coming
/// soon". Pull to reload.
class ChannelReportSection extends ConsumerWidget {
  final SalesChannel channel;
  const ChannelReportSection({super.key, required this.channel});

  /// from / to for [period] (empty for all time), as the API takes them.
  static String query(ReportPeriod period, DateTime now) {
    final (start, end) = periodBounds(period, now);
    final day = DateFormat('yyyy-MM-dd');
    return Uri(
      queryParameters: {
        if (start != null) 'from': day.format(start),
        // [end] is the day after the last one.
        if (end != null)
          'to': day.format(DateTime(end.year, end.month, end.day - 1)),
      },
    ).query;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (channel.comingSoon) return ChannelComingSoon(channel);
    // Week · Month · Custom · All, as in the Own Sale report.
    final period = ref.watch(companyReportPeriodProvider);
    final key = query(period, DateTime.now());
    final async = ref.watch(meeshoReportProvider(key));
    return CompanyReportScreen(
      loading: async.isLoading && !async.hasValue,
      error: async.hasValue ? null : async.error,
      onRetry: () => ref.invalidate(meeshoReportProvider(key)),
      body: (p) {
        final r = async.value;
        if (r == null) return const [];
        if (r.empty && p.range != ReportRange.all) {
          return const [ReportEmpty('No Meesho orders in this period')];
        }
        // Uploads are in Sales → Meesho, not here.
        return [MeeshoReportView(report: r)];
      },
    );
  }
}

/// "Coming soon — upload support will be added" for Flipkart and Amazon.
class ChannelComingSoon extends StatelessWidget {
  final SalesChannel channel;
  const ChannelComingSoon(this.channel, {super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
    children: [
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Icon(channel.icon, size: 44, color: AppColors.brand),
            const SizedBox(height: 12),
            Text(
              channel.label,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Coming soon — upload support will be added',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    ],
  );
}
