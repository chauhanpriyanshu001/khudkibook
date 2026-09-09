import 'package:flutter/material.dart';
import 'package:khudkibook/screens/books/pdf_reader_screen.dart';
import 'package:khudkibook/services/download_service.dart';
import 'package:khudkibook/widgets/confirm_bottom_sheet.dart';
import 'package:khudkibook/widgets/empty_state.dart';
import 'package:khudkibook/widgets/skeleton.dart';
import 'package:intl/intl.dart';
import 'package:velocity_x/velocity_x.dart';

class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  final DownloadService _downloadService = DownloadService();
  List<DownloadItem> _downloads = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDownloads();
  }

  Future<void> _loadDownloads() async {
    final downloads = await _downloadService.getDownloadedFiles();
    if (mounted) {
      setState(() {
        _downloads = downloads;
        _isLoading = false;
      });
    }
  }

  Future<void> _openFile(DownloadItem item) async {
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

  Future<void> _confirmDelete(DownloadItem item) async {
    final confirmed = await showConfirmSheet(
      context,
      title: 'Delete download?',
      message: '${item.name}\nwill be removed from your device.',
      confirmLabel: 'Delete',
    );

    if (confirmed == true) {
      await _downloadService.deleteFile(item);
      _loadDownloads();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.download, size: 24),
            const SizedBox(width: 8),
            'My Downloads'.text.bold.color(context.primaryColor).xl2.make(),
          ],
        ),
      ),
      body: _isLoading
          ? const SkeletonList(count: 5)
          : _downloads.isEmpty
              ? const AppEmptyState(
                  icon: Icons.download_for_offline_outlined,
                  title: 'No downloads yet',
                  subtitle:
                      'Download books to read offline\nanytime, anywhere.',
                )
              : RefreshIndicator(
                  color: Colors.orange.shade600,
                  onRefresh: _loadDownloads,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(12),
                    itemCount: _downloads.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final download = _downloads[index];
                      return Card(
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          leading: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.picture_as_pdf,
                                color: Colors.red),
                          ),
                          title: download.name.text.bold
                              .maxLines(2)
                              .ellipsis
                              .color(context.primaryColor)
                              .make(),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (download.fileSize > 0)
                                _downloadService
                                    .formatFileSize(download.fileSize)
                                    .text
                                    .sm
                                    .color(context.primaryColor)
                                    .make(),
                              'Downloaded: ${_formatDate(download.downloadedAt)}'
                                  .text
                                  .xs
                                  .color(
                                      context.primaryColor.withValues(alpha: 0.6))
                                  .make(),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.menu_book),
                                tooltip: 'Open',
                                color: Colors.orange.shade600,
                                onPressed: () => _openFile(download),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                tooltip: 'Delete',
                                onPressed: () => _confirmDelete(download),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  String _formatDate(DateTime time) {
    return DateFormat('d MMM yyyy').format(time);
  }
}