import 'package:ap_common/ap_common.dart';
import 'package:flutter/foundation.dart' show AsyncCallback;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/pages/login/login_page.dart';
import 'package:nsysu_ap/pages/login/search_student_id_page.dart';
import 'package:nsysu_ap/utils/app_localizations.dart' as local;
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/automatic_school_login.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart' show SelcrsHelper;

import 'support/fake_school.dart';

class _Toasts implements UiUtil {
  final List<String> messages = <String>[];
  @override
  void showToast(BuildContext context, String message, {int? gravity}) {
    // The shared toast implementation inserts an entry in this overlay.
    Overlay.of(context);
    messages.add(message);
  }
}

void main() {
  final FakeLoginPreferences prefs = FakeLoginPreferences();
  final _Toasts toasts = _Toasts();
  late SchoolLoginSession session;
  final List<FakeSchool> clients = <FakeSchool>[];
  final List<String> launches = <String>[];
  const MethodChannel url = MethodChannel('plugins.flutter.io/url_launcher');
  final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();
  NavigatorState nav() => navigator.currentState!;

  setUpAll(() {
    registerApCommonService();
    registerApCommonCore(preference: prefs);
    registerApCommonFlutter(
      ui: toasts,
      platform: ApPlatformUtil(),
      media: ApMediaUtil(),
      platformCalendar: ApPlatformCalendarUtil(),
      notification: ApNotificationUtil(),
      appStore: ApAppStoreUtil(),
    );
  });
  Future<bool> launch(MethodCall call) async {
    final Map<Object?, Object?> args = call.arguments as Map<Object?, Object?>;
    launches.add(args['url']! as String);
    return true;
  }

  late Future<Object?> loginResult;
  late WidgetTester t;
  Future<void> settle() => t.pumpAndSettle();
  void loginTest(
    String name,
    bool automatic,
    AsyncCallback run, {
    UserInfo? cached,
  }) {
    testWidgets(name, (WidgetTester tester) async {
      t = tester;
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(430, 932);
      addTearDown(t.view.reset);
      prefs.resetSaved(cached);
      prefs.values[Constants.prefAutoLogin] = automatic;
      prefs.values[Constants.confirmFormUrl] = 'https://school.invalid/?id=%s';
      clients.clear();
      launches.clear();
      toasts.messages.clear();
      session = SchoolLoginSession(prefs, newClient: clients.create);
      addTearDown(session.dispose);
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(url, launch);
      final Widget app = MaterialApp(
        navigatorKey: navigator,
        routes: <String, WidgetBuilder>{
          '/login': (_) => LoginPage(),
          '/next': (_) => const Scaffold(body: Text('Next')),
        },
        home: const AutomaticSchoolLogin(child: Scaffold(body: Text('Home'))),
      );
      await t.pumpWidget(FakeLoginAppState(session).wrap(app));
      await settle();
      loginResult = nav().pushNamed<Object?>('/login');
      await settle();
      await run();
    });
  }

  Future<void> respond([int? code]) {
    if (code == null) {
      clients.single.accept();
    } else {
      clients.last.reject(code);
    }
    return settle();
  }

  Future<void> back([String? result]) {
    nav().pop(result);
    return settle();
  }

  Future<void> tap(Finder target) async {
    await t.tap(target);
    await settle();
  }

  final Finder submitButton = find.byType(ApButton);
  void expectSubmit(Matcher matcher) =>
      expect(t.widget<ApButton>(submitButton).onPressed, matcher);
  Future<void> submit() => tap(submitButton);
  Future<void> coverRoute() {
    nav().pushNamed('/next');
    return settle();
  }

  final Finder field = find.byType(TextField).last;
  String password() => t.widget<TextField>(field).controller!.text;
  const Duration formDelay = Duration(seconds: 2);

  const String formUrl = 'https://school.invalid/?id=B1';
  loginTest(
    'shared 400 revokes preview and shows manual error',
    true,
    () async {
      expect(session.profile, isNotNull);
      await submit();
      expect(clients, hasLength(1));
      await respond(400);
      expect(toasts.messages, <String>[ap.loginFail]);
      expect(session.restoreFailure, isNull);
      expect(session.profile, isNull);
      expect(session.previewAccount, isNull);
      expect(prefs.values[Constants.prefAutoLogin], isFalse);
      expect(prefs.values, isNot(contains(Constants.prefAutoLoginProfile)));
    },
    cached: testProfile('B1'),
  );

  loginTest(
    'identity retries show login failure and keep credentials',
    true,
    () async {
      await submit();
      await respond(SelcrsHelper.identityRetriesExhausted);
      expect(toasts.messages, <String>[ap.loginFail]);
      expect(prefs.values[Constants.prefAutoLogin], isTrue);
    },
  );

  loginTest('retry supersedes shared 401', true, () async {
    await submit();
    expectSubmit(isNull);
    await t.showKeyboard(field);
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pump();
    expect(clients, hasLength(1));
    await respond(401);
    expect(session.needsConfirmation, isFalse);
    expect(toasts.messages, <String>[local.app.pleaseConfirmForm]);
    expectSubmit(isNotNull);
    await submit();
    await t.pump(formDelay);
    expect(launches, isEmpty);
    clients.last.reject(401);
    await t.pump();
    await t.pump(formDelay);
    expect(launches, <String>[formUrl]);
  });

  loginTest(
    'home offers confirmation after the shared login closes',
    true,
    () async {
      await submit();
      expect(clients, hasLength(1));
      await back();
      await respond(401);

      expect(find.text('Home'), findsOneWidget);
      expect(find.text(local.app.pleaseConfirmForm), findsOneWidget);
      expect(launches, isEmpty);
      expect(toasts.messages, isEmpty);

      await t.tap(find.widgetWithText(TextButton, ap.confirm));
      await t.pump();
      await t.pump(formDelay);
      expect(launches, <String>[formUrl]);
    },
  );

  for (final String state in <String>['clean', 'closed', 'edited', 'covered']) {
    loginTest('restore with form $state', true, () async {
      if (state == 'closed') await back();
      if (state == 'edited') await t.enterText(field, 'replacement');
      if (state == 'covered') await coverRoute();
      await respond();
      expect(session.isAuthenticated, isTrue);
      if (state == 'covered') {
        expect(find.text('Next'), findsOneWidget);
        await back();
        expect(find.byType(LoginPage), findsOneWidget);
      } else if (state == 'edited') {
        expect(password(), 'replacement');
        await submit();
        expect(clients, hasLength(2));
        await respond(400);
        expect(toasts.messages, <String>[ap.loginFail]);
      } else {
        expect(prefs.values[Constants.prefAutoLogin], isTrue);
        expect(find.text('Home'), findsOneWidget);
      }
    });
  }
  loginTest(
    'manual login remembers credentials only after success',
    false,
    () async {
      expect(find.byType(TextCheckBox), findsNothing);
      await t.enterText(find.byKey(const Key('username')), 'qa02');
      await t.enterText(field, 'typed replacement');
      expect(prefs.values[Constants.prefAutoLogin], isFalse);
      await submit();
      expect(prefs.values[Constants.prefUsername], 'B1');
      await respond();
      expect(find.text('Home'), findsOneWidget);
      expect(await loginResult, isTrue);
      expect(prefs.values[Constants.prefUsername], 'QA02');
      expect(prefs.values[Constants.prefPassword], 'typed replacement');
      expect(prefs.values[Constants.prefAutoLogin], isTrue);

      await session.logout();
      nav().pushNamed('/login');
      await settle();
      expect(find.text('QA02'), findsOneWidget);
      expect(password(), 'typed replacement');
      expect(await session.restore(), isNull);
      await submit();
      expect(prefs.values[Constants.prefAutoLogin], isFalse);
      clients.last.accept();
      await settle();
      expect(prefs.values[Constants.prefAutoLogin], isTrue);
    },
  );
  loginTest('late login and profile preserve next page', false, () async {
    await submit();
    await t.binding.handlePopRoute();
    await settle();
    await coverRoute();
    await respond();
    expect(find.text('Next'), findsOneWidget);
    clients.single.profileResult.succeed(testProfile('B1'));
    await settle();
    expect(find.text('Next'), findsOneWidget);
  });

  for (final bool beforeResponse in <bool>[true, false]) {
    final String timing = beforeResponse ? 'before 401' : 'during form delay';
    loginTest('covering login $timing prevents navigation', false, () async {
      await submit();
      if (beforeResponse) await coverRoute();
      clients.single.reject(401);
      await t.pump();
      if (!beforeResponse) await coverRoute();
      await t.pump(formDelay);
      expect(toasts.messages, <String>[
        if (!beforeResponse) local.app.pleaseConfirmForm,
      ]);
      expect(launches, isEmpty);
      expect(find.text('Next'), findsOneWidget);
    });
  }
  loginTest('ignore student ID after login closes', false, () async {
    final Route<dynamic> login = ModalRoute.of(
      t.element(find.byType(LoginPage)),
    )!;
    await tap(find.byType(ApFlatButton));
    expect(find.byType(SearchStudentIdPage), findsOneWidget);
    nav().removeRoute(login);
    await settle();
    await back('QA02');
    expect(find.text('Home'), findsOneWidget);
    expect(toasts.messages, isEmpty);
  });
  loginTest('home defers 401 until back', true, () async {
    await respond(401);
    expect(find.byType(LoginPage), findsOneWidget);
    expect(launches, isEmpty);
    await back();
    expect(find.text(local.app.pleaseConfirmForm), findsOneWidget);
    final Finder button = find.widgetWithText(TextButton, ap.confirm);
    final VoidCallback oldAction = t.widget<TextButton>(button).onPressed!;
    await t.tap(button);
    await t.pump();
    expect(t.widget<TextButton>(button).onPressed, isNull);
    await t.pump(formDelay);
    expect(launches, <String>[formUrl]);
    prefs.values[Constants.confirmFormUrl] = ' ';
    await t.pump();
    await t.tap(button);
    await t.pump();
    await t.pump(formDelay);
    final Uri fallback = Uri.parse(launches[1]);
    expect(fallback.host, 'regweb.nsysu.edu.tw');
    expect(fallback.queryParameters['STUID'], 'B1');

    await session.logout();
    await settle();
    expect(find.text(local.app.pleaseConfirmForm), findsNothing);
    oldAction();
    await t.pump(formDelay);
    expect(launches, hasLength(2));
  });
  loginTest('manual login dismisses a pending 401', true, () async {
    await respond(401);
    await t.enterText(field, 'replacement');
    await submit();
    await respond(400);
    await back();
    expect(find.text(local.app.pleaseConfirmForm), findsNothing);
    expect(launches, isEmpty);
  });
}
