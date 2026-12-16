import 'package:flutter/material.dart';

class ThemeAwareAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ThemeAwareAppBar({
    required this.title,
    super.key,
    this.actions,
    this.showThemeToggle = false,
  });
  final String title;
  final List<Widget>? actions;
  final bool showThemeToggle;

  @override
  Widget build(BuildContext context) {
    return AppBar(title: Text(title), actions: [...?actions]);
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
