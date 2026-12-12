import 'package:flutter/material.dart';

import 'package:khudkibook/models/book_model.dart';
import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:khudkibook/services/download_controller.dart';
import 'package:khudkibook/services/download_service.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';
import 'package:khudkibook/widgets/ui.dart';

/// Landing screen for a single piece of material.
///
/// The app never sends a student to a third-party viewer: the file is
/// downloaded once and then read inside Khudkibook, offline. This screen
/// makes that promise explicit instead of hiding it behind a broken link.
class BookViewerScreen extends StatefulWidget {
  final BookMaterial material;

  const BookViewerScreen({super.key, required this.material});

  @override
  State<BookViewerScreen> createState() => _BookViewerScreenState();
}

class _BookViewerScreenState extends State<BookViewerScreen> {
  final DownloadService _downloadService = DownloadService();
  bool _isDownloaded = false;
  bool _isChecking = true;
  bool _isDownloading = false;
  double _progress = 0;
  late final void Function(double) _onProgress;

  @override
  void initState() {
    super.initState();
    _onProgress = _handleProgress;
    _checkDownload();
  }

  @override
  void dispose() {
    DownloadController.instance.detachProgress(
      widget.material.downloadUrl,
      _onProgress,
    );
    super.dispose();
  }

  void _handleProgress(double value) {
    if (!mounted) return;
    setState(() => _progress = value);
  }

  Future<void> _checkDownload() async {
    final item =
        await _downloadService.getDownloadedItem(widget.material.downloadUrl);
    if (!mounted) return;
    setState(() {
      _isDownloaded = item != null;
      _isChecking = false;
    });
  }

  Future<void> _downloadNow() async {
    if (!mounted) return;
    setState(() {
      _isDownloading = true;
      _progress = 0;
    });

    DownloadItem? item;
    try {
      item = await DownloadController.instance.download(
        url: widget.material.downloadUrl,
        fileName: '${widget.material.name}_${widget.material.type}.pdf',
        title: widget.material.name,
        onProgress: _onProgress,
      );
    } finally {
      DownloadController.instance.detachProgress(
        widget.material.downloadUrl,
        _onProgress,
      );
    }

    if (!mounted) return;
    setState(() {
      _isDownloading = false;
      _isDownloaded = item != null;
    });

    if (item != null) {
      showAppSnack(
        context,
        'Downloaded — ready to read offline',
        icon: Icons.check_circle_outline_rounded,
        accent: AppColors.success,
      );
    }
  }

  Future<void> _openFile() async {
    if (!mounted) return;
    final item =
        await _downloadService.getDownloadedItem(widget.material.downloadUrl);
    if (item == null || !mounted) return;
    final String? path = await _downloadService.getLocalPath(item);
    if (!mounted) return;
    if (path == null) {
      showAppSnack(
        context,
        'File not found on this device',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
      return;
    }
    // Content stays inside the app — no third-party viewer.
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PdfReaderScreen(title: item.name, filePath: path),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BookMaterial m = widget.material;

    return Scaffold(
      backgroundColor: context.canvas,
      appBar: AppBar(
        elevation: 0,
        title: Text(
          m.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: <Widget>[
          if (!_isChecking)
            IconButton(
              icon: AppIcon(
                _isDownloaded
                    ? Icons.download_done_rounded
                    : Icons.file_download_outlined,
                color: _isDownloaded ? AppColors.success : null,
              ),
              tooltip: _isDownloaded ? 'Open downloaded file' : 'Download',
              onPressed: _isDownloading
                  ? null
                  : (_isDownloaded ? _openFile : _downloadNow),
            ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: <Widget>[
          Center(
            child: GradientCover(
              seed: m.name,
              icon: AppColors.iconForType(m.type),
              size: 132,
              radius: AppRadius.xl,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            m.name,
            textAlign: TextAlign.center,
            style: context.tt.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              AppPill(
                label: AppColors.labelForType(m.type),
                color: AppColors.forType(m.type),
              ),
              if (m.branch.isNotEmpty)
                AppPill(label: m.branch, color: AppColors.brand),
              if (m.semester.isNotEmpty)
                AppPill(
                  label: 'Sem ${m.semester}',
                  color: AppColors.brandSoft,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          AppCard(
            child: Row(
              children: <Widget>[
                const AppIcon(
                  Icons.lock_outline_rounded,
                  size: 18,
                  color: AppColors.success,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Downloaded files stay inside Khudkibook — read them '
                    'offline, no third-party app needed.',
                    style: context.tt.bodySmall!.copyWith(color: context.muted),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          _buildDownloadButton(context),
        ],
      ),
    );
  }

  Widget _buildDownloadButton(BuildContext context) {
    if (_isDownloading) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ClipRRect(
            borderRadius: AppRadius.all(AppRadius.pill),
            child: LinearProgressIndicator(
              value: _progress,
              minHeight: 8,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Downloading… ${(_progress * 100).toStringAsFixed(0)}%',
            style: context.tt.labelMedium!.copyWith(color: context.cs.primary),
          ),
        ],
      );
    }

    if (_isDownloaded) {
      return FilledButton.icon(
        onPressed: _openFile,
        icon: const AppIcon(Icons.download_done_rounded),
        label: const Text('Open downloaded file'),
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          backgroundColor: AppColors.success,
        ),
      );
    }

    return FilledButton.icon(
      onPressed: _downloadNow,
      icon: const AppIcon(Icons.download_rounded),
      label: const Text('Download & read offline'),
      style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
    );
  }
}
