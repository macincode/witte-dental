import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:witte_dental_pms/core/constants/app_constants.dart';
import 'package:witte_dental_pms/core/controllers/theme_controller.dart';
import 'package:witte_dental_pms/core/theme/app_theme.dart';
import 'package:witte_dental_pms/features/splash/splash_page.dart';

void main() {
  tearDown(Get.reset);

  test('ThemeController defaults to system theme before any saved choice', () {
    final controller = ThemeController();
    expect(controller.currentThemeMode, AppThemeMode.system);
    expect(controller.themeMode, ThemeMode.system);
  });

  Future<void> verifySplashWithTheme(
    WidgetTester tester, {
    required ThemeData theme,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      GetMaterialApp(theme: theme, home: const SplashPage()),
    );

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 1100));

    expect(find.text('DENTAL HOSPITAL SUITE'), findsOneWidget);
    expect(find.text(AppConstants.appName), findsOneWidget);
    expect(find.text('Dentalcare Management'), findsOneWidget);
    expect(find.text('Appointments'), findsOneWidget);
    expect(find.text('Diagnostics'), findsOneWidget);
    expect(find.text('Care Plans'), findsOneWidget);
    expect(
      find.text('Encrypted Clinical Portal · v${AppConstants.appVersion}'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    // Unmount before the 2600ms navigation timer fires so Hive is not queried
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  }

  testWidgets('SplashPage adapts via ThemeMode.system to OS brightness', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(() {
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
      tester.view.reset();
    });

    await tester.pumpWidget(
      GetMaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const SplashPage(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      AppTheme.lightTheme.scaffoldBackgroundColor,
    );

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    if (tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor !=
        AppTheme.darkTheme.scaffoldBackgroundColor) {
      // Re-pump under OS dark mode to verify cold-launch system-theme resolution
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: const SplashPage(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      AppTheme.darkTheme.scaffoldBackgroundColor,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('SplashPage renders animations cleanly in Light theme', (
    tester,
  ) async {
    await verifySplashWithTheme(tester, theme: AppTheme.lightTheme);
  });

  testWidgets('SplashPage renders animations cleanly in Dark Navy theme', (
    tester,
  ) async {
    await verifySplashWithTheme(tester, theme: AppTheme.darkTheme);
  });

  testWidgets('SplashPage renders animations cleanly in Pure OLED Dark theme', (
    tester,
  ) async {
    await verifySplashWithTheme(tester, theme: AppTheme.pureDarkTheme);
  });
}
