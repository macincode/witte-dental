import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/controllers/theme_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_utils.dart';
import '../models/app_tour_step.dart';
import '../services/app_tour_service.dart';

/// Displays an interactive clinical spotlight coach-mark tour over the live UI.
class AppTourOverlay {
  AppTourOverlay._();

  static Future<void> show(
    BuildContext context, {
    required String tourKey,
    required List<AppTourStep> steps,
    bool markCompletedOnClose = true,
    Future<void> Function()? onClose,
  }) async {
    if (steps.isEmpty || AppTourService.isTourActive || !context.mounted) {
      return;
    }

    AppTourService.isTourActive = true;
    try {
      await showGeneralDialog<void>(
        context: context,
        barrierLabel: 'App Tour',
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (dialogCtx, _, __) => _AppTourOverlayView(steps: steps),
        transitionBuilder: (ctx, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      );
    } finally {
      if (onClose != null) {
        try {
          await onClose();
        } catch (_) {}
      }
      AppTourService.isTourActive = false;
      if (markCompletedOnClose) {
        await AppTourService.markCompleted(tourKey);
      }
    }
  }
}

class _AppTourOverlayView extends StatefulWidget {
  const _AppTourOverlayView({required this.steps});

  final List<AppTourStep> steps;

  @override
  State<_AppTourOverlayView> createState() => _AppTourOverlayViewState();
}

class _AppTourOverlayViewState extends State<_AppTourOverlayView>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  Rect? _targetRect;
  bool _preparing = true;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepareStep(0));
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _prepareStep(int nextIndex) async {
    if (!mounted || nextIndex < 0 || nextIndex >= widget.steps.length) return;
    setState(() {
      _index = nextIndex;
      _preparing = true;
    });

    final step = widget.steps[nextIndex];
    if (step.onBeforeShow != null) {
      try {
        await step.onBeforeShow!();
      } catch (_) {}
    }

    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    Rect? resolvedRect;
    final targetCtx = step.targetKey?.currentContext;
    if (targetCtx != null && targetCtx.mounted) {
      try {
        if (Scrollable.maybeOf(targetCtx) != null) {
          await Scrollable.ensureVisible(
            targetCtx,
            alignment: 0.3,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
          await WidgetsBinding.instance.endOfFrame;
        }
      } catch (_) {}

      if (mounted && targetCtx.mounted) {
        final renderObj = targetCtx.findRenderObject();
        final overlayBox = context.findRenderObject() as RenderBox?;
        if (renderObj is RenderBox &&
            renderObj.hasSize &&
            overlayBox != null &&
            overlayBox.hasSize) {
          final topLeft = renderObj.localToGlobal(
            Offset.zero,
            ancestor: overlayBox,
          );
          var rawRect = topLeft & renderObj.size;
          if (step.rectTransform != null) {
            rawRect = step.rectTransform!(
              rawRect,
              MediaQuery.paddingOf(context),
            );
          }
          final padded = Rect.fromLTRB(
            rawRect.left - step.targetPadding.left,
            rawRect.top - step.targetPadding.top,
            rawRect.right + step.targetPadding.right,
            rawRect.bottom + step.targetPadding.bottom,
          );
          final viewport = Offset.zero & overlayBox.size;
          final clipped = padded.intersect(viewport);
          if (!clipped.isEmpty && clipped.width > 4 && clipped.height > 4) {
            resolvedRect = clipped;
          }
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _targetRect = resolvedRect;
      _preparing = false;
    });
  }

  void _next() {
    HapticUtils.selection();
    if (_index + 1 >= widget.steps.length) {
      Navigator.of(context).maybePop();
    } else {
      _prepareStep(_index + 1);
    }
  }

  void _back() {
    if (_index <= 0) return;
    HapticUtils.selection();
    _prepareStep(_index - 1);
  }

  void _skip() {
    HapticUtils.light();
    Navigator.of(context).maybePop();
  }

  bool _isPureDark(BuildContext context) {
    if (Get.isRegistered<ThemeController>() &&
        Get.find<ThemeController>().isPureDark) {
      return true;
    }
    return Theme.of(context).scaffoldBackgroundColor ==
        AppTheme.pureDarkBackgroundColor;
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[_index];
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pureDark = _isPureDark(context);
    // Keep a single consistent accent color from the 1st step across the tour.
    final accent = widget.steps.first.accentColor ?? scheme.primary;
    final media = MediaQuery.of(context);
    final screenSize = media.size;
    final safeTop = media.padding.top + 12;
    final safeBottom = media.padding.bottom + 12;

    final cardBg = pureDark
        ? AppTheme.pureDarkSurfaceColor
        : (isDark ? const Color(0xFF131D2E) : scheme.surface);
    final insetSurface = pureDark
        ? AppTheme.pureDarkContainerHigh
        : scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.42 : 0.52);
    final borderColor = pureDark
        ? AppTheme.pureDarkBorderColor
        : (isDark
              ? scheme.outlineVariant
              : accent.withValues(alpha: 0.28));

    const horizontalMargin = 16.0;
    final maxCardWidth = math.min<double>(
      430,
      screenSize.width - (horizontalMargin * 2),
    );
    final cardLeft = (screenSize.width - maxCardWidth) / 2;

    double? top;
    double? bottom;
    var resolvedLeft = cardLeft;
    var resolvedMaxWidth = maxCardWidth;
    var showBeakAboveCard = false;
    var showBeakBelowCard = false;
    var maxCardHeight = screenSize.height - safeTop - safeBottom - 20;

    final rect = _targetRect;
    if (rect != null) {
      final spaceAbove = rect.top - safeTop - 16;
      final spaceBelow = (screenSize.height - safeBottom) - rect.bottom - 16;
      final spaceRight = screenSize.width - rect.right - 28;
      final isTallLeftDrawer =
          rect.height >= screenSize.height * 0.45 &&
          rect.left < 60 &&
          rect.width < screenSize.width * 0.72;

      if (isTallLeftDrawer && spaceRight >= 280) {
        // Wide screen or landscape with an open left-drawer: dock beside it.
        resolvedLeft = rect.right + 14;
        resolvedMaxWidth = math.min<double>(400, spaceRight);
        top = safeTop + 24;
        maxCardHeight = screenSize.height - top - safeBottom;
      } else if (rect.height < screenSize.height * 0.58 &&
          (spaceBelow >= 230 || spaceAbove >= 230)) {
        if (spaceBelow >= 230 || spaceBelow >= spaceAbove) {
          top = rect.bottom + 12;
          maxCardHeight = math.max(120, spaceBelow - 10);
          showBeakAboveCard = true;
        } else {
          bottom = (screenSize.height - rect.top) + 12;
          maxCardHeight = math.max(120, spaceAbove - 10);
          showBeakBelowCard = true;
        }
      } else {
        // Tall target on phone (e.g. open drawer list): anchor neatly at bottom.
        bottom = safeBottom + 4;
        maxCardHeight = math.min(screenSize.height * 0.48, maxCardHeight);
      }
    }

    final targetCenterX = rect?.center.dx ?? (screenSize.width / 2);
    final beakCenterInCard = (targetCenterX - resolvedLeft).clamp(
      26.0,
      resolvedMaxWidth - 26.0,
    );
    final progressValue = (_index + 1) / widget.steps.length;

    final cardBody = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: resolvedMaxWidth,
        maxHeight: maxCardHeight,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: pureDark ? 0.55 : 0.26),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Slim clinical progress ribbon matching the app's card top accents
              LinearProgressIndicator(
                value: progressValue,
                minHeight: 3.5,
                backgroundColor: accent.withValues(alpha: 0.12),
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: pureDark ? 0.22 : 0.12),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(step.icon, size: 19, color: accent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: accent.withValues(
                                    alpha: isDark ? 0.2 : 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Text(
                                  step.badge,
                                  style: TextStyle(
                                    color: isDark
                                        ? Color.lerp(
                                            accent,
                                            Colors.white,
                                            0.28,
                                          )
                                        : accent,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Text(
                                '${_index + 1} of ${widget.steps.length}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            step.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _skip,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Skip',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.45,
                          fontSize: 13,
                        ),
                      ),
                      if (step.highlights.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: insetSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: pureDark
                                  ? AppTheme.pureDarkBorderColor
                                  : scheme.outlineVariant.withValues(
                                      alpha: 0.7,
                                    ),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0; i < step.highlights.length; i++)
                                Padding(
                                  padding: EdgeInsets.only(
                                    bottom: i == step.highlights.length - 1
                                        ? 0
                                        : 5,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Icon(
                                          Icons.check_circle_rounded,
                                          size: 14,
                                          color: accent,
                                        ),
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          step.highlights[i],
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Row(
                  children: [
                    for (var i = 0; i < widget.steps.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.only(right: 4),
                        height: 5,
                        width: i == _index ? 18 : 6,
                        decoration: BoxDecoration(
                          color: i == _index
                              ? accent
                              : (i < _index
                                    ? accent.withValues(alpha: 0.45)
                                    : scheme.outlineVariant),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    const Spacer(),
                    if (_index > 0) ...[
                      OutlinedButton(
                        onPressed: _preparing ? null : _back,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          minimumSize: Size.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        child: const Text(
                          'Back',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    FilledButton.icon(
                      onPressed: _preparing ? null : _next,
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        minimumSize: Size.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      icon: Icon(
                        _index + 1 >= widget.steps.length
                            ? Icons.check_rounded
                            : Icons.arrow_forward_rounded,
                        size: 16,
                      ),
                      label: Text(
                        _index + 1 >= widget.steps.length ? 'Finish' : 'Next',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final cardWithBeak = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showBeakAboveCard)
          SizedBox(
            height: 8,
            child: CustomPaint(
              painter: _TooltipBeakPainter(
                centerX: beakCenterInCard,
                pointUp: true,
                fillColor: accent,
                borderColor: borderColor,
              ),
            ),
          ),
        cardBody,
        if (showBeakBelowCard)
          SizedBox(
            height: 8,
            child: CustomPaint(
              painter: _TooltipBeakPainter(
                centerX: beakCenterInCard,
                pointUp: false,
                fillColor: cardBg,
                borderColor: borderColor,
              ),
            ),
          ),
      ],
    );

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (context, _) => CustomPaint(
              painter: _SpotlightPainter(
                targetRect: _targetRect,
                shape: step.shape,
                borderRadius: step.borderRadius,
                backdropColor: Colors.black.withValues(
                  alpha: isDark ? 0.78 : 0.68,
                ),
                ringColor: accent,
                pulseProgress: _pulseCtrl.value,
              ),
            ),
          ),
          if (top == null && bottom == null)
            Center(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalMargin,
                  safeTop,
                  horizontalMargin,
                  safeBottom,
                ),
                child: cardBody,
              ),
            )
          else
            Positioned(
              left: resolvedLeft,
              top: top,
              bottom: bottom,
              width: resolvedMaxWidth,
              child: cardWithBeak,
            ),
        ],
      ),
    );
  }
}

class _TooltipBeakPainter extends CustomPainter {
  const _TooltipBeakPainter({
    required this.centerX,
    required this.pointUp,
    required this.fillColor,
    required this.borderColor,
  });

  final double centerX;
  final bool pointUp;
  final Color fillColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    const halfW = 8.0;
    final x = centerX.clamp(halfW + 4, size.width - halfW - 4);
    final path = Path();
    if (pointUp) {
      path
        ..moveTo(x - halfW, size.height)
        ..lineTo(x, 0)
        ..lineTo(x + halfW, size.height)
        ..close();
    } else {
      path
        ..moveTo(x - halfW, 0)
        ..lineTo(x, size.height)
        ..lineTo(x + halfW, 0)
        ..close();
    }
    canvas.drawPath(path, Paint()..color = fillColor);

    final edgePath = Path();
    if (pointUp) {
      edgePath
        ..moveTo(x - halfW, size.height)
        ..lineTo(x, 0)
        ..lineTo(x + halfW, size.height);
    } else {
      edgePath
        ..moveTo(x - halfW, 0)
        ..lineTo(x, size.height)
        ..lineTo(x + halfW, 0);
    }
    canvas.drawPath(
      edgePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = borderColor,
    );
  }

  @override
  bool shouldRepaint(covariant _TooltipBeakPainter oldDelegate) {
    return oldDelegate.centerX != centerX ||
        oldDelegate.pointUp != pointUp ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor;
  }
}

class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter({
    required this.targetRect,
    required this.shape,
    required this.borderRadius,
    required this.backdropColor,
    required this.ringColor,
    required this.pulseProgress,
  });

  final Rect? targetRect;
  final AppTourSpotlightShape shape;
  final double borderRadius;
  final Color backdropColor;
  final Color ringColor;
  final double pulseProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final screenPath = Path()..addRect(Offset.zero & size);
    final rect = targetRect;

    if (rect == null) {
      canvas.drawPath(screenPath, Paint()..color = backdropColor);
      return;
    }

    final holePath = Path();
    if (shape == AppTourSpotlightShape.circle) {
      final diameter = math.max(rect.width, rect.height);
      final circleRect = Rect.fromCenter(
        center: rect.center,
        width: diameter,
        height: diameter,
      );
      holePath.addOval(circleRect);
    } else {
      holePath.addRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(borderRadius)),
      );
    }

    final overlayPath = Path.combine(
      PathOperation.difference,
      screenPath,
      holePath,
    );
    canvas.drawPath(overlayPath, Paint()..color = backdropColor);

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 + (pulseProgress * 1.4)
      ..color = ringColor.withValues(alpha: 0.72 + (pulseProgress * 0.28));
    canvas.drawPath(holePath, ringPaint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.shape != shape ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.backdropColor != backdropColor ||
        oldDelegate.ringColor != ringColor ||
        oldDelegate.pulseProgress != pulseProgress;
  }
}
