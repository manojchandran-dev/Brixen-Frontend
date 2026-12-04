import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../data/channel_datasource.dart';
import '../domain/channel_report.dart';
import '../domain/sales_channel.dart';

final _when = DateFormat('d MMM, h:mm a');

/// After an upload is saved: the last uploads, the report and the order list
/// reload.
void refreshChannel(WidgetRef ref, SalesChannel channel) {
  ref.invalidate(channelUploadsProvider(channel.id));
  ref.invalidate(channelSuggestionsProvider(channel.id));
  ref.invalidate(meeshoReportProvider);
  ref.read(channelOrdersVersionProvider(channel.id).notifier).state++;
}

Color _kindColor(String? kind) => switch (kind) {
  'orders' => AppColors.brand,
  'paid' => AppColors.positiveDeep,
  'upcoming' => AppColors.accentGold,
  'ads' => AppColors.brandBlack,
  'gst' => AppColors.brandDeep,
  _ => AppColors.dangerFill,
};

/// The kind's name and icon from the channel's list ("Orders", "GST report").
ChannelUpload? _kindOf(SalesChannel channel, String? kind) {
  for (final u in channel.uploads) {
    if (u.kind == kind) return u;
  }
  return null;
}

/// The + button's sheet: one "Choose files" for every file (the server tells
/// them apart), and below it what can be uploaded, where to get it and when
/// each was last uploaded.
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
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheet).height * 0.9,
        ),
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
            final next = sheetRef
                .watch(channelSuggestionsProvider(channel.id))
                .valueOrNull;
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
                    'Pick one or all of them at once — each file is '
                    "recognised by itself. You'll see what's in them before "
                    'anything is saved.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(sheet).pop();
                      runChannelUpload(context, ref, channel);
                    },
                    icon: const Icon(Icons.upload_file_rounded),
                    label: const Text(
                      'Choose files',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    ".csv, .xlsx or Meesho's .zip — no need to unzip",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textHint, fontSize: 11.5),
                  ),
                  if (next != null) ...[
                    const SizedBox(height: 16),
                    _SuggestionList(channel: channel, next: next),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'FILES YOU CAN UPLOAD',
                    style: TextStyle(
                      color: AppColors.textHint,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final u in channel.uploads)
                    _KindRow(
                      upload: u,
                      last: last.valueOrNull?[u.kind],
                      loading: last.isLoading && !last.hasValue,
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

/// "What to upload next" in the sheet: every suggestion with its reason, or
/// "all caught up".
class _SuggestionList extends StatelessWidget {
  final SalesChannel channel;
  final UploadSuggestions next;
  const _SuggestionList({required this.channel, required this.next});

  @override
  Widget build(BuildContext context) {
    if (next.items.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.positiveDeep.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(
              Icons.verified_rounded,
              color: AppColors.positiveDeep,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'All caught up: nothing is missing from your uploads.',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final more = next.total - next.items.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'WHAT TO UPLOAD NEXT',
          style: TextStyle(
            color: AppColors.textHint,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        for (final s in next.items) _SuggestionTile(channel: channel, s: s),
        if (more > 0)
          Text(
            '+ $more more after these',
            style: TextStyle(color: AppColors.textHint, fontSize: 11.5),
          ),
      ],
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  final SalesChannel channel;
  final UploadSuggestion s;
  const _SuggestionTile({required this.channel, required this.s});

  @override
  Widget build(BuildContext context) {
    final color = _kindColor(s.kind);
    final kind = _kindOf(channel, s.kind);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(kind?.icon ?? Icons.upload_file_rounded, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.title,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s.reason,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
                if (kind != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Get it from: ${kind.howTo}',
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Above the order list: the first thing to upload and how many more; a tap
/// opens the upload sheet (which lists them all). Nothing when all is there.
class UploadSuggestionsBanner extends ConsumerWidget {
  final SalesChannel channel;
  final VoidCallback onTap;
  const UploadSuggestionsBanner({
    super.key,
    required this.channel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = ref.watch(channelSuggestionsProvider(channel.id)).valueOrNull;
    if (next == null || next.items.isEmpty) return const SizedBox.shrink();
    final first = next.items.first;
    final color = _kindColor(first.kind);
    final more = next.total - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Material(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                Icon(Icons.tips_and_updates_rounded, color: color, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        first.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        more > 0
                            ? '+ $more more file${more == 1 ? '' : 's'} to upload · tap to see'
                            : 'Tap to upload',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One kind of file: its icon, name, where to download it and when it was
/// last uploaded.
class _KindRow extends StatelessWidget {
  final ChannelUpload upload;
  final LastUpload? last;
  final bool loading;
  const _KindRow({
    required this.upload,
    required this.last,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) {
    final color = _kindColor(upload.kind);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: AppColors.accentGradient(color),
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(upload.icon, color: Colors.white, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    upload.title,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    upload.howTo,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    loading
                        ? 'Checking…'
                        : last == null
                        ? 'Not uploaded yet'
                        : 'Last: ${_when.format(last!.uploadedAt)} · '
                              '${last!.rowsSaved} rows',
                    style: TextStyle(
                      color: last == null ? AppColors.textHint : color,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              last == null
                  ? Icons.radio_button_unchecked_rounded
                  : Icons.check_circle_rounded,
              size: 18,
              color: last == null ? AppColors.textHint : color,
            ),
          ],
        ),
      ),
    );
  }
}

/// Choose files (any number, any mix) → preview of every file (its kind,
/// rows, already saved, problems) → Save all that can be read. Files that
/// can't be read are listed and left out.
Future<void> runChannelUpload(
  BuildContext context,
  WidgetRef ref,
  SalesChannel channel,
) async {
  final picked = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['csv', 'xlsx', 'zip'],
  );
  if (picked.isEmpty || !context.mounted) return;
  final ds = ref.read(channelDatasourceProvider);
  final close = _busy(
    context,
    picked.length == 1
        ? 'Reading ${picked.single.name}…'
        : 'Reading ${picked.length} files…',
  );
  try {
    final files = [
      for (final f in picked)
        (name: f.name, bytes: await f.xFile.readAsBytes()),
    ];
    final preview = await ds.uploadFiles(channel.id, files, preview: true);
    close();
    if (!context.mounted) return;
    if (await _showPreview(context, channel, preview) != true) return;
    if (!context.mounted) return;
    final closeSave = _busy(context, 'Saving…');
    try {
      final saved = await ds.uploadFiles(channel.id, files, preview: false);
      closeSave();
      refreshChannel(ref, channel);
      if (!context.mounted) return;
      final ok = saved.where((f) => f.ok && f.result?.saved != null);
      final failed = saved.where((f) => !f.ok && f.kind != null).toList();
      final rows = ok.fold<int>(0, (a, f) => a + (f.result!.saved ?? 0));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved ${ok.length} file${ok.length == 1 ? '' : 's'} · $rows rows',
          ),
        ),
      );
      if (failed.isNotEmpty) {
        await _showProblem(
          context,
          [for (final f in failed) '${f.fileName}: ${f.error}'].join('\n\n'),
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
        content: SingleChildScrollView(child: Text(message)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(d).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );

/// Every chosen file before saving: what each one is and what saving it
/// will do. Returns true on "Save".
Future<bool?> _showPreview(
  BuildContext context,
  SalesChannel channel,
  List<ChannelFileResult> files,
) {
  final good = files.where((f) => f.ok).length;
  final bad = files.length - good;
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheet) => SafeArea(
      bottom: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheet).height * 0.88,
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          14,
          16,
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
            Text(
              'Check before saving',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${files.length} file${files.length == 1 ? '' : 's'} · '
              '$good can be saved'
              "${bad > 0 ? ' · $bad can’t be read' : ''}",
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: files.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _FileCard(channel, files[i]),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(sheet).pop(false),
                    child: Text(good == 0 ? 'Close' : 'Cancel'),
                  ),
                ),
                if (good > 0) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () => Navigator.of(sheet).pop(true),
                      child: Text(
                        good == 1 ? 'Confirm & save' : 'Save $good files',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// One file in the preview: its kind (as the server read it), counts,
/// what's already saved, notes and skipped rows — or why it can't be read.
class _FileCard extends StatefulWidget {
  final SalesChannel channel;
  final ChannelFileResult file;
  const _FileCard(this.channel, this.file);

  @override
  State<_FileCard> createState() => _FileCardState();
}

class _FileCardState extends State<_FileCard> {
  bool _showBad = false;

  @override
  Widget build(BuildContext context) {
    final f = widget.file;
    final p = f.result;
    final kind = _kindOf(widget.channel, f.kind);
    final color = f.ok ? _kindColor(f.kind) : AppColors.dangerFill;
    final ads = f.kind == 'ads';
    final payment = f.kind == 'paid' || f.kind == 'upcoming';
    final nothing = p != null && p.rowsFound == 0 && p.adsFound == 0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                f.ok
                    ? (kind?.icon ?? Icons.description_rounded)
                    : Icons.error_outline_rounded,
                color: color,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.fileName,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (f.fromZip != null)
                      Text(
                        'from ${f.fromZip}',
                        style: TextStyle(
                          color: AppColors.textHint,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  f.ok ? (kind?.title ?? f.kind ?? '') : "Can't read",
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (!f.ok) ...[
            const SizedBox(height: 8),
            Text(
              f.error!,
              style: TextStyle(color: AppColors.ink, fontSize: 12),
            ),
          ] else if (p != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (!ads) ...[
                  _Count('${p.rowsFound}', switch (f.kind) {
                    'gst' => 'GST rows',
                    'paid' || 'upcoming' => 'Order payments',
                    _ => 'Orders',
                  }, AppColors.positiveDeep),
                  const SizedBox(width: 8),
                ],
                if (payment || ads) ...[
                  _Count('${p.adsFound}', 'Ad charges', AppColors.brand),
                  const SizedBox(width: 8),
                ],
                _Count(
                  '${p.badRows.length}',
                  'Skipped',
                  p.badRows.isEmpty ? AppColors.textHint : AppColors.dangerFill,
                ),
              ],
            ),
            if (p.alreadySaved != null && !nothing) ...[
              const SizedBox(height: 8),
              _SavedNote(saved: p.alreadySaved!, fresh: p.newRows ?? 0),
            ],
            for (final w in p.warnings) ...[
              const SizedBox(height: 8),
              _Notice(w),
            ],
            if (p.badRows.isNotEmpty) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _showBad = !_showBad),
                  icon: Icon(
                    _showBad
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                  ),
                  label: Text(
                    '${p.badRows.length} row${p.badRows.length == 1 ? '' : 's'} will be skipped',
                  ),
                ),
              ),
              if (_showBad)
                for (final b in p.badRows.take(50))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${b.sheet == null ? 'Row' : '${b.sheet} row'} ${b.row}'
                      '${b.subOrderNo == null ? '' : ' (${b.subOrderNo})'}: ${b.reason}',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _Count(this.value, this.label, this.color);

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 10.5),
          ),
        ],
      ),
    ),
  );
}

/// What saving will do: "16 already saved — updated, not added again · 2
/// new", or that the whole file is already in (uploading again is safe).
class _SavedNote extends StatelessWidget {
  final int saved;
  final int fresh;
  const _SavedNote({required this.saved, required this.fresh});

  @override
  Widget build(BuildContext context) {
    final all = fresh == 0 && saved > 0;
    final color = all ? AppColors.brand : AppColors.positiveDeep;
    final text = all
        ? 'Everything in this file is already saved. Saving again only '
              'updates it — no duplicates.'
        : saved == 0
        ? 'All $fresh rows are new.'
        : "$saved already saved — they'll be updated, not added again · "
              '$fresh new.';
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            all ? Icons.verified_rounded : Icons.fiber_new_rounded,
            size: 16,
            color: color,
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
          Icons.info_outline_rounded,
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
