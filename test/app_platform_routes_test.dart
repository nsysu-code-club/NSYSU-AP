import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/pages/login/login_page.dart';
import 'package:nsysu_ap/utils/app_platform_routes.dart';
import 'package:nsysu_ap/widgets/locale_initialization_gate.dart';

Future<void> _pushFromPlatform(WidgetTester tester, String location) async {
  const MethodChannel channel = SystemChannels.navigation;
  final ByteData? reply = await tester.binding.defaultBinaryMessenger
      .handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(
          MethodCall('pushRouteInformation', <String, String>{
            'location': location,
          }),
        ),
        (_) {},
      );
  expect(channel.codec.decodeEnvelope(reply!), isTrue);
  await tester.pump();
}

Future<AppPlatformRoutes> _mount(
  WidgetTester tester,
  Future<void> ready, {
  String launchRoute = '/',
}) async {
  tester.platformDispatcher.defaultRouteNameTestValue = launchRoute;
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  final AppPlatformRoutes navigation = AppPlatformRoutes(
    <String, WidgetBuilder>{
      '/': (_) => const Text('Home'),
      '/setting': (_) => const Text('Settings'),
    },
  );
  tester.binding.addObserver(navigation);
  addTearDown(() => tester.binding.removeObserver(navigation));
  await tester.pumpWidget(
    LocaleInitializationGate(
      initialization: ready,
      onRetry: () {},
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: ThemeMode.system,
      builder: (_) => MaterialApp(
        navigatorKey: navigation.navigatorKey,
        routes: navigation.routes,
        onGenerateInitialRoutes: navigation.initialRoutes,
      ),
    ),
  );
  return navigation;
}

void main() {
  testWidgets('unknown cold launch and startup pushes leave just home', (
    WidgetTester tester,
  ) async {
    final Completer<void> ready = Completer<void>();
    final AppPlatformRoutes navigation = await _mount(
      tester,
      ready.future,
      launchRoute: '/missing/deep',
    );
    await _pushFromPlatform(tester, '/other?source=notification');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(navigation.navigatorKey.currentState, isNull);
    ready.complete();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(navigation.navigatorKey.currentState!.canPop(), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('known launch and queued push retain their back order', (
    WidgetTester tester,
  ) async {
    final Completer<void> ready = Completer<void>();
    final AppPlatformRoutes navigation = await _mount(
      tester,
      ready.future,
      launchRoute: '/setting',
    );
    await _pushFromPlatform(tester, '/');
    await _pushFromPlatform(tester, '/login');
    expect(find.text('Settings'), findsNothing);
    ready.complete();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(navigation.navigatorKey.currentState!.canPop(), isFalse);
  });

  testWidgets('foreground unknown links preserve a login form and its result', (
    WidgetTester tester,
  ) async {
    registerOneForAll();
    registerApCommonService();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final AppPlatformRoutes navigation = await _mount(
      tester,
      Future<void>.value(),
    );
    await tester.pumpAndSettle();
    await _pushFromPlatform(tester, 'https://example.org/setting');
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);

    final NavigatorState navigator = navigation.navigatorKey.currentState!;
    final Future<bool?> login = navigator.push(
      MaterialPageRoute<bool>(builder: (_) => LoginPage()),
    );
    await tester.pumpAndSettle();
    final Finder username = find.descendant(
      of: find.byKey(const Key('username')),
      matching: find.byType(EditableText),
    );
    await tester.enterText(username, 'test-student');
    for (final String location in <String>[
      '/login',
      '/setting?x=1',
      '/setting#x',
    ]) {
      await _pushFromPlatform(tester, location);
      expect(
        tester.widget<EditableText>(username).controller.text,
        'test-student',
      );
    }
    navigator.pop(true);
    await tester.pumpAndSettle();
    expect(await login, isTrue);
    expect(find.text('Settings'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(navigator.canPop(), isFalse);
  });
}
