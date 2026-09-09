import 'package:flutter/material.dart';

import 'package:khudkibook/theme/app_colors.dart';
import 'package:khudkibook/theme/app_dimens.dart';

/// Local, vector-drawn brand mark.
///
/// The previous logo was a hot-linked PNG from a third-party CDN: it needed
/// the network to render, flashed a placeholder on every screen, and was not
/// actually the product's brand. This draws instantly, offline, in both
/// themes.
class AppLogo extends StatelessWidget {
  final double size;
  final bool rounded;

  const AppLogo({super.key, this.size = 80, this.rounded = true});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Khudkibook',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: AppColors.brandGradient,
          ),
          borderRadius: rounded
              ? BorderRadius.circular(size * 0.28)
              : BorderRadius.zero,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: AppColors.brandStrong.withValues(alpha: 0.28),
              blurRadius: size * 0.25,
              offset: Offset(0, size * 0.08),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            Icons.auto_stories_rounded,
            color: Colors.white,
            size: size * 0.52,
          ),
        ),
      ),
    );
  }
}

/// Logo + wordmark, used in the app bar and the drawer header.
class AppWordmark extends StatelessWidget {
  final double logoSize;
  final Color? color;
  final String? tagline;

  const AppWordmark({
    super.key,
    this.logoSize = 34,
    this.color,
    this.tagline,
  });

  @override
  Widget build(BuildContext context) {
    final TextTheme tt = Theme.of(context).textTheme;
    final Color c = color ?? Theme.of(context).colorScheme.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AppLogo(size: logoSize),
        const SizedBox(width: AppSpacing.md),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Khudkibook',
              style: tt.titleLarge!.copyWith(color: c),
            ),
            if (tagline != null)
              Text(
                tagline!,
                style: tt.labelSmall!.copyWith(
                  color: c.withValues(alpha: 0.7),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
