import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/error_state.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../permissions/presentation/providers/module_access_provider.dart';
import '../data/channel_datasource.dart';
import '../domain/sales_channel.dart';
import 'channel_upload_sheet.dart';
import 'meesho_report_view.dart';

/// An online channel's tab on the Sales page: a strip of what's been
/// uploaded (tap = the upload sheet, also on the app bar's +), then the
/// report. A channel not supported yet shows "Coming soon".
class ChannelView extends ConsumerWidget {
  final SalesChannel channel;
  const ChannelView({super.key, required this.channel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (channel.comingSoon) return _ComingSoon(channel);
    final canUpload = ref.watch(moduleAccessProvider('Sales')).create;
    void openUploads() => showChannelUploadSheet(context, ref, channel);

    return RefreshIndicator(
      onRefresh: () async {
        refreshChannel(ref, channel);
        // A failed reload shows in the report's error card.
        await ref
            .read(meeshoReportProvider.future)
            .then((_) {}, onError: (_) {});
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 110),
        children: [
          ChannelUploadStrip(
            channel: channel,
            onOpen: canUpload ? openUploads : () {},
          ),
          const SizedBox(height: 14),
          _Report(onUpload: canUpload ? openUploads : null),
        ],
      ),
    );
  }
}

class _Report extends ConsumerWidget {
  final VoidCallback? onUpload;
  const _Report({this.onUpload});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Meesho is the only channel with a report so far.
    final async = ref.watch(meeshoReportProvider);
    return async.when(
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
      data: (r) => MeeshoReportView(report: r, onUpload: onUpload),
    );
  }
}

class _ComingSoon extends StatelessWidget {
  final SalesChannel channel;
  const _ComingSoon(this.channel);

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
