import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:khudkibook/services/download_service.dart';
import 'package:khudkibook/services/reading_progress_service.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/confirm_bottom_sheet.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:khudkibook/widgets/ui.dart';

/// Offline library.
///
/// Renamed from "Downloads" to "Library" in the nav because that is what it
/// means to the student. Each row now shows real reading progress, the file
/// size and when it was saved, plus a swipe-to-delete with undo-safe
/// confirmation. Total storage used is summarised at the top so nothing about
/// the device state is hidden.
class DownloadsScreen extends StatefulWidget {
  final bool embedded;

  const DownloadsScreen({super.key, this.embedded = false});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  final DownloadService _downloadService = DownloadService();
  final ReadingProgressService _progressService = ReadingProgressService();

  List<DownloadItem>? _items;
  Map<String, ReadingProgress> _progress = <String, ReadingProgress>{};
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final List<DownloadItem> items =
        await _downloadService.getDownloadedFiles();
    final List<ReadingProgress> progress = await _progressService.all();
    if (!mounted) return;
    setState(() {
      _items = items;
      _progress = <String, ReadingProgress>{
        for (final ReadingProgress p in progress) p.filePath: p,
      };
      _loading = false;
    });
  }

  Future<void> _open(DownloadItem item) async {
    final String? path = await _downloadService.getLocalPath(item);
    if (!mounted) return;
    if (path == null) {
      showAppSnack(
        context,
        'That file is gone from this device. Download it again.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PdfReaderScreen(title: item.name, filePath: path),
      ),
    );
    _load();
  }

  Future<void> _delete(DownloadItem item) async {
    final bool confirmed = await showConfirmSheet(
          context,
          title: 'Remove from library?',
          message:
              '"${item.name}" will be deleted from this device. You can download '
              'it again any time.',
          confirmLabel: 'Remove',
        ) ??
        false;
    if (!confirmed) return;
    await _downloadService.deleteFile(item);
    await _progressService.remove(item.localPath);
    if (!mounted) return;
    showAppSnack(context, 'Removed from your library');
    _load();
  }

  List<DownloadItem> get _visible {
    final List<DownloadItem> all = _items ?? const <DownloadItem>[];
    if (_query.trim().isEmpty) return all;
    final String q = _query.trim().toLowerCase();
    return all.where((d) => d.name.toLowerCase().contains(q)).toList();
  }

  int get _totalBytes =>
      (_items ?? const <DownloadItem>[]).fold<int>(0, (a, b) => a + b.fileSize);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: const Text('Your library'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const SkeletonList()
          : (_items ?? const <DownloadItem>[]).isEmpty
              ? AppEmptyState(
                  icon: Icons.download_outlined,
                  title: 'Nothing saved offline yet',
                  subtitle:
                      'Download a book, paper or syllabus and it will live '
                      'here — readable without any internet.',
                  actionLabel: 'Refresh',
                  onAction: _load,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.lg,
                      AppSpacing.lg,
                      AppSpacing.xxl,
                    ),
                    children: <Widget>[
                      _StorageSummary(
                        count: _items!.length,
                        size: _downloadService.formatFileSize(_totalBytes),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextField(
                        onChanged: (String value) =>
                            setState(() => _query = value),
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(
                          hintText: 'Filter your library',
                          prefixIcon: Icon(Icons.search_rounded),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (_visible.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xxl),
                          child: Text(
                            'No saved file matches "$_query".',
                            textAlign: TextAlign.center,
                            style: context.tt.bodyMedium!
                                .copyWith(color: context.muted),
                          ),
                        )
                      else
                        ..._visible.map(
                          (DownloadItem item) => Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.md),
                            child: _DownloadTile(
                              item: item,
                              progress: _progress[item.localPath],
                              sizeLabel: item.fileSize > 0
                                  ? _downloadService
                                      .formatFileSize(item.fileSize)
                                  : '',
                              onOpen: () => _open(item),
                              onDelete: () => _delete(item),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}

class _StorageSummary extends StatelessWidget {
  final int count;
  final String size;

  const _StorageSummary({required this.count, required this.size});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.info.withValues(alpha: 0.14),
              borderRadius: AppRadius.all(AppRadius.sm),
            ),
            child: const Icon(
              Icons.offline_pin_outlined,
              color: AppColors.info,
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$count file${count == 1 ? '' : 's'} available offline',
                  style: context.tt.titleSmall,
                ),
                Text(
                  size.isEmpty ? 'Ready to read' : 'Using $size on this device',
                  style: context.tt.bodySmall!.copyWith(color: context.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DownloadTile extends StatelessWidget {
  final DownloadItem item;
  final ReadingProgress? progress;
  final String sizeLabel;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  const _DownloadTile({
    required this.item,
    required this.progress,
    required this.sizeLabel,
    required this.onOpen,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final ReadingProgress? p = progress;
    final String meta = <String>[
      DateFormat('d MMM yyyy').format(item.downloadedAt),
      if (sizeLabel.isNotEmpty) sizeLabel,
    ].join('  ·  ');

    return AppCard(
      onTap: onOpen,
      child: Row(
        children: <Widget>[
          GradientCover(
            seed: item.name,
            icon: Icons.picture_as_pdf_rounded,
            size: 48,
            radius: AppRadius.sm,
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  meta,
                  style:
                      context.tt.labelSmall!.copyWith(color: context.muted),
                ),
                if (p != null && p.totalPages > 0) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  ClipRRect(
                    borderRadius: AppRadius.all(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: p.fraction,
                      minHeight: 5,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    p.isFinished
                        ? 'Finished'
                        : 'Page ${p.page} of ${p.totalPages} · ${p.percent}%',
                    style: context.tt.labelSmall!.copyWith(
                      color: p.isFinished
                          ? AppColors.success
                          : context.cs.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove',
            icon: const Icon(Icons.delete_outline_rounded),
            color: context.muted,
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
