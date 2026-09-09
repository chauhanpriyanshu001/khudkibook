import 'package:flutter/material.dart';
import 'package:khudkibook/models/book_model.dart';
import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:khudkibook/services/download_service.dart';
import 'package:velocity_x/velocity_x.dart';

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

  @override
  void initState() {
    super.initState();
    _checkDownload();
  }

  Future<void> _checkDownload() async {
    final item =
        await _downloadService.getDownloadedItem(widget.material.downloadUrl);
    if (mounted) {
      setState(() {
        _isDownloaded = item != null;
        _isChecking = false;
      });
    }
  }

  Future<void> _downloadNow() async {
    setState(() {
      _isDownloading = true;
      _progress = 0;
    });

    final item = await _downloadService.downloadFile(
      url: widget.material.downloadUrl,
      fileName: '${widget.material.name}_${widget.material.type}.pdf',
      onProgress: (progress) {
        if (mounted) setState(() => _progress = progress);
      },
    );

    if (!mounted) return;
    setState(() {
      _isDownloading = false;
      _isDownloaded = item != null;
    });

    if (item != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Downloaded successfully'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openFile() async {
    final item =
        await _downloadService.getDownloadedItem(widget.material.downloadUrl);
    if (item == null || !mounted) return;
    final path = await _downloadService.getLocalPath(item);
    if (!mounted) return;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('File not found on this device'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    // Content stays inside the app - no third-party viewer.
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfReaderScreen(title: item.name, filePath: path),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.material;
    final viewerUrl =
        m.viewUrl.isNotEmpty && m.viewUrl != '0' ? m.viewUrl : m.downloadUrl;

    Widget content;

    if (viewerUrl.isEmpty || viewerUrl == '0') {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: context.isDarkMode
                      ? Colors.orange.withValues(alpha: 0.12)
                      : Colors.orange.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.menu_book,
                    size: 56, color: Colors.orange),
              ),
              const SizedBox(height: 20),
              m.name.text.xl2.bold.center.color(context.primaryColor).make(),
              const SizedBox(height: 8),
              'Download the file to read it offline anytime.'
                  .text
                  .center
                  .color(context.primaryColor.withValues(alpha: 0.6))
                  .make(),
              const SizedBox(height: 24),
              _buildDownloadButton(context),
            ],
          ),
        ),
      );
    } else {
      content = WebViewPlaceholder(
        url: viewerUrl,
        title: m.name,
        onDownload: _isDownloaded ? _openFile : _downloadNow,
        isDownloaded: _isDownloaded,
        isDownloading: _isDownloading,
        progress: _progress,
      );
    }

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: m.name.text.bold.color(context.primaryColor).xl2.make(),
        actions: [
          if (!_isChecking)
            IconButton(
              icon: Icon(
                _isDownloaded ? Icons.download_done : Icons.file_download,
                color: _isDownloaded ? Colors.green.shade600 : null,
              ),
              tooltip: _isDownloaded ? 'Open downloaded file' : 'Download',
              onPressed:
                  _isDownloading ? null : (_isDownloaded ? _openFile : _downloadNow),
            ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildDownloadButton(BuildContext context) {
    if (_isDownloading) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: _progress,
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 8),
          'Downloading... ${(_progress * 100).toStringAsFixed(0)}%'
              .text
              .color(context.primaryColor)
              .make(),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_isDownloaded)
          ElevatedButton.icon(
            onPressed: _openFile,
            icon: const Icon(Icons.download_done),
            label: const Text('Open Downloaded File'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade600,
            ),
          )
        else
          ElevatedButton.icon(
            onPressed: _downloadNow,
            icon: const Icon(Icons.download),
            label: const Text('Download & Read Offline'),
          ),
      ],
    );
  }
}

class WebViewPlaceholder extends StatelessWidget {
  final String url;
  final String title;
  final VoidCallback onDownload;
  final bool isDownloaded;
  final bool isDownloading;
  final double progress;

  const WebViewPlaceholder({
    super.key,
    required this.url,
    required this.title,
    required this.onDownload,
    required this.isDownloaded,
    required this.isDownloading,
    required this.progress,
  });

  static const String _keepInApp =
      'This app keeps content in-app. Download it once\n'
      'to read instantly, even offline - no third-party app needed.';

  @override
  Widget build(BuildContext context) {
    return Container(
      color: context.canvasColor,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  color: context.isDarkMode
                      ? Colors.orange.withValues(alpha: 0.12)
                      : Colors.orange.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.menu_book,
                  size: 64,
                  color: Colors.orange.shade600,
                ),
              ),
              const SizedBox(height: 20),
              title.text.xl2.bold.center.color(context.primaryColor).make(),
              const SizedBox(height: 8),
              _keepInApp.text
                  .center
                  .color(context.primaryColor.withValues(alpha: 0.6))
                  .make(),
              const SizedBox(height: 24),
              if (isDownloading) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor:
                        context.primaryColor.withValues(alpha: 0.1),
                  ),
                ),
                const SizedBox(height: 8),
                'Downloading... ${(progress * 100).toStringAsFixed(0)}%'
                    .text
                    .color(context.primaryColor)
                    .make(),
              ] else ...[
                ElevatedButton.icon(
                  onPressed: onDownload,
                  icon: Icon(
                      isDownloaded ? Icons.download_done : Icons.download),
                  label: Text(isDownloaded
                      ? 'Open Downloaded File'
                      : 'Download & Read Offline'),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.lock,
                      size: 14,
                      color: context.primaryColor.withValues(alpha: 0.5),
                    ),
                    const SizedBox(width: 6),
                    'Reads offline inside the app'
                        .text
                        .xs
                        .color(context.primaryColor.withValues(alpha: 0.5))
                        .make(),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}