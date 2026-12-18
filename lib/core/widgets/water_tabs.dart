import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/motion.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/water_effects.dart';

class WaterTabItem<T> {
  const WaterTabItem({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// Pestañas subrayadas. El indicador se desliza entre pestañas con una
/// curva suave; con los efectos apagados salta sin animación.
class WaterTabs<T> extends StatefulWidget {
  const WaterTabs({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
  });

  final List<WaterTabItem<T>> items;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  State<WaterTabs<T>> createState() => _WaterTabsState<T>();
}

class _WaterTabsState<T> extends State<WaterTabs<T>> {
  final _stackKey = GlobalKey();
  late final List<GlobalKey> _keys = [
    for (final _ in widget.items) GlobalKey(),
  ];
  Rect? _rect;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didUpdateWidget(WaterTabs<T> old) {
    super.didUpdateWidget(old);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _measure() {
    if (!mounted) return;
    final index = widget.items.indexWhere((i) => i.value == widget.selected);
    final tab = index < 0 ? null : _keys[index].currentContext;
    final stack = _stackKey.currentContext;
    if (tab == null || stack == null) return;
    final tabBox = tab.findRenderObject()! as RenderBox;
    final stackBox = stack.findRenderObject()! as RenderBox;
    final origin = tabBox.localToGlobal(Offset.zero, ancestor: stackBox);
    final next = origin & tabBox.size;
    if (next != _rect) setState(() => _rect = next);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final line = dark ? NereusTokens.darkLine : NereusTokens.line;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final active = dark ? NereusTokens.darkInk : NereusTokens.navy;
    final duration = Motion.of(context, Motion.base);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: line.withValues(alpha: 0.7))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Stack(
          key: _stackKey,
          children: [
            Row(
              children: [
                for (var i = 0; i < widget.items.length; i++)
                  _Tab(
                    key: _keys[i],
                    item: widget.items[i],
                    color: widget.items[i].value == widget.selected
                        ? active
                        : muted,
                    selected: widget.items[i].value == widget.selected,
                    onTap: () => widget.onChanged(widget.items[i].value),
                  ),
              ],
            ),
            if (_rect != null)
              AnimatedPositioned(
                duration: duration,
                curve: Motion.slowCurve,
                left: _rect!.left + 8,
                width: _rect!.width - 16,
                top: _rect!.bottom - 3,
                height: 3,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(3),
                    ),
                    gradient: LinearGradient(
                      colors: [
                        NereusTokens.navy,
                        NereusTokens.hydroBlue,
                        NereusTokens.mint,
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Tab<T> extends StatelessWidget {
  const _Tab({
    super.key,
    required this.item,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final WaterTabItem<T> item;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: WaterRipple(
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (item.icon != null) ...[
                    Icon(item.icon, size: 16, color: color),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
