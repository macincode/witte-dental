import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Shared animated timeline node + glowing dashed connector rail used across
/// Patient, Doctor, Staff, and Admin dashboards.
class AnimatedTimelineStep extends StatelessWidget {
  const AnimatedTimelineStep({
    super.key,
    required this.index,
    required this.entranceAnimation,
    required this.pulseAnimation,
    required this.isFirst,
    required this.isLast,
    required this.isExpanded,
    required this.isActiveNode,
    required this.dotColor,
    required this.nextDotColor,
    required this.dotIcon,
    required this.onToggle,
    required this.card,
  });

  final int index;
  final Animation<double> entranceAnimation;
  final Animation<double> pulseAnimation;
  final bool isFirst;
  final bool isLast;
  final bool isExpanded;
  final bool isActiveNode;
  final Color dotColor;
  final Color nextDotColor;
  final IconData dotIcon;
  final VoidCallback onToggle;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    final start = math.min<double>(index * 0.09, 0.55);
    final end = math.min<double>(start + 0.45, 1);
    final curved = CurvedAnimation(
      parent: entranceAnimation,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.06, 0),
          end: Offset.zero,
        ).animate(curved),
        child: AnimatedBuilder(
          animation: Listenable.merge([curved, pulseAnimation]),
          builder: (context, child) {
            return CustomPaint(
              painter: AnimatedTimelineRailPainter(
                progress: curved.value,
                pulseValue: pulseAnimation.value,
                dotColor: dotColor,
                nextDotColor: nextDotColor,
                isFirst: isFirst,
                isLast: isLast,
                isExpanded: isExpanded,
                isActiveNode: isActiveNode,
                index: index,
              ),
              child: child,
            );
          },
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 36,
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Center(
                    child: GestureDetector(
                      onTap: onToggle,
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 220),
                        scale: isExpanded ? 1.12 : 1.0,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              width: 2.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: dotColor.withValues(
                                  alpha: isExpanded || isActiveNode
                                      ? 0.42
                                      : 0.18,
                                ),
                                blurRadius: isExpanded ? 9 : 5,
                                spreadRadius: isExpanded ? 1.5 : 0,
                              ),
                            ],
                          ),
                          child: Icon(
                            dotIcon,
                            size: 11.5,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: card,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AnimatedTimelineRailPainter extends CustomPainter {
  const AnimatedTimelineRailPainter({
    required this.progress,
    required this.pulseValue,
    required this.dotColor,
    required this.nextDotColor,
    required this.isFirst,
    required this.isLast,
    required this.isExpanded,
    required this.isActiveNode,
    required this.index,
  });

  final double progress;
  final double pulseValue;
  final Color dotColor;
  final Color nextDotColor;
  final bool isFirst;
  final bool isLast;
  final bool isExpanded;
  final bool isActiveNode;
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    // Center of the 36px-wide timeline gutter & top:16 + 11px dot radius.
    const centerX = 18.0;
    const dotCenterY = 27.0;

    // 1. Expanding radar pulse ring around upcoming/active or selected dot.
    if (isActiveNode || isExpanded) {
      final phase = (pulseValue + index * 0.17) % 1.0;
      final haloRadius = 11.0 + phase * 6.5;
      final haloAlpha = (1.0 - phase) * (isExpanded ? 0.42 : 0.32);
      final haloPaint = Paint()
        ..color = dotColor.withValues(alpha: haloAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;
      canvas.drawCircle(
        const Offset(centerX, dotCenterY),
        haloRadius,
        haloPaint,
      );
    }

    // 2. Top incoming connector segment (from top edge to this dot).
    if (!isFirst && progress > 0.05) {
      final topPaint = Paint()
        ..color = dotColor.withValues(alpha: 0.25)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        const Offset(centerX, 0),
        Offset(centerX, (dotCenterY - 13) * progress.clamp(0.0, 1.0)),
        topPaint,
      );
    }

    // 3. Bottom outgoing dashed connector + animated traveling dot pulse.
    if (!isLast && progress > 0.12) {
      const startY = dotCenterY + 13;
      final fullBottom = size.height;
      final currentBottom = startY + (fullBottom - startY) * progress;

      if (currentBottom > startY + 2) {
        final lineGradient = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            dotColor.withValues(alpha: 0.42),
            nextDotColor.withValues(alpha: 0.32),
          ],
        );

        final linePaint = Paint()
          ..shader = lineGradient.createShader(
            Rect.fromLTRB(centerX - 2, startY, centerX + 2, currentBottom),
          )
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round;

        const dashHeight = 6.0;
        const dashGap = 4.5;
        var y = startY;
        while (y < currentBottom) {
          final segEnd = math.min(y + dashHeight, currentBottom);
          canvas.drawLine(
            Offset(centerX, y),
            Offset(centerX, segEnd),
            linePaint,
          );
          y += dashHeight + dashGap;
        }

        // Animated traveling glowing bead moving from dot to next dot.
        if (progress > 0.85) {
          final travelT = (pulseValue + index * 0.23) % 1.0;
          final beadY = startY + (currentBottom - startY) * travelT;
          final beadColor =
              Color.lerp(dotColor, nextDotColor, travelT) ?? dotColor;

          final glowPaint = Paint()
            ..color = beadColor.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
          canvas.drawCircle(Offset(centerX, beadY), 5, glowPaint);

          final corePaint = Paint()..color = beadColor;
          canvas.drawCircle(Offset(centerX, beadY), 2.7, corePaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant AnimatedTimelineRailPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.dotColor != dotColor ||
        oldDelegate.nextDotColor != nextDotColor ||
        oldDelegate.isExpanded != isExpanded ||
        oldDelegate.isActiveNode != isActiveNode;
  }
}
