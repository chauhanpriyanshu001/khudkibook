import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'package:khudkibook/models/book_model.dart';
import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:khudkibook/services/ad_service.dart';
import 'package:khudkibook/services/download_service.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/confirm_bottom_sheet.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/ui.dart';

/// One material: read it, save it offline, or share it.
///
/// Before: the primary action was ambiguous — "View" opened a fake in-app
/// browser that could not actually render the PDF, and download progress was
/// a spinner with no numbers.
/// After: a single, obvious primary action that changes with state
/// (Download → Downloading 42% → Read now), real progress, and a clear note
/// that reading happens offline. One primary action per screen, no dead ends.
class BookDetailScreen extends StatefulWidget {
  final BookMaterial material;

  const BookDetailScreen({super.key, required this.material});

  @override
  State<BookDetailScreen> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends State<BookDetailScreen> {
  final DownloadService _downloadService = DownloadService();
  final AdService _adService = AdService();

  DownloadItem? _existing;
  bool _checking = true;
  bool _downloading = false;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final DownloadItem? item =
        await _downloadService.getDownloadedItem(widget.material.downloadUrl);
    if (!mounted) return;
    setState(() {
      _existing = item;
      _checking = false;
    });
  }

  String get _fileName {
    final String safe = widget.material.name
        .replaceAll(RegExp(r'[^A-Za-z0-9 _\-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    final String base = safe.isEmpty ? 'khudkibook_material' : safe;
    return base.toLowerCase().endsWith('.pdf') ? base : '$base.pdf';
  }

  Future<void> _download() async {
    if (widget.material.downloadUrl.isEmpty) {
      showAppSnack(
        context,
        'This material has no file attached yet.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
      return;
    }
    setState(() {
      _downloading = true;
      _progress = 0;
    });
    final DownloadItem? item = await _downloadService.downloadFile(
      url: widget.material.downloadUrl,
      fileName: _fileName,
      onProgress: (double value) {
        if (mounted) setState(() => _progress = value);
      },
    );
    if (!mounted) return;
    setState(() {
      _downloading = false;
      _existing = item;
    });
    if (item == null) {
      showAppSnack(
        context,
        'Download failed. Check your connection and try again.',
        icon: Icons.cloud_off_rounded,
        accent: AppColors.danger,
      );
      return;
    }
    showAppSnack(
      context,
      'Saved to your library',
      icon: Icons.check_circle_outline_rounded,
      accent: AppColors.success,
      action: SnackBarAction(label: 'Read', onPressed: _read),
    );
  }

  Future<void> _read() async {
    final DownloadItem? item = _existing;
    if (item == null) return;
    final String? path = await _downloadService.getLocalPath(item);
    if (!mounted) return;
    if (path == null) {
      setState(() => _existing = null);
      showAppSnack(
        context,
        'That file is gone from this device. Download it again.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
      return;
    }
    _adService.showInterstitialAd();
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PdfReaderScreen(
          title: widget.material.name,
          filePath: path,
        ),
      ),
    );
  }

  Future<void> _remove() async {
    final DownloadItem? item = _existing;
    if (item == null) return;
    final bool confirmed = await showConfirmSheet(
          context,
          title: 'Remove offline copy?',
          message: 'You can download it again whenever you need it.',
          confirmLabel: 'Remove',
        ) ??
        false;
    if (!confirmed) return;
    await _downloadService.deleteFile(item);
    if (!mounted) return;
    setState(() => _existing = null);
    showAppSnack(context, 'Offline copy removed');
  }

  Future<void> _share() async {
    final String url = widget.material.viewUrl.isNotEmpty
        ? widget.material.viewUrl
        : widget.material.downloadUrl;
    await SharePlus.instance.share(
      ShareParams(
        title: 'Share book: ${widget.material.name}',
        text: '${widget.material.name}\n$url\n\nShared from Khudkibook',
        subject: widget.material.name,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final BookMaterial m = widget.material;
    final Color accent = AppColors.forType(m.type);
    final bool hasFile = _existing != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_typeLabel(m.type)),
        actions: <Widget>[
          IconButton(
            tooltip: 'Share',
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: _share,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          140,
        ),
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 96,
                height: 128,
                child: ClipRRect(
                  borderRadius: AppRadius.all(AppRadius.md),
                  child: m.imageUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: m.imageUrl,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => GradientCover(
                            seed: m.subject,
                            icon: m.typeIconData,
                          ),
                          errorWidget: (_, __, ___) => GradientCover(
                            seed: m.subject,
                            icon: m.typeIconData,
                          ),
                        )
                      : GradientCover(
                          seed: m.subject,
                          icon: m.typeIconData,
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(m.name, style: context.tt.headlineSmall),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      m.subject,
                      style: context.tt.bodyMedium!
                          .copyWith(color: context.muted),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        AppPill(
                          label: _typeLabel(m.type),
                          icon: m.typeIconData,
                          color: accent,
                        ),
                        if (m.semester.isNotEmpty)
                          AppPill(
                            label: 'Sem ${m.semester}',
                            color: AppColors.info,
                          ),
                        if (hasFile)
                          const AppPill(
                            label: 'Offline',
                            icon: Icons.offline_pin_outlined,
                            color: AppColors.success,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          if (m.description.isNotEmpty) ...<Widget>[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('About', style: context.tt.titleSmall),
                  const SizedBox(height: AppSpacing.sm),
                  Text(m.description, style: context.tt.bodyMedium),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          AppCard(
            child: Column(
              children: <Widget>[
                _MetaRow(label: 'Branch', value: m.branch),
                if (m.semester.isNotEmpty)
                  _MetaRow(label: 'Semester', value: m.semester),
                if (m.size.isNotEmpty) _MetaRow(label: 'Size', value: m.size),
                _MetaRow(
                  label: 'Availability',
                  value: hasFile
                      ? 'Saved on this device'
                      : 'Needs a one-time download',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const AppInlineNotice(
            message:
                'Materials open in the built-in reader after a one-time '
                'download, so they stay readable without internet.',
            icon: Icons.wifi_off_rounded,
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: _checking
              ? const SizedBox(
                  height: AppTouch.minTarget,
                  child: Center(child: CircularProgressIndicator()),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (_downloading) ...<Widget>[
                      ClipRRect(
                        borderRadius: AppRadius.all(AppRadius.pill),
                        child: LinearProgressIndicator(
                          value: _progress == 0 ? null : _progress,
                          minHeight: 6,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        _progress == 0
                            ? 'Starting download…'
                            : 'Downloading ${(_progress * 100).round()}%',
                        style: context.tt.labelMedium!
                            .copyWith(color: context.muted),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _downloading
                            ? null
                            : hasFile
                                ? _read
                                : _download,
                        icon: Icon(
                          hasFile
                              ? Icons.menu_book_rounded
                              : Icons.download_rounded,
                        ),
                        label: Text(
                          _downloading
                              ? 'Downloading…'
                              : hasFile
                                  ? 'Read now'
                                  : 'Download to read',
                        ),
                      ),
                    ),
                    if (hasFile && !_downloading)
                      TextButton.icon(
                        onPressed: _remove,
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Remove offline copy'),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  static String _typeLabel(String type) {
    switch (type) {
      case 'book':
        return 'Book';
      case 'syllabus':
        return 'Syllabus';
      case 'paper':
        return 'Question paper';
      case 'notes':
        return 'Notes';
      default:
        return 'Material';
    }
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;

  const _MetaRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: context.tt.labelMedium!.copyWith(color: context.muted),
            ),
          ),
          Expanded(
            child: Text(value, style: context.tt.bodyMedium),
          ),
        ],
      ),
    );
  }
}
