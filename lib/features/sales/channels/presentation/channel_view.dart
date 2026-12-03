import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/error_state.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../data/channel_datasource.dart';
import '../domain/sales_channel.dart';
import 'channel_upload_card.dart';
import 'meesho_report_view.dart';

/// An online channel's tab on the Sales page: its upload cards, then its
/// report. A channel not supported yet shows the same layout as "Coming soon".
class ChannelView extends ConsumerWidget {
  final SalesChannel channel;
  const ChannelView({super.key, required this.channel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (channel.comingSoon) return _ComingSoon(channel);
    final lastAsync = ref.watch(channelUploadsProvider(channel.id));
    void refresh() {
      ref.invalidate(channelUploadsProvider(channel.id));
      ref.invalidate(meeshoReportProvider);
    }

    return RefreshIndicator(
      onRefresh: () async {
        refresh();
        // A failed reload shows in the report's error card.
        await ref
            .read(meeshoReportProvider.future)
            .then((_) {}, onError: (_) {});
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
        children: [
          for (final u in channel.uploads) ...[
            ChannelUploadCard(
              channel: channel,
              upload: u,
              last: lastAsync.valueOrNull?[u.kind],
              lastLoading: lastAsync.isLoading && !lastAsync.hasValue,
              onSaved: refresh,
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          _Report(channel),
        ],
      ),
    );
  }
}

class _Report extends ConsumerWidget {
  final SalesChannel channel;
  const _Report(this.channel);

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
      data: (r) => MeeshoReportView(report: r),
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
