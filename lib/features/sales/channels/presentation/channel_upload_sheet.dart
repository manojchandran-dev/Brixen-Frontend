import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../data/channel_datasource.dart';
import '../domain/channel_report.dart';
import '../domain/sales_channel.dart';

final _when = DateFormat('d MMM, h:mm a');

/// After an upload is saved: the last uploads and the report reload.
void refreshChannel(WidgetRef ref, SalesChannel channel) {
  ref.invalidate(channelUploadsProvider(channel.id));
  ref.invalidate(meeshoReportProvider);
  ref.read(channelOrdersVersionProvider(channel.id).notifier).state++;
}

Color _kindColor(String kind) => switch (kind) {
  'paid' => AppColors.positiveDeep,
  'upcoming' => AppColors.accentGold,
  _ => AppColors.brand,
};

/// The + button's sheet: the channel's uploads as tiles (where to get each
/// file, when it was last uploaded). Tapping one runs [runChannelUpload].
Future<void> showChannelUploadSheet(
  BuildContext context,
  WidgetRef ref,
  SalesChannel channel,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    // Flush with the bottom of the screen, like the app's other sheets: only
    // the top corners are rounded, and the phone's bottom bar is padding.
    builder: (sheet) => SafeArea(
      bottom: false,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          16 + MediaQuery.viewPaddingOf(sheet).bottom,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        // The upload runs on the page's context and ref: the sheet closes
        // as it starts.
        child: Consumer(
          builder: (_, sheetRef, _) {
            final last = sheetRef.watch(channelUploadsProvider(channel.id));
            // Scrolls on a short phone instead of overflowing.
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Upload ${channel.label} files',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'You\'ll see what\'s in the file before anything is saved',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final u in channel.uploads)
                    _UploadTile(
                      upload: u,
                      last: last.valueOrNull?[u.kind],
                      loading: last.isLoading && !last.hasValue,
                      onTap: () {
                        Navigator.of(sheet).pop();
                        runChannelUpload(context, ref, channel, u);
                      },
                    ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _UploadTile extends StatelessWidget {
  final ChannelUpload upload;
  final LastUpload? last;
  final bool loading;
  final VoidCallback onTap;
  const _UploadTile({
    required this.upload,
    required this.last,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = _kindColor(upload.kind);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: AppColors.accentGradient(color),
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(upload.icon, color: Colors.white, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        upload.title,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        upload.howTo,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            last == null
                                ? Icons.radio_button_unchecked_rounded
                                : Icons.check_circle_rounded,
                            size: 13,
                            color: last == null ? AppColors.textHint : color,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              loading
                                  ? 'Checking…'
                                  : last == null
                                  ? 'Not uploaded yet'
                                  : 'Last: ${_when.format(last!.uploadedAt)} · ${last!.rowsSaved} rows',
                              style: TextStyle(
                                color: last == null
                                    ? AppColors.textHint
                                    : color,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.upload_rounded, size: 18, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Choose a file → preview (rows found, bad rows) → Confirm & save, with a
/// clear message when the server refuses it (wrong card, missing column…).
Future<void> runChannelUpload(
  BuildContext context,
  WidgetRef ref,
  SalesChannel channel,
  ChannelUpload upload,
) async {
  final picked = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: upload.extensions,
  );
  if (picked == null || !context.mounted) return;
  final ds = ref.read(channelDatasourceProvider);
  final close = _busy(context, 'Reading ${picked.name}…');
  try {
    final bytes = await picked.xFile.readAsBytes();
    final preview = await ds.upload(
      channel.id,
      upload,
      fileName: picked.name,
      bytes: bytes,
      preview: true,
    );
    close();
    if (!context.mounted) return;
    if (await _showPreview(context, upload, preview) != true) return;
    if (!context.mounted) return;
    final closeSave = _busy(context, 'Saving…');
    try {
      final saved = await ds.upload(
        channel.id,
        upload,
        fileName: picked.name,
        bytes: bytes,
        preview: false,
      );
      closeSave();
      refreshChannel(ref, channel);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Saved ${saved.saved} rows from ${upload.title}'
              '${saved.badRows.isEmpty ? '' : ' · ${saved.badRows.length} skipped'}',
            ),
          ),
        );
      }
    } catch (e) {
      closeSave();
      if (context.mounted) await _showProblem(context, e.toString());
    }
  } catch (e) {
    close();
    if (context.mounted) await _showProblem(context, e.toString());
  }
}

/// A blocking "working" dialog; returns its closer (safe to call twice).
VoidCallback _busy(BuildContext context, String text) {
  var open = true;
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
            const SizedBox(width: 16),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    ),
  );
  return () {
    if (open) {
      open = false;
      nav.pop();
    }
  };
}

Future<void> _showProblem(BuildContext context, String message) =>
    showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        icon: const Icon(
          Icons.warning_amber_rounded,
          color: AppColors.accentGold,
          size: 32,
        ),
        title: const Text('Not saved'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(d).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );

Future<bool?> _showPreview(
  BuildContext context,
  ChannelUpload upload,
  UploadResult p,
) {
  final nothing = p.rowsFound == 0 && p.adsFound == 0;
  final color = _kindColor(upload.kind);
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    // Flush with the bottom of the screen, like the app's other sheets: only
    // the top corners are rounded, and the phone's bottom bar is padding.
    builder: (sheet) => SafeArea(
      bottom: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheet).height * 0.8,
        ),
        padding: EdgeInsets.fromLTRB(
          18,
          16,
          18,
          16 + MediaQuery.viewPaddingOf(sheet).bottom,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(upload.icon, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Check before saving',
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${upload.title} · ${p.fileName}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.textHint, fontSize: 12),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _Count(
                  '${p.rowsFound}',
                  upload.isPayment ? 'Order payments' : 'Orders',
                  AppColors.positiveDeep,
                ),
                if (upload.isPayment) ...[
                  const SizedBox(width: 8),
                  _Count('${p.adsFound}', 'Ad charges', AppColors.brand),
                ],
                const SizedBox(width: 8),
                _Count(
                  '${p.badRows.length}',
                  'Bad rows',
                  p.badRows.isEmpty ? AppColors.textHint : AppColors.dangerFill,
                ),
              ],
            ),
            for (final w in p.warnings) ...[
              const SizedBox(height: 10),
              _Notice(w),
            ],
            if (p.badRows.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                'These rows will be skipped',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final b in p.badRows)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.dangerFill.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Row ${b.row}'
                          '${b.sheet == null ? '' : ' (${b.sheet})'}'
                          '${b.subOrderNo == null ? '' : ' · ${b.subOrderNo}'}'
                          '\n${b.reason}',
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(sheet).pop(false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: nothing
                        ? null
                        : () => Navigator.of(sheet).pop(true),
                    child: const Text('Confirm & save'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _Count extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _Count(this.value, this.label, this.color);

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
          ),
        ],
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  final String text;
  const _Notice(this.text);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.accentGold.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.warning_amber_rounded,
          size: 16,
          color: AppColors.accentGold,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: AppColors.ink, fontSize: 12),
          ),
        ),
      ],
    ),
  );
}

/// The page's strip of last uploads: one chip per upload kind, tap = upload
/// sheet. Keeps "what's loaded" visible without the full cards.
class ChannelUploadStrip extends ConsumerWidget {
  final SalesChannel channel;
  final VoidCallback onOpen;
  const ChannelUploadStrip({
    super.key,
    required this.channel,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = ref.watch(channelUploadsProvider(channel.id)).valueOrNull;
    return Row(
      children: [
        for (final (i, u) in channel.uploads.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              onTap: onOpen,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: last?[u.kind] == null
                        ? AppColors.border
                        : _kindColor(u.kind).withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(u.icon, size: 14, color: _kindColor(u.kind)),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            switch (u.kind) {
                              'paid' => 'Paid',
                              'upcoming' => 'Upcoming',
                              _ => 'Orders',
                            },
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      last?[u.kind] == null
                          ? 'Not uploaded'
                          : DateFormat(
                              'd MMM',
                            ).format(last![u.kind]!.uploadedAt),
                      maxLines: 1,
                      style: TextStyle(
                        color: AppColors.textHint,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
