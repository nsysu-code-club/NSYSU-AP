import 'package:flutter/material.dart';

/// Handles platform navigation while the localized Navigator is starting up.
class AppPlatformRoutes with WidgetsBindingObserver {
  AppPlatformRoutes(this.routes);

  final Map<String, WidgetBuilder> routes;
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  final List<String> _pending = <String>[];

  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async {
    final Uri uri = routeInformation.uri;
    // WidgetsApp strips the origin, but includes query and fragment in the
    // route name. The app only registers plain paths.
    final String name = uri.path.isEmpty
        ? Navigator.defaultRouteName
        : uri.path;
    if (uri.query.isNotEmpty ||
        uri.fragment.isNotEmpty ||
        !routes.containsKey(name)) {
      return true; // Keep the current page and its back stack.
    }
    if (navigatorKey.currentState != null) return false; // Let WidgetsApp push.
    _pending.add(name);
    return true;
  }

  List<Route<dynamic>> initialRoutes(String launchRoute) {
    final List<Route<dynamic>> stack = Navigator.defaultGenerateInitialRoutes(
      navigatorKey.currentState!,
      routes.containsKey(launchRoute)
          ? launchRoute
          : Navigator.defaultRouteName,
    );
    for (final String name in _pending) {
      stack.add(
        MaterialPageRoute<dynamic>(
          settings: RouteSettings(name: name),
          builder: routes[name]!,
        ),
      );
    }
    _pending.clear();
    return stack;
  }
}
