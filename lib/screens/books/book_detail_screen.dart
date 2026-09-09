import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:khudkibook/models/book_model.dart';
import 'package:khudkibook/services/download_service.dart';
import 'package:khudkibook/screens/books/book_viewer_screen.dart';
import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:khudkibook/screens/downloads/downloads_screen.dart';
import 'package:khudkibook/services/ad_service.dart';
import 'package:khudkibook/services/share_service.dart';
import 'package:velocity_x/velocity_x.dart';

class BookDetailScreen extends StatefulWidget {
  final BookMaterial material;

  const BookDetailScreen({super.key, required this.material});

  @override
  State<BookDetailScreen> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends State<BookDetailScreen> {
  final DownloadService _downloadService = DownloadService();
  final AdService _adService = AdService();
  bool _isDownloading = false;
  bool _isDownloaded = false;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _checkDownloaded();
  }

  Future<void> _checkDownloaded() async {
    final item = await _downloadService.getDownloadedItem(widget.material.downloadUrl);
    if (item != null && mounted) {
      setState(() => _isDownloaded = true);
    }
  }

  Future<void> _download() async {
    setState(() {
      _isDownloading = true;
      _progress = 0;
    });

    final fileName = '${widget.material.name}_${widget.material.type}.pdf';

    final item = await _downloadService.downloadFile(
      url: widget.material.downloadUrl,
      fileName: fileName,
      onProgress: (progress) {
        if (mounted) setState(() => _progress = progress);
      },
    );

    if (!mounted) return;
    setState(() => _isDownloading = false);

    if (item != null) {
      setState(() => _isDownloaded = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: 'Downloaded: ${item.name}'.text.white.make(),
          backgroundColor: Colors.green.shade600,
          action: SnackBarAction(
            label: 'Open',
            textColor: Colors.white,
            onPressed: () => _open(item),
          ),
        ),
      );
      _adService.showInterstitialAd();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Download failed or not available'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _open([DownloadItem? item]) async {
    final target = item ??
        await _downloadService
            .getDownloadedItem(widget.material.downloadUrl);
    if (target == null || !mounted) return;
    final path = await _downloadService.getLocalPath(target);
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
        builder: (_) => PdfReaderScreen(
          title: target.name,
          filePath: path,
        ),
      ),
    );
  }

  Future<void> _viewOnline() async {
    _adService.showInterstitialAd();
    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BookViewerScreen(material: widget.material),
        ),
      );
    }
  }

  Future<void> _shareApp() async {
    await shareApp();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.material;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: m.name.text.bold.color(context.primaryColor).xl2.make(),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Share Khudkibook',
            onPressed: _shareApp,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context, m),
            const SizedBox(height: 20),
            m.name.text.xl3.bold.center.color(context.primaryColor).make(),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _typeColor(m.type).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    m.type,
                    style: TextStyle(
                      color: _typeColor(m.type),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _InfoRow(
                        icon: Icons.business,
                        label: 'Branch',
                        value: m.branch),
                    _InfoRow(
                        icon: Icons.format_list_numbered,
                        label: 'Semester',
                        value: m.semester),
                    _InfoRow(
                        icon: Icons.school,
                        label: 'Subject',
                        value: m.subject),
                    _InfoRow(
                        icon: Icons.category,
                        label: 'Type',
                        value: m.type,
                        isLast: true),
                    if (m.size.isNotEmpty)
                      _InfoRow(
                          icon: Icons.data_usage,
                          label: 'Size',
                          value: m.size,
                          isLast: true),
                  ],
                ),
              ),
            ),
            if (m.description.isNotEmpty) ...[
              const SizedBox(height: 16),
              'Description'.text.bold.color(context.primaryColor).xl2.make(),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: m.description.text.color(context.primaryColor).make(),
                ),
              ),
            ],
            const SizedBox(height: 24),
            if (_isDownloading) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: _progress,
                  minHeight: 8,
                  backgroundColor: context.isDarkMode
                      ? Colors.white.withValues(alpha: 0.1)
                      : Colors.black.withValues(alpha: 0.06),
                ),
              ),
              const SizedBox(height: 8),
              'Downloading... ${(_progress * 100).toStringAsFixed(0)}%'
                  .text
                  .center
                  .color(context.primaryColor)
                  .make(),
              const SizedBox(height: 16),
            ],
            if (_isDownloaded)
              ElevatedButton.icon(
                onPressed: _isDownloading ? null : _open,
                icon: const Icon(Icons.download_done),
                label: const Text('Open Downloaded File'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade600,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: _isDownloading ? null : _download,
                icon: _isDownloading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.download),
                label: Text(_isDownloading
                    ? 'Downloading...'
                    : 'Download (In-App)'),
              ),
            if (m.viewUrl.isNotEmpty && m.viewUrl != '0') ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _viewOnline,
                icon: const Icon(Icons.remove_red_eye),
                label: const Text('View Online'),
              ),
            ],
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DownloadsScreen()),
              ),
              icon: const Icon(Icons.folder),
              label: 'My Downloads'.text.make(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, BookMaterial m) {
    if (m.imageUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: CachedNetworkImage(
          imageUrl: m.imageUrl,
          height: 200,
          fit: BoxFit.cover,
          placeholder: (_, __) => _gradientHeader(context, m),
          errorWidget: (_, __, ___) => _gradientHeader(context, m),
        ),
      );
    }
    return _gradientHeader(context, m);
  }

  Widget _gradientHeader(BuildContext context, BookMaterial m) {
    final List<Color> colors;
    switch (m.type) {
      case 'book':
        colors = [Colors.blue.shade400, Colors.indigo.shade700];
      case 'syllabus':
        colors = [Colors.green.shade400, Colors.teal.shade700];
      case 'paper':
        colors = [Colors.orange.shade400, Colors.deepOrange.shade700];
      case 'notes':
        colors = [Colors.purple.shade400, Colors.deepPurple.shade700];
      default:
        colors = [Colors.teal.shade400, Colors.teal.shade700];
    }

    return Container(
      height: 200,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Center(
        child: Icon(m.typeIconData, color: Colors.white, size: 72),
      ),
    );
  }

  Color _typeColor(String type) {
    switch (type) {
      case 'book':
        return Colors.blue.shade600;
      case 'syllabus':
        return Colors.green.shade600;
      case 'paper':
        return Colors.orange.shade700;
      case 'notes':
        return Colors.purple.shade600;
      default:
        return Colors.teal.shade600;
    }
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: context.isDarkMode
                  ? Colors.orange.withValues(alpha: 0.15)
                  : Colors.orange.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: Colors.orange.shade600, size: 18),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 90,
            child: label.text.bold.color(context.primaryColor).make(),
          ),
          Expanded(
            child: value.text.color(context.primaryColor).make(),
          ),
        ],
      ),
    );
  }
}