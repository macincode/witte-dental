import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../features/auth/presentation/controllers/auth_controller.dart';
import '../constants/app_constants.dart';

class AuthMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final authController = Get.find<AuthController>();
    if (!authController.isLoggedIn) {
      return const RouteSettings(name: AppConstants.loginRoute);
    }
    return null;
  }
}

class RoleMiddleware extends GetMiddleware {
  RoleMiddleware({
    this.requiredRole,
    this.allowedRoleIds,
    this.staffCategories,
    this.ownerOnly = false,
  });

  final String? requiredRole;
  final List<int>? allowedRoleIds;
  final List<int>? staffCategories;
  final bool ownerOnly;

  @override
  RouteSettings? redirect(String? route) {
    final authController = Get.find<AuthController>();
    if (!authController.isLoggedIn) {
      return const RouteSettings(name: AppConstants.loginRoute);
    }

    final user = authController.currentUser;
    if (user == null) {
      return const RouteSettings(name: AppConstants.loginRoute);
    }

    if (allowedRoleIds != null && allowedRoleIds!.isNotEmpty) {
      final permitted = authController.hasAccess(
        allowedRoleIds!,
        staffCategories: staffCategories,
        ownerOnly: ownerOnly,
      );
      if (!permitted) {
        return RouteSettings(
          name: authController.getDashboardRouteForCurrentUser(),
        );
      }
      return null;
    }

    if (requiredRole != null) {
      final userRole = authController.getRoleFromRoleId(user.roleId);
      if (userRole != requiredRole) {
        return RouteSettings(
          name: authController.getDashboardRouteForCurrentUser(),
        );
      }
    }
    return null;
  }
}
