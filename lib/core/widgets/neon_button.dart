import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class NeonButton extends StatefulWidget {
  const NeonButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.isLoading = false,
    this.enabled = true,
    this.color = AppColors.neonCyan,
    this.expanded = true,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool enabled;
  final Color color;
  final bool expanded;

  @override
  State<NeonButton> createState() => _NeonButtonState();
}

class _NeonButtonState extends State<NeonButton> {
  bool _pressed = false;

  bool get _canTap =>
      widget.enabled && !widget.isLoading && widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final Widget content = AnimatedScale(
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      scale: _pressed ? 0.98 : 1,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        constraints: const BoxConstraints(minHeight: 52, minWidth: 52),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.md),
          gradient: LinearGradient(
            colors: <Color>[
              widget.color,
              Color.lerp(widget.color, AppColors.neonPurple, 0.38)!,
            ],
          ),
          boxShadow:
              _canTap
                  ? <BoxShadow>[
                    BoxShadow(
                      color: widget.color.withValues(
                        alpha: _pressed ? 0.22 : 0.44,
                      ),
                      blurRadius: _pressed ? 12 : 22,
                      spreadRadius: _pressed ? 0 : 1,
                    ),
                  ]
                  : const <BoxShadow>[],
        ),
        child: Opacity(
          opacity: _canTap ? 1 : 0.48,
          child: Row(
            mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (widget.isLoading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.background,
                  ),
                )
              else if (widget.icon != null)
                Icon(widget.icon, size: 20, color: AppColors.background),
              if (widget.isLoading || widget.icon != null)
                const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  widget.label,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(color: AppColors.background),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: _canTap,
      label: widget.label,
      child: MouseRegion(
        cursor: _canTap ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _canTap ? (_) => setState(() => _pressed = true) : null,
          onTapCancel: _canTap ? () => setState(() => _pressed = false) : null,
          onTapUp: _canTap ? (_) => setState(() => _pressed = false) : null,
          onTap: _canTap ? widget.onPressed : null,
          child:
              widget.expanded
                  ? SizedBox(width: double.infinity, child: content)
                  : content,
        ),
      ),
    );
  }
}
