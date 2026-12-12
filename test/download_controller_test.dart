import 'package:flutter_test/flutter_test.dart';

import 'package:khudkibook/services/download_controller.dart';
import 'package:khudkibook/services/download_notification_service.dart';
import 'package:khudkibook/services/download_service.dart';

void main() {
  test('download service normalizes share links and sanitizes names', () {
    const String direct =
        'https://drive.usercontent.google.com/download?id=abc123&export=download&confirm=t';
    expect(
      DownloadService.normalizeUrl(
        'https://drive.google.com/file/d/abc123/view?usp=sharing',
      ),
      direct,
    );
    expect(
      DownloadService.normalizeUrl(
        'https://drive.google.com/file/d/abc123?usp=drive_link',
      ),
      direct,
    );
    expect(
      DownloadService.normalizeUrl(
        'https://drive.google.com/open?id=abc123',
      ),
      direct,
    );
    expect(
      DownloadService.normalizeUrl(
        'https://drive.usercontent.google.com/download?id=abc123&export=download',
      ),
      direct,
    );
    expect(
      DownloadService.normalizeUrl(
        'https://www.dropbox.com/s/abc/book.pdf?dl=0',
      ),
      'https://www.dropbox.com/s/abc/book.pdf?dl=1',
    );
    expect(DownloadService.safeFileName('A/B:C?.pdf'), 'ABC.pdf');
    expect(DownloadService.safeFileName('Notes'), 'Notes.pdf');
  });

  test('download service extracts Google Drive confirm links', () {
    expect(
      DownloadService.driveConfirmUrl(
        'https://drive.google.com/uc?export=download&id=abc123',
        '<a href="/uc?export=download&amp;confirm=t&amp;id=abc123">',
      ),
      'https://drive.usercontent.google.com/download?id=abc123&export=download&confirm=t',
    );
    expect(
      DownloadService.driveConfirmUrl(
        'https://example.test/file.pdf',
        'confirm=t&id=abc123',
      ),
      isNull,
    );
  });

  test('active download tracks progress and status', () {
    final ActiveDownload download = ActiveDownload(
      id: '1',
      url: 'https://example.test/book.pdf',
      fileName: 'book.pdf',
      title: 'Book',
    );

    expect(download.status, ActiveDownloadStatus.downloading);
    expect(download.fraction, 0.0);
    expect(download.statusLabel, 'Downloading');

    download.received = 50;
    download.total = 100;
    expect(download.fraction, 0.5);

    download.received = 150;
    expect(download.fraction, 1.0);

    download.status = ActiveDownloadStatus.paused;
    expect(download.statusLabel, 'Paused');
  });

  test('download notification actions are safe when idle', () async {
    final DownloadController controller = DownloadController.instance;

    expect(controller.activeDownloads, isEmpty);
    await controller.cancel('missing');
    await controller.resume('missing');
    await controller.retry('missing');
    await controller.open('missing');
    await controller.handleNotificationAction(
      'missing',
      DownloadNotificationService.actionCancel,
    );

    expect(controller.activeDownloads, isEmpty);
  });
}
