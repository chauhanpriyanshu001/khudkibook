import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:velocity_x/velocity_x.dart';

class AppLogo extends StatelessWidget {
  final double size;
  final String url;

  const AppLogo({
    super.key,
    this.size = 80,
    this.url = 'https://cdn2.iconfinder.com/data/icons/diwali-2027/32/'
        'shree_sree_hindu_gita_book_holy_religion-512.png',
  });

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      imageUrl: url,
      width: size,
      height: size,
      placeholder: (context, url) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: context.isDarkMode
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.06),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.menu_book, size: 48, color: Colors.orange),
      ),
      errorWidget: (context, url, error) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: context.isDarkMode
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.06),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.menu_book, size: 48, color: Colors.orange),
      ),
    );
  }
}