import 'package:flutter/material.dart';

/// Cutout geometry used to spotlight a widget during the interactive app tour.
enum AppTourSpotlightShape { roundedRect, circle }

/// A single role-scoped step rendered by the interactive tour overlay.
class AppTourStep {
  const AppTourStep({
    required this.id,
    required this.badge,
    required this.title,
    required this.description,
    required this.icon,
    this.accentColor,
    this.highlights = const <String>[],
    this.targetKey,
    this.shape = AppTourSpotlightShape.roundedRect,
    this.targetPadding = const EdgeInsets.all(6),
    this.borderRadius = 16,
    this.rectTransform,
    this.onBeforeShow,
  });

  final String id;
  final String badge;
  final String title;
  final String description;
  final IconData icon;
  final Color? accentColor;
  final List<String> highlights;
  final GlobalKey? targetKey;
  final AppTourSpotlightShape shape;
  final EdgeInsets targetPadding;
  final double borderRadius;

  /// Optional sub-rectangle resolver (e.g. targeting a single tab slot inside
  /// a full-width navigation bar) given the resolved target bounds and safe padding.
  final Rect Function(Rect rect, EdgeInsets safePadding)? rectTransform;
  final Future<void> Function()? onBeforeShow;
}
