import 'package:flutter/material.dart';

class SlidingCategoryPills extends StatefulWidget {
  final List<String> items;
  final String selectedItem;
  final ValueChanged<String> onSelected;
  final EdgeInsetsGeometry padding;
  final double height;
  final double spacing;
  final double horizontalItemPadding;
  final Color activeColor;
  final Color inactiveColor;
  final Color activeTextColor;
  final Color inactiveTextColor;
  final Color borderColor;

  const SlidingCategoryPills({
    super.key,
    required this.items,
    required this.selectedItem,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
    this.height = 36,
    this.spacing = 8,
    this.horizontalItemPadding = 16,
    this.activeColor = const Color(0xFF004AAD),
    required this.inactiveColor,
    this.activeTextColor = Colors.white,
    required this.inactiveTextColor,
    required this.borderColor,
  });

  @override
  State<SlidingCategoryPills> createState() => _SlidingCategoryPillsState();
}

class _SlidingCategoryPillsState extends State<SlidingCategoryPills> {
  final ScrollController _scrollController = ScrollController();
  late List<GlobalKey> _chipKeys;
  int _slideDirection = 1; // 1 = geser ke kanan, -1 = geser ke kiri

  @override
  void initState() {
    super.initState();
    _chipKeys = List.generate(widget.items.length, (_) => GlobalKey());
  }

  @override
  void didUpdateWidget(covariant SlidingCategoryPills oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      _chipKeys = List.generate(widget.items.length, (_) => GlobalKey());
    }
    if (oldWidget.selectedItem != widget.selectedItem) {
      final oldIdx = oldWidget.items.indexOf(oldWidget.selectedItem);
      final newIdx = widget.items.indexOf(widget.selectedItem);
      if (oldIdx != -1 && newIdx != -1) {
        _slideDirection = newIdx >= oldIdx ? 1 : -1;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToSelected(newIdx);
      });
    }
  }

  void _scrollToSelected(int index) {
    if (!mounted || index < 0 || index >= _chipKeys.length) return;
    final ctx = _chipKeys[index].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.5,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: ListView.separated(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: widget.padding,
        itemCount: widget.items.length,
        separatorBuilder: (_, _) => SizedBox(width: widget.spacing),
        itemBuilder: (context, index) {
          final item = widget.items[index];
          final isSelected = item == widget.selectedItem;

          return GestureDetector(
            key: _chipKeys[index],
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (!isSelected) {
                widget.onSelected(item);
              }
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Container(
                height: widget.height,
                decoration: BoxDecoration(
                  color: widget.inactiveColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color:
                        isSelected ? widget.activeColor : widget.borderColor,
                  ),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Kapsul biru yang meluncur masuk sesuai arah perpindahan kategori
                    Positioned.fill(
                      child: AnimatedAlign(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        alignment: isSelected
                            ? Alignment.center
                            : (_slideDirection >= 0
                                ? Alignment.centerLeft
                                : Alignment.centerRight),
                        child: AnimatedFractionallySizedBox(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          widthFactor: isSelected ? 1.0 : 0.0,
                          heightFactor: 1.0,
                          child: Container(
                            decoration: BoxDecoration(
                              color: widget.activeColor,
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Teks chip yang selalu center dan pas di dalam kotaknya
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: widget.horizontalItemPadding,
                      ),
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        style: DefaultTextStyle.of(context).style.copyWith(
                              fontSize: 12.5,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: isSelected
                                  ? widget.activeTextColor
                                  : widget.inactiveTextColor,
                            ),
                        child: Text(
                          item,
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}