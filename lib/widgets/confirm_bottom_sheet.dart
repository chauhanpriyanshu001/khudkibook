import 'package:flutter/material.dart';
import 'package:velocity_x/velocity_x.dart';

/// Shows a destructive-action confirmation as a modal bottom sheet.
///
/// Bottom sheets are used instead of [AlertDialog] everywhere in this app
/// because Flutter's M3 [AlertDialog] wraps its content in [IntrinsicWidth],
/// which requests intrinsic dimensions from the whole subtree. With the app's
/// themed widget tree that raises the "LayoutBuilder does not support
/// returning intrinsic dimensions" exception.
Future<bool?> showConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  IconData icon = Icons.warning_amber_rounded,
}) {
  final primary = Theme.of(context).colorScheme.primary;
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: false,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              margin: EdgeInsets.zero,
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.red.shade600, size: 30),
            ),
            const SizedBox(height: 16),
            title.text.xl2.bold.center.color(primary).make(),
            const SizedBox(height: 8),
            message.text.center.color(primary.withValues(alpha: 0.7)).make(),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(context, false),
              icon: const Icon(Icons.close),
              label: const Text('Cancel'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).disabledColor.withValues(alpha: 0.15),
                foregroundColor: primary,
                elevation: 0,
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.delete_forever),
              label: Text(confirmLabel),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}