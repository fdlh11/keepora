import 'package:flutter/material.dart';

/// Menampilkan konten daftar terfilter secara instan tanpa transisi
/// bertumpuk maupun perubahan ukuran paksa (bebas kedip dan anti-bumpy).
class AnimatedCategorySwitcher extends StatelessWidget {
  final String category;
  final Widget child;

  const AnimatedCategorySwitcher({
    super.key,
    required this.category,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return child;
  }
}