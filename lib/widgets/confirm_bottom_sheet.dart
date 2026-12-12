import 'package:flutter/material.dart';

import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/app_icon.dart';

/// Shows a confirmation as a modal bottom sheet.
///
/// Bottom sheets are used instead of [AlertDialog] everywhere in this app
/// because Flutter's M3 [AlertDialog] wraps its content in [IntrinsicWidth],
/// which requests intrinsic dimensions from the whole subtree. With the app's
/// themed widget tree that raises the "LayoutBuilder does not support
/// returning intrinsic dimensions" exception.
///
/// The primary action is the only filled button; "cancel" stays quiet.
Future<bool?> showConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  IconData icon = Icons.warning_amber_rounded,
  IconData buttonIcon = Icons.delete_forever_rounded,
  Color? accent,
}) {
  final ColorScheme cs = Theme.of(context).colorScheme;
  final Color accentColor = accent ?? AppColors.danger;
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: false,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: cs.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (BuildContext sheetContext) {
      bool popped = false;
      void close(bool value) {
        if (popped) return;
        popped = true;
        Navigator.pop(sheetContext, value);
      }

      return RepaintBoundary(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.22),
                      borderRadius: AppRadius.all(AppRadius.pill),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: AppIcon(icon, color: accentColor, size: 28),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: sheetContext.tt.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: sheetContext.tt.bodyMedium!
                      .copyWith(color: sheetContext.muted),
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => close(false),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          side: BorderSide(
                            color: sheetContext.outlineSoft,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.all(AppRadius.md),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: accentColor,
                          borderRadius: AppRadius.all(AppRadius.md),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: AppRadius.all(AppRadius.md),
                            onTap: () => close(true),
                            child: SizedBox(
                              height: 50,
                              child: Center(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    AppIcon(
                                      buttonIcon,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Text(
                                      confirmLabel,
                                      style: sheetContext.tt.titleSmall!
                                          .copyWith(color: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
