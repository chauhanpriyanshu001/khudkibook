import 'package:share_plus/share_plus.dart';

/// Shares the Khudkibook app with friends. Used from book pages so users can
/// grow the app while browsing material.
Future<void> shareApp() async {
  await SharePlus.instance.share(
    ShareParams(
      title: 'Khudkibook',
      text: 'Download GTU books for free with the Khudkibook app!\n'
          'Semester books, papers and syllabi for your branch - '
          'right on your phone.\n\n'
          'Download the app: https://khudkibook.in',
    ),
  );
}