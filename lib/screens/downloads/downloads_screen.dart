import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:khudkibook/services/download_controller.dart';
import 'package:khudkibook/services/download_service.dart';
import 'package:khudkibook/services/reading_progress_service.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/confirm_bottom_sheet.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:khudkibook/widgets/ui.dart';

enum _LibraryFilter { all, reading, finished }

/// Offline library.
///
/// Renamed from "Downloads" to "Library" in the nav because that is what it
/// means to the student. Each row shows real reading progress, the file size
/// and when it was saved; a filter row separates "still reading" from
/// "finished" so a 40-file library stays navigable. Total storage used is
/// summarised at the top so nothing about the device state is hidden.
class DownloadsScreen extends StatefulWidget {
  final bool embedded;
  final ScrollController? scrollController;

  const DownloadsScreen({
    super.key,
    this.embedded = false,
    this.scrollController,
  });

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
  _LibraryFilter _filter = _LibraryFilter.all;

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
    final String q = _query.trim().toLowerCase();
    return all.where((DownloadItem d) {
      if (q.isNotEmpty && !d.name.toLowerCase().contains(q)) return false;
      final ReadingProgress? p = _progress[d.localPath];
      switch (_filter) {
        case _LibraryFilter.all:
          return true;
        case _LibraryFilter.reading:
          return p != null && !p.isFinished;
        case _LibraryFilter.finished:
          return p != null && p.isFinished;
      }
    }).toList(growable: false);
  }

  int get _totalBytes =>
      (_items ?? const <DownloadItem>[]).fold<int>(0, (a, b) => a + b.fileSize);

  int get _readingCount => _visible
      .where((DownloadItem d) {
        final ReadingProgress? p = _progress[d.localPath];
        return p != null && !p.isFinished;
      })
      .length;

  int get _finishedCount => _visible
      .where((DownloadItem d) {
        final ReadingProgress? p = _progress[d.localPath];
        return p != null && p.isFinished;
      })
      .length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: const Text('Your library'),
        titleSpacing: widget.embedded ? AppSpacing.lg : null,
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            icon: const AppIcon(Icons.refresh_rounded),
            onPressed: _load,
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: AnimatedBuilder(
        animation: DownloadController.instance,
        builder: (BuildContext context, Widget? child) {
          final List<ActiveDownload> active =
              DownloadController.instance.activeDownloads;
          if (_loading) return const SkeletonList(count: 6);
          if ((_items ?? const <DownloadItem>[]).isEmpty && active.isEmpty) {
            return AppEmptyState(
              icon: Icons.download_outlined,
              title: 'Nothing saved offline yet',
              subtitle:
                  'Download a book, paper or syllabus and it will live '
                  'here — readable without any internet.',
              actionLabel: 'Refresh',
              actionIcon: Icons.refresh_rounded,
              onAction: _load,
            );
          }
          return RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: <Widget>[
                _StorageSummary(
                  count: (_items ?? const <DownloadItem>[]).length,
                  size: _downloadService.formatFileSize(_totalBytes),
                  reading: _readingCount,
                  finished: _finishedCount,
                ),
                if (active.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Downloads in progress',
                    style: context.tt.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...active.map(
                    (ActiveDownload download) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: _ActiveDownloadTile(download: download),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  onChanged: (String value) =>
                      setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: 'Filter your library',
                    prefixIcon: AppIcon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _FilterRow(
                  filter: _filter,
                  onChanged: (_LibraryFilter value) =>
                      setState(() => _filter = value),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxl),
                    child: Text(
                      _query.trim().isEmpty
                          ? 'Nothing in this list yet.'
                          : 'No saved file matches "$_query".',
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
          );
        },
      ),
    );
  }
}

class _StorageSummary extends StatelessWidget {
  final int count;
  final String size;
  final int reading;
  final int finished;

  const _StorageSummary({
    required this.count,
    required this.size,
    required this.reading,
    required this.finished,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: context.brandGradient,
        ),
        borderRadius: AppRadius.all(AppRadius.lg),
        boxShadow: context.shadow2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const AppIcon(
                Icons.offline_pin_outlined,
                color: Colors.white,
                size: 22,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Ready offline',
                  style: context.tt.titleMedium!.copyWith(color: Colors.white),
                ),
              ),
              Text(
                size.isEmpty ? '—' : size,
                style: context.tt.titleSmall!.copyWith(
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              _Metric(value: '$count', label: 'files'),
              const SizedBox(width: AppSpacing.xl),
              _Metric(value: '$reading', label: 'in progress'),
              const SizedBox(width: AppSpacing.xl),
              _Metric(value: '$finished', label: 'finished'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String value;
  final String label;

  const _Metric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          style: context.tt.headlineSmall!.copyWith(color: Colors.white),
        ),
        Text(
          label,
          style: context.tt.labelSmall!.copyWith(
            color: Colors.white.withValues(alpha: 0.75),
          ),
        ),
      ],
    );
  }
}

class _FilterRow extends StatelessWidget {
  final _LibraryFilter filter;
  final ValueChanged<_LibraryFilter> onChanged;

  const _FilterRow({required this.filter, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    const Map<_LibraryFilter, String> labels = <_LibraryFilter, String>{
      _LibraryFilter.all: 'All',
      _LibraryFilter.reading: 'In progress',
      _LibraryFilter.finished: 'Finished',
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (final MapEntry<_LibraryFilter, String> entry in labels.entries)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: _Chip(
                label: entry.value,
                selected: filter == entry.key,
                onTap: () => onChanged(entry.key),
              ),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadius.all(AppRadius.pill),
          onTap: onTap,
          child: AnimatedContainer(
            duration: AppMotion.adaptive(context, AppMotion.fast),
            curve: AppMotion.curve,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm + 2,
            ),
            decoration: BoxDecoration(
              color: selected ? context.cs.primary : context.surfaceAlt,
              borderRadius: AppRadius.all(AppRadius.pill),
              border: Border.all(
                color: selected ? context.cs.primary : context.outlineSoft,
              ),
            ),
            child: Text(
              label,
              style: context.tt.labelMedium!.copyWith(
                color: selected ? context.cs.onPrimary : context.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveDownloadTile extends StatelessWidget {
  final ActiveDownload download;

  const _ActiveDownloadTile({required this.download});

  @override
  Widget build(BuildContext context) {
    final DownloadController controller = DownloadController.instance;
    final DownloadService service = DownloadService();
    final Color statusColor = switch (download.status) {
      ActiveDownloadStatus.downloading => context.cs.primary,
      ActiveDownloadStatus.paused => context.muted,
      ActiveDownloadStatus.failed => AppColors.danger,
      ActiveDownloadStatus.completed => AppColors.success,
      ActiveDownloadStatus.canceled => context.muted,
    };
    final String sizeLabel = download.total > 0
        ? '${service.formatFileSize(download.received)} of '
            '${service.formatFileSize(download.total)}'
        : '${service.formatFileSize(download.received)} downloaded';
    final String detail = download.error ??
        '${download.statusLabel} · ${(download.fraction * 100).round()}% · $sizeLabel';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              GradientCover(
                seed: download.title,
                icon: Icons.downloading_rounded,
                size: 44,
                radius: AppRadius.sm,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      download.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      detail,
                      style: context.tt.labelSmall!.copyWith(
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: AppRadius.all(AppRadius.pill),
            child: LinearProgressIndicator(
              value: download.total > 0 ? download.fraction : null,
              minHeight: 5,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (download.status == ActiveDownloadStatus.downloading)
                  IconButton(
                    tooltip: 'Pause',
                    icon: const AppIcon(Icons.pause_circle_outline_rounded),
                    onPressed: () => controller.pause(download.id),
                  ),
                if (download.status == ActiveDownloadStatus.paused)
                  IconButton(
                    tooltip: 'Resume',
                    icon: const AppIcon(Icons.play_circle_outline_rounded),
                    onPressed: () => controller.resume(download.id),
                  ),
                if (download.status == ActiveDownloadStatus.failed)
                  IconButton(
                    tooltip: 'Retry',
                    icon: const AppIcon(Icons.refresh_rounded),
                    onPressed: () => controller.retry(download.id),
                  ),
                IconButton(
                  tooltip: 'Cancel',
                  icon: const AppIcon(Icons.close_rounded),
                  color: AppColors.danger,
                  onPressed: () => controller.cancel(download.id),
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
            icon: const AppIcon(Icons.delete_outline_rounded),
            color: context.muted,
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
