import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_bottom_nav.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../../../shared/widgets/module_title.dart';
import '../../../sales/channels/domain/sales_channel.dart';
import '../data/channel_expense_datasource.dart';
import 'product_costs_sheet.dart';

/// Expenses → Meesho / Flipkart / Amazon (picked in the menu): the costs of
/// each product, entered once (e.g. T-shirt ₹100, packing ₹5, labour ₹5).
/// Every order of the product is costed from them; the totals, charts and
/// profit are in Reports → Expenses and Reports → Profit.
class ChannelExpensesPage extends ConsumerWidget {
  final SalesChannel channel;
  const ChannelExpensesPage({super.key, required this.channel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      extendBody: true,
      drawer: const AppDrawer(),
      bottomNavigationBar: const AppBottomNav(activeIndex: 3),
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: Theme.of(context).dividerColor),
        ),
        leading: Builder(
          builder: (ctx) => GestureDetector(
            onTap: () => Scaffold.of(ctx).openDrawer(),
            child: Container(
              width: 40,
              height: 40,
              margin: const EdgeInsets.all(8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isDark ? cs.surfaceContainerHighest : AppColors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: AppColors.shadows([
                  BoxShadow(
                    color: AppColors.shadowDark.withValues(alpha: 0.10),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: AppColors.highlightShadow(0.8),
                    blurRadius: 4,
                    offset: const Offset(-2, -2),
                  ),
                ]),
              ),
              child: Icon(Icons.menu_rounded, size: 18, color: AppColors.ink),
            ),
          ),
        ),
        title: ModuleTitle(
          title: '${channel.label} expenses',
          subtitle: 'Product costs',
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async =>
            ref.invalidate(channelProductCostsProvider(channel.id)),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          children: [
            if (channel.comingSoon) ...[
              _SoonBanner(channel: channel),
              const SizedBox(height: 16),
            ],
            ProductCostsList(channel: channel, inPage: true),
            const SizedBox(height: 12),
            const _ReportsHint(),
          ],
        ),
      ),
    );
  }
}

/// Where the numbers are.
class _ReportsHint extends StatelessWidget {
  const _ReportsHint();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(Icons.insights_rounded, size: 18, color: AppColors.brand),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          'Totals, charts and profit: Reports → Expenses and Reports → Profit.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ),
    ],
  );
}

class _SoonBanner extends StatelessWidget {
  final SalesChannel channel;
  const _SoonBanner({required this.channel});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.brand.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        Icon(channel.icon, color: AppColors.brand, size: 26),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            '${channel.label} order uploads are coming soon. Set your '
            "product costs now: once orders come in, each one's expenses "
            'are added here for you.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
              height: 1.3,
            ),
          ),
        ),
      ],
    ),
  );
}
