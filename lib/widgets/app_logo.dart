import 'package:flutter/material.dart';

import 'package:khudkibook/theme/app_dimens.dart';
import 'package:khudkibook/theme/context_ext.dart';
import 'package:khudkibook/widgets/paper_art.dart';

/// The real Khudkibook brand mark, bundled with the app.
///
/// Renders the official logo (assets/img/bg.png) locally so it works offline
/// and in both themes, with a gentle floating motion to match the playful
/// icon language used across the app.
class AppLogo extends StatelessWidget {
  final double size;
  final bool rounded;
  final bool float;

  const AppLogo({
    super.key,
    this.size = 80,
    this.rounded = true,
    this.float = true,
  });

  @override
  Widget build(BuildContext context) {
    final Widget mark = Semantics(
      label: 'Khudkibook',
      image: true,
      child: ClipRRect(
        borderRadius:
            rounded ? BorderRadius.circular(size * 0.24) : BorderRadius.zero,
        child: Image.asset(
          'assets/img/bg.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
    );

    return float ? FloatingArt(intensity: 0.5, child: mark) : mark;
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
    final Color c = color ?? context.headingColor;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AppLogo(size: logoSize, float: false),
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
