import 'package:flutter/material.dart';

/// Transisi konten terfilter saat kategori berubah: fade 200ms dengan
/// pergeseran vertikal halus 6px, dikunci berdasarkan kategori terpilih.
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
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      reverseDuration: const Duration(milliseconds: 200),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.topCenter,
        children: [
          ...previousChildren,
          ?currentChild,
        ],
      ),
      transitionBuilder: (child, animation) {
        final slide = Tween<double>(begin: 6.0, end: 0.0).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: AnimatedBuilder(
            animation: slide,
            child: child,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, slide.value),
              child: child,
            ),
          ),
        );
      },
      child: KeyedSubtree(
        key: ValueKey<String>(category),
        child: child,
      ),
    );
  }
}
