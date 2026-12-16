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
      final newIdx = widget.items.indexOf(widget.selectedItem);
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

          return _CategoryPill(
            chipKey: _chipKeys[index],
            label: item,
            isSelected: isSelected,
            height: widget.height,
            horizontalPadding: widget.horizontalItemPadding,
            activeColor: widget.activeColor,
            inactiveColor: widget.inactiveColor,
            activeTextColor: widget.activeTextColor,
            inactiveTextColor: widget.inactiveTextColor,
            borderColor: widget.borderColor,
            onTap: () {
              if (!isSelected) {
                widget.onSelected(item);
              }
            },
          );
        },
      ),
    );
  }
}

class _CategoryPill extends StatefulWidget {
  final GlobalKey chipKey;
  final String label;
  final bool isSelected;
  final double height;
  final double horizontalPadding;
  final Color activeColor;
  final Color inactiveColor;
  final Color activeTextColor;
  final Color inactiveTextColor;
  final Color borderColor;
  final VoidCallback onTap;

  const _CategoryPill({
    required this.chipKey,
    required this.label,
    required this.isSelected,
    required this.height,
    required this.horizontalPadding,
    required this.activeColor,
    required this.inactiveColor,
    required this.activeTextColor,
    required this.inactiveTextColor,
    required this.borderColor,
    required this.onTap,
  });

  @override
  State<_CategoryPill> createState() => _CategoryPillState();
}

class _CategoryPillState extends State<_CategoryPill> {
  bool _isPressed = false;

  void _setPressed(bool pressed) {
    if (_isPressed == pressed) return;
    setState(() => _isPressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final isSelected = widget.isSelected;

    return GestureDetector(
      key: widget.chipKey,
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 190),
          curve: Curves.easeOutCubic,
          height: widget.height,
          padding: EdgeInsets.symmetric(
            horizontal: widget.horizontalPadding,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? widget.activeColor : widget.inactiveColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? widget.activeColor : widget.borderColor,
            ),
          ),
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 190),
            curve: Curves.easeOutCubic,
            style: DefaultTextStyle.of(context).style.copyWith(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected
                      ? widget.activeTextColor
                      : widget.inactiveTextColor,
                ),
            child: Text(
              widget.label,
              maxLines: 1,
              softWrap: false,
            ),
          ),
        ),
      ),
    );
  }
}
