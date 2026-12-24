import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import 'status_indicator.dart';

/// Kartu sensor estetik dengan ikon bergradien, angka tabular,
/// serta animasi ringan saat kartu disentuh dan saat nilai berubah.
class SensorCard extends StatefulWidget {
  const SensorCard({
    super.key,
    required this.title,
    required this.valueText,
    required this.icon,
    required this.statusLabel,
    required this.statusTone,
    this.unit,
    this.subtitle,
    this.accentColor = AppTheme.cyanAccent,
    this.footer,
    this.onTap,
  });

  final String title;
  final String valueText;
  final String? unit;
  final String? subtitle;
  final IconData icon;
  final String statusLabel;
  final IndicatorTone statusTone;
  final Color accentColor;
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  State<SensorCard> createState() => _SensorCardState();
}

class _SensorCardState extends State<SensorCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final hasSubtitle =
        widget.subtitle != null && widget.subtitle!.trim().isNotEmpty;
    final isAlert = widget.statusTone == IndicatorTone.warning ||
        widget.statusTone == IndicatorTone.danger;
    final alertColor = widget.statusTone == IndicatorTone.danger
        ? AppTheme.statusDanger
        : AppTheme.statusWarning;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 10),
            child: child,
          ),
        );
      },
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          decoration: BoxDecoration(
            gradient: isAlert
                ? LinearGradient(
                    colors: [
                      AppTheme.cardBackground,
                      alertColor.withValues(alpha: 0.04),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isAlert ? null : AppTheme.cardBackground,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isAlert
                  ? alertColor.withValues(alpha: 0.45)
                  : AppTheme.borderSubtle,
              width: isAlert ? 1.4 : 1,
            ),
            boxShadow: AppTheme.softCardShadow,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: widget.onTap,
              onTapDown: widget.onTap != null
                  ? (_) => setState(() => _isPressed = true)
                  : null,
              onTapUp: widget.onTap != null
                  ? (_) => setState(() => _isPressed = false)
                  : null,
              onTapCancel: widget.onTap != null
                  ? () => setState(() => _isPressed = false)
                  : null,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      crossAxisAlignment: hasSubtitle
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                widget.accentColor.withValues(alpha: 0.18),
                                widget.accentColor.withValues(alpha: 0.08),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: widget.accentColor.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Icon(
                            widget.icon,
                            color: widget.accentColor,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.title,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                  letterSpacing: -0.1,
                                  height: 1.2,
                                ),
                                maxLines: hasSubtitle ? 1 : 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (hasSubtitle) ...[
                                const SizedBox(height: 2),
                                Text(
                                  widget.subtitle!,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.14),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: Row(
                        key: ValueKey('${widget.valueText}-${widget.unit}'),
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: Text(
                              widget.valueText,
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.navyPrimary,
                                letterSpacing: -0.6,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (widget.unit != null &&
                              widget.unit!.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Text(
                              widget.unit!,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    StatusIndicator(
                      label: widget.statusLabel,
                      tone: widget.statusTone,
                      compact: true,
                    ),
                    if (widget.footer != null) ...[
                      const SizedBox(height: 9),
                      widget.footer!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
