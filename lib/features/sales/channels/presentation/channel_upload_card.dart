import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../permissions/presentation/providers/module_access_provider.dart';
import '../data/channel_datasource.dart';
import '../domain/channel_report.dart';
import '../domain/sales_channel.dart';

final _when = DateFormat('d MMM yyyy, h:mm a');

/// One upload card: what file it takes and where to get it, the last upload,
/// and Choose file → preview (rows found, bad rows) → Confirm & save.
/// [onSaved] refreshes the report.
class ChannelUploadCard extends ConsumerStatefulWidget {
  final SalesChannel channel;
  final ChannelUpload upload;
  final LastUpload? last;
  final bool lastLoading;
  final VoidCallback onSaved;
  const ChannelUploadCard({
    super.key,
    required this.channel,
    required this.upload,
    required this.last,
    required this.lastLoading,
    required this.onSaved,
  });

  @override
  ConsumerState<ChannelUploadCard> createState() => _ChannelUploadCardState();
}

class _ChannelUploadCardState extends ConsumerState<ChannelUploadCard> {
  bool _busy = false;

  void _snack(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: error ? AppColors.dangerFill : null,
      ),
    );
  }

  Future<void> _choose() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: widget.upload.extensions,
    );
    if (picked == null) return;
    setState(() => _busy = true);
    final ds = ref.read(channelDatasourceProvider);
    try {
      final bytes = await picked.xFile.readAsBytes();
      final preview = await ds.upload(
        widget.channel.id,
        widget.upload,
        fileName: picked.name,
        bytes: bytes,
        preview: true,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      final ok = await _showPreview(preview);
      if (ok != true) return;
      setState(() => _busy = true);
      final saved = await ds.upload(
        widget.channel.id,
        widget.upload,
        fileName: picked.name,
        bytes: bytes,
        preview: false,
      );
      _snack(
        'Saved ${saved.saved} rows from ${saved.fileName}'
        '${saved.badRows.isEmpty ? '' : ' · ${saved.badRows.length} skipped'}',
      );
      widget.onSaved();
    } catch (e) {
      // The wrong file in the wrong card, a missing column, a bad file…
      if (mounted) await _showProblem(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showProblem(String message) => showDialog<void>(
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

  Future<bool?> _showPreview(UploadResult p) {
    final nothing = p.rowsFound == 0 && p.adsFound == 0;
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheet).height * 0.8,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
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
                const SizedBox(height: 4),
                Text(
                  p.fileName,
                  style: TextStyle(color: AppColors.textHint, fontSize: 12),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Pill(
                      '${p.rowsFound} ${widget.upload.isPayment ? 'order payments' : 'orders'}',
                      AppColors.positiveDeep,
                    ),
                    if (widget.upload.isPayment)
                      _Pill('${p.adsFound} ad charges', AppColors.brand),
                    _Pill(
                      '${p.badRows.length} bad rows',
                      p.badRows.isEmpty
                          ? AppColors.textHint
                          : AppColors.dangerFill,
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
                    'These rows will be skipped:',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final b in p.badRows)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              'Row ${b.row}'
                              '${b.sheet == null ? '' : ' (${b.sheet})'}'
                              '${b.subOrderNo == null ? '' : ' · ${b.subOrderNo}'}'
                              ': ${b.reason}',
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.upload;
    final canUpload = ref.watch(moduleAccessProvider('Sales')).create;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: AppColors.accentGradient(
                      u.kind == 'paid'
                          ? AppColors.positiveDeep
                          : u.kind == 'upcoming'
                          ? AppColors.accentGold
                          : AppColors.brand,
                    ),
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(u.icon, color: Colors.white, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  u.title,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            u.howTo,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text(
            widget.lastLoading
                ? 'Last uploaded: …'
                : widget.last == null
                ? 'Not uploaded yet'
                : 'Last uploaded: ${_when.format(widget.last!.uploadedAt)}',
            style: TextStyle(
              color: AppColors.textHint,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _busy || !canUpload ? null : _choose,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_file_rounded, size: 18),
              label: Text(
                _busy
                    ? 'Reading…'
                    : 'Choose file (.${u.extensions.join(' / .')})',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill(this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800),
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
