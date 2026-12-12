import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:khudkibook/models/book_model.dart';
import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:khudkibook/services/ad_service.dart';
import 'package:khudkibook/services/download_controller.dart';
import 'package:khudkibook/services/download_service.dart';
import 'package:khudkibook/services/material_activity_service.dart';
import 'package:khudkibook/services/material_service.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/confirm_bottom_sheet.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/ui.dart';
import 'package:khudkibook/widgets/app_icon.dart';

/// One material: read it, save it offline, or share it.
///
/// Download fixes in this pass:
/// * File names are back to the original `Name_type.pdf` shape, so copies
///   downloaded before the redesign are still recognised instead of appearing
///   as "not downloaded".
/// * Failures now report the real reason from the service rather than a
///   blanket "download failed".
/// * If the download URL is missing or a dead "0", the view URL is tried
///   before giving up.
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
  bool _unlocking = false;
  double _progress = 0;
  late final void Function(double) _onProgress;

  @override
  void initState() {
    super.initState();
    _onProgress = _handleProgress;
    unawaited(_adService.initialize());
    _check();
  }

  @override
  void dispose() {
    DownloadController.instance.detachProgress(_sourceUrl, _onProgress);
    super.dispose();
  }

  void _handleProgress(double value) {
    if (!mounted) return;
    setState(() => _progress = value);
  }

  /// The URL that actually has bytes behind it.
  String get _sourceUrl {
    final String download = widget.material.downloadUrl.trim();
    if (download.isNotEmpty && download != '0') return _resolveUrl(download);
    final String view = widget.material.viewUrl.trim();
    if (view.isNotEmpty && view != '0') return _resolveUrl(view);
    return '';
  }

  String _resolveUrl(String url) =>
      widget.material.type == 'solution'
          ? MaterialService.solutionDownloadUrl(url)
          : url;

  Future<void> _check() async {
    DownloadItem? item =
        await _downloadService.getDownloadedItem(widget.material.downloadUrl);
    item ??= await _downloadService.getDownloadedItem(_sourceUrl);
    if (item != null && DownloadService.isGenericSyllabusName(item.name)) {
      item = await _downloadService.renameDownload(item, _fileName);
    }
    if (!mounted) return;
    setState(() {
      _existing = item;
      _checking = false;
    });
  }

  /// Matches the pre-redesign naming so old downloads keep resolving.
  String get _fileName => DownloadService.safeFileName(
        '${widget.material.name}_${widget.material.type}',
      );

  AppState? _appState() {
    try {
      return context.read<AppState>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _download() async {
    if (!mounted || _downloading || _unlocking) return;
    final String url = _sourceUrl;
    if (url.isEmpty) {
      showAppSnack(
        context,
        'This material has no file attached yet.',
        icon: Icons.error_outline_rounded,
        accent: AppColors.danger,
      );
      return;
    }

    bool consumeCredit = false;
    if (_existing == null) {
      final AppState? state = _appState();
      if (state != null && state.rewardViewsRemaining > 0) {
        consumeCredit = true;
      } else {
        setState(() => _unlocking = true);
        final bool confirmed = await showConfirmSheet(
              context,
              title: 'Unlock 3 study materials',
              message: 'Watch one short ad to unlock 3 materials. '
                  'The PDF opens in the reader as soon as the ad finishes.',
              confirmLabel: 'Watch ad & download',
              icon: Icons.play_circle_fill_rounded,
              buttonIcon: Icons.play_arrow_rounded,
              accent: AppColors.brand,
            ) ??
            false;
        if (!mounted) return;
        if (!confirmed) {
          setState(() => _unlocking = false);
          return;
        }

        RewardedAdResult result;
        try {
          result = await _adService.showRewardedAd();
        } catch (_) {
          result = RewardedAdResult.failed;
        }
        if (!mounted) return;
        setState(() => _unlocking = false);
        if (result == RewardedAdResult.closedEarly) {
          showAppSnack(
            context,
            'Watch the full ad to unlock 3 materials.',
            icon: Icons.error_outline_rounded,
            accent: AppColors.danger,
          );
          return;
        }
        if (result == RewardedAdResult.earned) {
          await state?.grantRewardViews();
          consumeCredit = true;
        }
      }
    }
    if (!mounted) return;
    await _startDownload(url, consumeCredit: consumeCredit);
  }

  Future<void> _startDownload(
    String url, {
    required bool consumeCredit,
  }) async {
    if (!mounted) return;
    final AppState? state = _appState();
    setState(() {
      _downloading = true;
      _progress = 0;
    });

    DownloadItem? item;
    try {
      item = await DownloadController.instance.download(
        url: url,
        fileName: _fileName,
        title: widget.material.name,
        onProgress: _onProgress,
      );
    } finally {
      DownloadController.instance.detachProgress(url, _onProgress);
    }

    if (!mounted) return;
    if (item != null && consumeCredit) {
      await state?.consumeRewardView();
    }
    if (!mounted) return;
    setState(() {
      _downloading = false;
      _existing = item;
    });

    if (item == null) {
      showAppSnack(
        context,
        DownloadController.instance.lastError ??
            'Download failed. Check your connection and try again.',
        icon: Icons.cloud_off_rounded,
        accent: AppColors.danger,
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: 'Retry',
          onPressed: () => _startDownload(url, consumeCredit: consumeCredit),
        ),
      );
      return;
    }

    unawaited(
      MaterialActivityService.instance.recordMaterial(
        widget.material.id,
        fallback: _sourceUrl,
        kind: 'download',
      ),
    );
    final int remaining = state?.rewardViewsRemaining ?? 0;
    showAppSnack(
      context,
      remaining > 0
          ? 'Saved to your library · $remaining unlock${remaining == 1 ? '' : 's'} left'
          : 'Saved to your library',
      icon: Icons.check_circle_rounded,
      accent: AppColors.success,
      action: SnackBarAction(label: 'Read', onPressed: _read),
    );
  }

  Future<void> _read() async {
    if (!mounted) return;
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
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PdfReaderScreen(
          title: widget.material.name,
          filePath: path,
        ),
      ),
    );
    unawaited(
      MaterialActivityService.instance.recordMaterial(
        widget.material.id,
        fallback: _sourceUrl,
      ),
    );
  }

  Future<void> _remove() async {
    if (!mounted) return;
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
    if (!mounted) return;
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
    AppState? state;
    try {
      state = context.watch<AppState>();
    } catch (_) {
      state = null;
    }
    final int remaining = state?.rewardViewsRemaining ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(_typeLabel(m.type)),
        actions: <Widget>[
          IconButton(
            tooltip: 'Share',
            icon: const AppIcon(Icons.ios_share_rounded),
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
          AppEntrance(
            child: Row(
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
                            fadeInDuration: AppMotion.base,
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
                          if (!hasFile && remaining > 0)
                            AppPill(
                              label: '$remaining unlock${remaining == 1 ? '' : 's'} left',
                              icon: Icons.card_giftcard_rounded,
                              color: AppColors.success,
                            ),
                          if (hasFile)
                            const AppPill(
                              label: 'Offline',
                              icon: Icons.offline_pin_rounded,
                              color: AppColors.success,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          if (m.description.isNotEmpty) ...<Widget>[
            AppEntrance(
              index: 1,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('About', style: context.tt.titleSmall),
                    const SizedBox(height: AppSpacing.sm),
                    Text(m.description, style: context.tt.bodyMedium),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          AppEntrance(
            index: 2,
            child: AppCard(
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
          ),
          const SizedBox(height: AppSpacing.lg),
          const AppInlineNotice(
            message: 'One rewarded ad unlocks 3 materials. Saved files open '
                'in the built-in reader without internet.',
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
                    AnimatedSize(
                      duration: AppMotion.base,
                      curve: AppMotion.curve,
                      child: _downloading
                          ? Column(
                              children: <Widget>[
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
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _downloading || _unlocking
                            ? null
                            : hasFile
                                ? _read
                                : _download,
                        icon: AnimatedSwitcher(
                          duration: AppMotion.fast,
                          transitionBuilder: (Widget c, Animation<double> a) =>
                              ScaleTransition(scale: a, child: c),
                          child: AppIcon(
                            hasFile
                                ? Icons.auto_stories_rounded
                                : Icons.download_for_offline_rounded,
                            key: ValueKey<String>(hasFile.toString()),
                          ),
                        ),
                        label: Text(
                          _downloading
                              ? 'Downloading…'
                              : _unlocking
                                  ? 'Preparing ad…'
                                  : hasFile
                                      ? 'Read now'
                                      : 'Download to read',
                        ),
                      ),
                    ),
                    if (hasFile && !_downloading)
                      TextButton.icon(
                        onPressed: _remove,
                        icon: const AppIcon(Icons.delete_outline_rounded),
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
      case 'solution':
        return 'Solved paper';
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
