import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/error_state.dart';
import '../../../../shared/widgets/skeleton.dart';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (channel.comingSoon) return ChannelComingSoon(channel);
    final async = ref.watch(meeshoReportProvider);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(meeshoReportProvider);
        await ref
            .read(meeshoReportProvider.future)
            .then((_) {}, onError: (_) {});
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 110),
        children: [
          async.when(
            skipLoadingOnRefresh: true,
            loading: () => Shimmer(
              child: Column(
                children: [
                  for (final h in const [70.0, 230.0, 180.0, 160.0])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SkeletonBox(
                        width: double.infinity,
                        height: h,
                        radius: 20,
                      ),
                    ),
                ],
              ),
            ),
            error: (e, _) => ErrorCard(
              error: e,
              onRetry: () => ref.invalidate(meeshoReportProvider),
            ),
            // Uploads are in Sales → Meesho, not here.
            data: (r) => MeeshoReportView(report: r),
          ),
        ],
      ),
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
