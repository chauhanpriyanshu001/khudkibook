import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart';

import 'package:khudkibook/services/reading_progress_service.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/app_icon.dart';

/// Distraction-free reader.
///
/// Improvements over the old 40-line version:
/// * remembers and restores the last page read (continuity),
/// * immersive mode — tap once to hide the chrome and read full-bleed,
/// * a page indicator plus a scrubber for long PDFs (visibility of status),
/// * a night filter for reading in the dark without blasting white light,
/// * a real error state instead of a raw exception string.
///
/// The `title` + `filePath` constructor is unchanged; new arguments are
/// optional so existing callers and tests keep compiling.
class PdfReaderScreen extends StatefulWidget {
  final String title;
  final String filePath;
  final int? initialPage;

  const PdfReaderScreen({
    super.key,
    required this.title,
    required this.filePath,
    this.initialPage,
  });

  @override
  State<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends State<PdfReaderScreen> {
  final ReadingProgressService _progress = ReadingProgressService();

  PdfControllerPinch? _controller;
  int _page = 1;
  int _total = 0;
  bool _immersive = false;
  bool _night = false;
  String? _error;

  /// Progress used to be written to `SharedPreferences` on *every* page turn.
  /// That is a JSON encode plus a platform-channel write per page — enough to
  /// stutter while flipping through a long PDF. Writes are now coalesced: the
  /// last page is persisted once the reader pauses, and always on exit.
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage ?? 1;
    _restoreAndOpen();
  }

  Future<void> _restoreAndOpen() async {
    int startPage = widget.initialPage ?? 1;
    if (widget.initialPage == null) {
      final ReadingProgress? saved =
          await _progress.forPath(widget.filePath);
      if (saved != null && saved.page > 0) startPage = saved.page;
    }
    if (!mounted) return;
    try {
      final File file = File(widget.filePath);
      if (!await file.exists() || await file.length() == 0) {
        if (!mounted) return;
        setState(() => _error = 'missing');
        return;
      }
      // Open and await the document here so that an unreadable or corrupt
      // file fails inside this try/catch instead of becoming an unhandled
      // async PlatformException from the native PDF engine.
      final PdfDocument document = await PdfDocument.openFile(widget.filePath);
      if (!mounted) {
        document.close();
        return;
      }
      final PdfControllerPinch controller = PdfControllerPinch(
        document: Future<PdfDocument>.value(document),
        initialPage: startPage,
      );
      if (!mounted) {
        controller.dispose();
        document.close();
        return;
      }
      setState(() {
        _controller = controller;
        _page = startPage;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'unreadable');
    }
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _saveProgress();
    _controller?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _saveProgress() {
    if (_total <= 0) return;
    _progress.save(
      title: widget.title,
      filePath: widget.filePath,
      page: _page,
      totalPages: _total,
    );
  }

  /// Coalesces progress writes: one write after the reader settles instead of
  /// one per page.
  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 1200), _saveProgress);
  }

  void _toggleImmersive() {
    setState(() => _immersive = !_immersive);
    SystemChrome.setEnabledSystemUIMode(
      _immersive ? SystemUiMode.immersive : SystemUiMode.edgeToEdge,
    );
  }

  Future<void> _jumpTo(int page) async {
    final PdfControllerPinch? controller = _controller;
    if (controller == null) return;
    await controller.animateToPage(
      pageNumber: page.clamp(1, _total == 0 ? page : _total),
      duration: AppMotion.base,
      curve: AppMotion.curve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget body = _buildBody();

    return Scaffold(
      backgroundColor: _night ? Colors.black : context.cs.surface,
      appBar: _immersive
          ? null
          : AppBar(
              title: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: <Widget>[
                IconButton(
                  tooltip: _night ? 'Day mode' : 'Night mode',
                  icon: AppIcon(
                    _night
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                  ),
                  onPressed: () => setState(() => _night = !_night),
                ),
                IconButton(
                  tooltip: 'Full screen',
                  icon: const AppIcon(Icons.fullscreen_rounded),
                  onPressed: _toggleImmersive,
                ),
              ],
            ),
      body: Stack(
        children: <Widget>[
          Positioned.fill(child: body),
          if (_controller != null && _total > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _PageBar(
                page: _page,
                total: _total,
                onChanged: (int value) {
                  setState(() => _page = value);
                },
                onChangeEnd: _jumpTo,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      final String reason = _error!;
      return AppErrorState(
        title: reason == 'missing'
            ? 'This file is no longer on your device'
            : 'We could not open this PDF',
        message: reason == 'missing'
            ? 'Redownload it to read it offline again.'
            : 'The file appears to be damaged. Download it again.',
        onRetry: () {
          setState(() => _error = null);
          _restoreAndOpen();
        },
      );
    }

    final PdfControllerPinch? controller = _controller;
    if (controller == null) {
      return const Center(child: CircularProgressIndicator());
    }

    Widget viewer = PdfViewPinch(
      controller: controller,
      onDocumentLoaded: (PdfDocument document) {
        if (!mounted) return;
        setState(() => _total = document.pagesCount);
      },
      onPageChanged: (int page) {
        if (!mounted) return;
        setState(() => _page = page);
        _scheduleSave();
      },
      onDocumentError: (Object error) {
        if (!mounted) return;
        setState(() => _error = 'unreadable');
      },
      backgroundDecoration: BoxDecoration(
        color: _night ? Colors.black : context.surfaceAlt,
      ),
    );

    if (_night) {
      viewer = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          -1, 0, 0, 0, 255, //
          0, -1, 0, 0, 255, //
          0, 0, -1, 0, 255, //
          0, 0, 0, 1, 0, //
        ]),
        child: viewer,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onDoubleTap: _toggleImmersive,
      child: viewer,
    );
  }
}

class _PageBar extends StatelessWidget {
  final int page;
  final int total;
  final ValueChanged<int> onChanged;
  final ValueChanged<int> onChangeEnd;

  const _PageBar({
    required this.page,
    required this.total,
    required this.onChanged,
    required this.onChangeEnd,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.all(AppSpacing.lg),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: context.cs.surface.withValues(alpha: 0.94),
          borderRadius: AppRadius.all(AppRadius.pill),
          border: Border.all(color: context.outlineSoft),
        ),
        child: Row(
          children: <Widget>[
            Text(
              '$page / $total',
              style: context.tt.labelMedium,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Slider(
                value: page.clamp(1, total).toDouble(),
                min: 1,
                max: total.toDouble(),
                divisions: total > 1 ? total - 1 : null,
                label: 'Page $page',
                onChanged: (double value) => onChanged(value.round()),
                onChangeEnd: (double value) => onChangeEnd(value.round()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
