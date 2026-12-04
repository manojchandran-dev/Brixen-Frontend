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
                    'Excel files only: .xlsx or .csv (no .zip — unzip it first)',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textHint, fontSize: 11.5),
                  ),
                  const SizedBox(height: 12),
                  _SuggestPanel(channel: channel),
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

/// "Suggest what to upload": a button; only when tapped does it check what's
/// saved and list the missing files, grouped by file with their months.
class _SuggestPanel extends ConsumerStatefulWidget {
  final SalesChannel channel;
  const _SuggestPanel({required this.channel});

  @override
  ConsumerState<_SuggestPanel> createState() => _SuggestPanelState();
}

class _SuggestPanelState extends ConsumerState<_SuggestPanel> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    if (!_open) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(46),
          foregroundColor: AppColors.brandDeep,
          side: BorderSide(color: AppColors.brand.withValues(alpha: 0.5)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: () => setState(() => _open = true),
        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
        label: const Text(
          'Suggest what to upload',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      );
    }
    final next = ref.watch(channelSuggestionsProvider(widget.channel.id));
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.brand.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 17,
                color: AppColors.brandDeep,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'What to upload next',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Hide',
                onPressed: () => setState(() => _open = false),
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.textHint,
                ),
              ),
            ],
          ),
          next.when(
            loading: () => Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Checking your uploads…',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            error: (_, _) => const SizedBox.shrink(),
            data: (n) => n.items.isEmpty
                ? Row(
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        color: AppColors.positiveDeep,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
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
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, g) in _groups(n.items).indexed)
                        _SuggestGroup(
                          channel: widget.channel,
                          number: i + 1,
                          items: g,
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  /// One group per file kind, in the server's order (most important first).
  static List<List<UploadSuggestion>> _groups(List<UploadSuggestion> items) {
    final byKind = <String, List<UploadSuggestion>>{};
    for (final s in items) {
      byKind.putIfAbsent(s.kind, () => []).add(s);
    }
    return byKind.values.toList();
  }
}

/// One file to upload: a number, its name, why, its months as chips (with
/// how many orders each) and where to get it.
class _SuggestGroup extends StatelessWidget {
  final SalesChannel channel;
  final int number;
  final List<UploadSuggestion> items;
  const _SuggestGroup({
    required this.channel,
    required this.number,
    required this.items,
  });

  static final _monthFmt = DateFormat('MMM yyyy');

  static String _why(String kind) => switch (kind) {
    'orders' =>
      'These months have orders only in payment files: size and customer '
          'state are missing.',
    'paid' => 'Payments here are due or missing: the Paid file confirms them.',
    'ads' => 'Ad orders but no ad charges saved: ad spend looks too low.',
    'gst' => 'Delivered orders with no GST rows.',
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final first = items.first;
    final kind = _kindOf(channel, first.kind);
    final color = _kindColor(first.kind);
    final months = [
      for (final s in items)
        if (s.month != null) s,
    ];
    final title = items.length == 1
        ? first.title
        : 'Upload the ${kind?.title ?? 'file'} for ${items.length} months';
    final reason = items.length == 1 ? first.reason : _why(first.kind);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: AppColors.accentGradient(color)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              kind?.icon ?? Icons.upload_file_rounded,
              color: Colors.white,
              size: 16,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$number. $title',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (reason.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    reason,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11.5,
                      height: 1.35,
                    ),
                  ),
                ],
                if (items.length > 1 && months.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (final s in months)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${_monthFmt.format(DateTime.parse('${s.month}-01'))}'
                            '${s.count > 0 ? ' · ${s.count}' : ''}',
                            style: TextStyle(
                              color: color,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (kind != null) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(Icons.download_rounded, size: 13, color: color),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          kind.howTo,
                          style: TextStyle(
                            color: color,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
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
    allowedExtensions: const ['xlsx', 'csv'],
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

/// The dates a Meesho file covers, from its name: the first two dates are
/// its range ("1 Dec – 4 Dec 2026"), a single one is "As of 3 Dec 2026";
/// null when the name has none.
String? describeFileDates(String name) {
  final found = [
    for (final m in RegExp(r'(\d{4})-(\d{2})-(\d{2})').allMatches(name))
      DateTime.tryParse(m.group(0)!),
  ].whereType<DateTime>().toList();
  if (found.isEmpty) return null;
  final full = DateFormat('d MMM yyyy');
  if (found.length == 1) return 'As of ${full.format(found.first)}';
  final (a, b) = (found[0], found[1]);
  if (a == b) return full.format(a);
  final start = a.year == b.year
      ? DateFormat('d MMM').format(a)
      : full.format(a);
  return '$start – ${full.format(b)}';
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
    final dates = describeFileDates(f.fileName);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // What it is (as the server read it) and which dates it covers;
          // the long file name only small underneath.
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: AppColors.accentGradient(color),
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  f.ok
                      ? (kind?.icon ?? Icons.description_rounded)
                      : Icons.error_outline_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.ok
                          ? (kind?.title ?? f.kind ?? 'File')
                          : "Can't read this file",
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (dates != null)
                      Text(
                        dates,
                        style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              if (f.fromZip != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.folder_zip_rounded,
                        size: 12,
                        color: AppColors.textHint,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'from .zip',
                        style: TextStyle(
                          color: AppColors.textHint,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            f.fileName,
            style: TextStyle(color: AppColors.textHint, fontSize: 10.5),
          ),
          if (!f.ok) ...[
            const SizedBox(height: 8),
            Text(
              f.error!,
              style: TextStyle(color: AppColors.ink, fontSize: 12),
            ),
          ] else if (p != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (!ads)
                  _Count(p.rowsFound, switch (f.kind) {
                    'gst' => 'GST row',
                    'paid' || 'upcoming' => 'order payment',
                    _ => 'order',
                  }, AppColors.positiveDeep),
                if (payment || ads)
                  _Count(p.adsFound, 'ad charge', AppColors.brand),
                if (p.badRows.isNotEmpty)
                  _Count(p.badRows.length, 'skipped', AppColors.dangerFill),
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

/// "4 ad charges" as a small tinted pill.
class _Count extends StatelessWidget {
  final int value;
  final String label;
  final Color color;
  const _Count(this.value, this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$value ',
            style: TextStyle(color: color, fontWeight: FontWeight.w900),
          ),
          TextSpan(
            text: value == 1
                ? label
                : (label == 'skipped' ? label : '${label}s'),
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
      style: const TextStyle(fontSize: 12),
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
