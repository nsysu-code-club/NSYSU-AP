import 'dart:async';
import 'dart:io';

import 'package:ap_common/ap_common.dart';
import 'package:ap_common_firebase/ap_common_firebase.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/app.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/pages/home_page.dart';
import 'package:nsysu_ap/pages/login/login_page.dart';
import 'package:nsysu_ap/pages/login/search_student_id_page.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';
import 'package:nsysu_ap/utils/app_localizations.dart' as local;
import 'package:nsysu_ap/utils/enroll_certificate/enrollment_certificate_session.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _Preferences extends Fake implements PreferenceUtil {
  final Map<String, Object> values = <String, Object>{};
  String? rejectedCourseKey;
  bool rejectSnapshotRemoval = false;
  Completer<void>? snapshotRemovalGate;
  final List<String> removals = <String>[];
  @override
  Set<String> getKeys() => values.keys.toSet();
  @override
  Future<void> setString(String key, String value) async => values[key] = value;
  @override
  bool getBool(String key, bool fallback) => values[key] as bool? ?? fallback;
  @override
  String getString(String key, String fallback) =>
      values[key] as String? ?? fallback;
  @override
  String getStringSecurity(String key, String fallback) =>
      getString(key, fallback);
  @override
  Future<void> setBool(String key, bool value) async => values[key] = value;
  @override
  Future<bool> remove(String key) async {
    removals.add(key);
    if (key == Constants.prefAutoLoginProfile) {
      await snapshotRemovalGate?.future;
      if (rejectSnapshotRemoval) throw StateError('synthetic cleanup failure');
    }
    if (key == rejectedCourseKey) {
      throw StateError('synthetic timetable removal failure');
    }
    values.remove(key);
    return true;
  }
}

class _School extends Fake implements SelcrsHelper {
  final Completer<ApiResult<GeneralResponse>> result =
      Completer<ApiResult<GeneralResponse>>();
  @override
  Future<ApiResult<GeneralResponse>> login({
    required String username,
    required String password,
    int errorCount = 0,
  }) => result.future;

  void reject(int code) => result.complete(
    ApiError<GeneralResponse>(GeneralResponse(statusCode: code, message: '')),
  );
}

class _AppState extends Fake implements MyAppState {
  _AppState(this.loginSession);
  @override
  final SchoolLoginSession loginSession;
  @override
  bool get isLogin => loginSession.isAuthenticated;
  @override
  UserInfo? get userInfo => loginSession.profile;
  @override
  Future<void> getUserInfo() => loginSession.refreshProfile();
  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) =>
      'TestAppState';
}

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  int certificateLookups = 0;
  @override
  Future<String?> getApplicationSupportPath() async {
    certificateLookups++;
    return path;
  }
}

class _Store extends Fake implements AppStoreUtil {
  @override
  Future<GeneralPermissionStatus> get trackingAuthorizationStatus async =>
      GeneralPermissionStatus.notSupported;
}

class _Messaging extends FirebaseMessagingPlatform {
  @override
  FirebaseMessagingPlatform delegateFor({required FirebaseApp app}) => this;
  @override
  FirebaseMessagingPlatform setInitialValues({bool? isAutoInitEnabled}) => this;
  @override
  Future<bool> isSupported() async => false;
}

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
  final _Preferences preferences = _Preferences();
  final _Toasts toasts = _Toasts();
  late SchoolLoginSession session;
  final List<_School> clients = <_School>[];
  final List<String> launches = <String>[];
  const MethodChannel launcher = MethodChannel(
    'plugins.flutter.io/url_launcher',
  );
  final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();

  setUpAll(() {
    registerApCommonService();
    registerApCommonCore(preference: preferences);
    registerApCommonFlutter(
      ui: toasts,
      platform: ApPlatformUtil(),
      media: ApMediaUtil(),
      platformCalendar: ApPlatformCalendarUtil(),
      notification: ApNotificationUtil(),
      appStore: _Store(),
    );
  });

  void prepareSession(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 932);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    preferences.values
      ..clear()
      ..addAll(<String, Object>{
        Constants.prefUsername: 'QA01',
        Constants.prefPassword: 'synthetic',
        Constants.confirmFormUrl: 'https://school.invalid/?id=%s',
      });
    preferences.removals.clear();
    preferences.rejectSnapshotRemoval = false;
    preferences.snapshotRemovalGate = null;
    clients.clear();
    launches.clear();
    toasts.messages.clear();
    session = SchoolLoginSession(
      preferences,
      adoptLegacyCourses: (_) async {},
      newClient: () {
        final _School school = _School();
        clients.add(school);
        return school;
      },
    );
    addTearDown(session.dispose);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(launcher, (
      MethodCall call,
    ) async {
      launches.add((call.arguments as Map<dynamic, dynamic>)['url'] as String);
      return true;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        launcher,
        null,
      ),
    );
  }

  Future<void> showLogin(WidgetTester tester, {bool automatic = false}) async {
    prepareSession(tester);
    preferences.values[Constants.prefAutoLogin] = automatic;
    await tester.pumpWidget(
      ShareDataWidget(
        data: _AppState(session),
        child: TranslationProvider(
          child: local.TranslationProvider(
            child: MaterialApp(
              navigatorKey: navigator,
              home: const Scaffold(body: Text('Home')),
              routes: <String, WidgetBuilder>{'/login': (_) => LoginPage()},
            ),
          ),
        ),
      ),
    );
    navigator.currentState!.pushNamed('/login');
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(find.byType(ApButton));
    await tester.pump();
  }

  testWidgets('pending login locks preferences and 400 restores them', (
    WidgetTester tester,
  ) async {
    await showLogin(tester);
    await submit(tester);
    final Finder boxes = find.byType(TextCheckBox);
    for (final TextCheckBox box in tester.widgetList<TextCheckBox>(boxes)) {
      expect(box.onChanged, isNull);
    }
    await tester.tap(boxes.first);
    await tester.tap(boxes.last);
    clients.single.reject(400);
    await tester.pump();
    expect(toasts.messages, <String>[ap.loginFail]);
    for (final TextCheckBox box in tester.widgetList<TextCheckBox>(boxes)) {
      expect(box.onChanged, isNotNull);
    }
    expect(tester.widget<TextCheckBox>(boxes.first).value, isFalse);
    expect(tester.widget<TextCheckBox>(boxes.last).value, isTrue);
  });

  testWidgets('reopening the form preserves pending cleanup and its retry', (
    WidgetTester tester,
  ) async {
    await showLogin(tester, automatic: true);
    preferences.values[Constants.prefAutoLoginProfile] = 'cached fixture';
    preferences.rejectSnapshotRemoval = true;
    final Completer<void> gate = Completer<void>();
    preferences.snapshotRemovalGate = gate;
    final Finder boxes = find.byType(TextCheckBox);
    await tester.tap(boxes.last);
    await tester.pump();
    expect(tester.widget<ApButton>(find.byType(ApButton)).onPressed, isNull);
    expect(tester.widget<TextCheckBox>(boxes.first).onChanged, isNull);
    expect(tester.widget<TextCheckBox>(boxes.last).value, isTrue);
    await tester.showKeyboard(find.byKey(const Key('password')));
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(clients, isEmpty);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    navigator.currentState!.pushNamed('/login');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text(ap.retry), findsNothing);
    expect(tester.widget<ApButton>(find.byType(ApButton)).onPressed, isNull);
    expect(
      preferences.removals.where(
        (String key) => key == Constants.prefAutoLoginProfile,
      ),
      hasLength(1),
    );
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text(ap.retry), findsOneWidget);
    expect(preferences.values, contains(Constants.prefAutoLoginProfile));
    expect(session.autoLoginRevoked, isTrue);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    navigator.currentState!.pushNamed('/login');
    await tester.pumpAndSettle();
    expect(find.text(ap.retry), findsOneWidget);
    expect(tester.widget<ApButton>(find.byType(ApButton)).onPressed, isNull);
    expect(tester.widget<TextCheckBox>(boxes.first).value, isFalse);
    preferences.rejectSnapshotRemoval = false;
    await tester.tap(find.text(ap.retry));
    await tester.pumpAndSettle();
    expect(session.pendingPreferenceChange, isNull);
    expect(find.text(ap.retry), findsNothing);
    expect(tester.widget<TextCheckBox>(boxes.last).value, isFalse);
    expect(tester.widget<ApButton>(find.byType(ApButton)).onPressed, isNotNull);
    expect(preferences.values, isNot(contains(Constants.prefAutoLoginProfile)));
    expect(preferences.values, isNot(contains(Constants.prefPassword)));
    expect(clients, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('forget clears a prefill immediately even if storage fails', (
    WidgetTester tester,
  ) async {
    await showLogin(tester);
    final Finder field = find.byType(TextField).last;
    String password() => tester.widget<TextField>(field).controller!.text;
    expect(password(), 'synthetic');
    final Completer<void> gate = Completer<void>();
    preferences.snapshotRemovalGate = gate;
    preferences.rejectSnapshotRemoval = true;
    await tester.tap(find.byType(TextCheckBox).last);
    expect(password(), isEmpty);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text(ap.retry), findsOneWidget);
    expect(password(), isEmpty);
    await tester.enterText(field, 'new password');
    preferences.rejectSnapshotRemoval = false;
    await tester.tap(find.text(ap.retry));
    await tester.pumpAndSettle();
    expect(password(), 'new password');
    expect(preferences.values, isNot(contains(Constants.prefPassword)));
  });

  testWidgets('forget preserves a password typed over a prefill', (
    WidgetTester tester,
  ) async {
    await showLogin(tester);
    final Finder field = find.byType(TextField).last;
    await tester.enterText(field, 'typed replacement');
    await tester.tap(find.byType(TextCheckBox).last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(field).controller!.text,
      'typed replacement',
    );
    expect(preferences.values, isNot(contains(Constants.prefPassword)));
  });

  testWidgets(
    'a login storage error stays on the form and allows resubmitting',
    (WidgetTester tester) async {
      await showLogin(tester);
      preferences.rejectSnapshotRemoval = true;
      await submit(tester);
      expect(find.byType(LoginPage), findsOneWidget);
      expect(toasts.messages, <String>[ap.somethingError]);
      expect(
        tester.widget<ApButton>(find.byType(ApButton)).onPressed,
        isNotNull,
      );
      preferences.rejectSnapshotRemoval = false;
      await submit(tester);
      clients.last.reject(400);
      await tester.pumpAndSettle();
      expect(toasts.messages, <String>[ap.somethingError, ap.loginFail]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a covered login route cannot publish errors or navigate', (
    WidgetTester tester,
  ) async {
    await showLogin(tester);
    await submit(tester);
    navigator.currentState!.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Next')),
      ),
    );
    await tester.pumpAndSettle();
    clients.single.reject(401);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(toasts.messages, isEmpty);
    expect(launches, isEmpty);
    expect(find.text('Next'), findsOneWidget);
  });

  testWidgets('only the current 401 can launch a delayed confirmation form', (
    WidgetTester tester,
  ) async {
    await showLogin(tester);
    await submit(tester);
    clients.single.reject(401);
    await tester.pump();
    expect(toasts.messages, <String>[local.app.pleaseConfirmForm]);
    await submit(tester);
    expect(clients, hasLength(2));
    await tester.pump(const Duration(seconds: 2));
    expect(launches, isEmpty);
    clients.last.reject(401);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(launches, <String>['https://school.invalid/?id=QA01']);
  });

  testWidgets('covering the 401 page during the delay cancels navigation', (
    WidgetTester tester,
  ) async {
    await showLogin(tester);
    await submit(tester);
    clients.single.reject(401);
    await tester.pump();
    expect(toasts.messages, <String>[local.app.pleaseConfirmForm]);
    navigator.currentState!.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Next')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(launches, isEmpty);
    expect(find.text('Next'), findsOneWidget);
  });

  testWidgets('a returned student ID is ignored if login was removed', (
    WidgetTester tester,
  ) async {
    await showLogin(tester);
    final Route<dynamic> login = ModalRoute.of(
      tester.element(find.byType(LoginPage)),
    )!;
    await tester.tap(find.byType(ApFlatButton));
    await tester.pumpAndSettle();
    expect(find.byType(SearchStudentIdPage), findsOneWidget);
    navigator.currentState!.removeRoute(login);
    await tester.pumpAndSettle();
    navigator.currentState!.pop('QA02');
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(toasts.messages, isEmpty);
    expect(tester.takeException(), isNull);
  });

  Future<List<String>> configureHome(WidgetTester tester) async {
    const MethodChannel widgetChannel = MethodChannel('ap_common_plugin');
    final List<String> widgetCalls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      widgetChannel,
      (MethodCall call) async {
        widgetCalls.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        widgetChannel,
        null,
      ),
    );

    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    FirebaseMessagingPlatform.instance = _Messaging();
    PackageInfo.setMockInitialValues(
      appName: 'Test',
      packageName: 'test',
      version: '1',
      buildNumber: '1',
      buildSignature: '',
    );
    final InterceptorsWrapper announcements = InterceptorsWrapper(
      onRequest: (RequestOptions options, RequestInterceptorHandler handler) {
        handler.resolve(
          Response<Map<String, dynamic>>(
            requestOptions: options,
            statusCode: 204,
          ),
        );
      },
    );
    AnnouncementHelper.instance.dio.interceptors.add(announcements);
    addTearDown(
      () => AnnouncementHelper.instance.dio.interceptors.remove(announcements),
    );
    preferences.values[Constants.prefLastChangelogVersion] = '1';
    return widgetCalls;
  }

  Future<void> pumpHome(WidgetTester tester) async {
    final _AppState state = _AppState(session);
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: session,
        builder: (_, _) => ShareDataWidget(
          data: state,
          child: TranslationProvider(
            child: local.TranslationProvider(
              child: ApTheme(
                preferences: preferences,
                themeMode: ThemeMode.light,
                child: MaterialApp(navigatorKey: navigator, home: HomePage()),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> receiveAutomatic401WhileCovered(WidgetTester tester) async {
    prepareSession(tester);
    preferences.values[Constants.prefAutoLogin] = true;
    await configureHome(tester);
    // Simulate a successful Remote Config refresh without a form URL.
    const String host =
        'dev.flutter.pigeon.firebase_remote_config_platform_interface.'
        'FirebaseRemoteConfigHostApi';
    final Map<String, Object?> replies = <String, Object?>{
      'fetch': null,
      'getProperties': <String, Object>{
        'fetchTimeout': 60,
        'minimumFetchInterval': 0,
        'lastFetchTime': 0,
        'lastFetchStatus': 'success',
      },
      'activate': true,
      'getAll': <String, Object>{},
    };
    for (final MapEntry<String, Object?> reply in replies.entries) {
      final BasicMessageChannel<Object?> channel = BasicMessageChannel<Object?>(
        '$host.${reply.key}',
        const StandardMessageCodec(),
      );
      tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            channel,
            (_) async => <Object?>[reply.value],
          );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(channel, null),
      );
    }
    await pumpHome(tester);
    navigator.currentState!.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Public page')),
      ),
    );
    await tester.pumpAndSettle();
    clients.single.reject(401);
    await tester.pumpAndSettle();
    expect(find.text('Public page'), findsOneWidget);
    expect(find.text(local.app.pleaseConfirmForm), findsNothing);
    expect(launches, isEmpty);
  }

  testWidgets('a covered automatic 401 offers confirmation when home returns', (
    WidgetTester tester,
  ) async {
    await receiveAutomatic401WhileCovered(tester);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text(local.app.pleaseConfirmForm), findsOneWidget);
    expect(find.widgetWithText(SnackBarAction, ap.login), findsNothing);
    final Finder button = find.widgetWithText(TextButton, ap.confirm);
    final VoidCallback oldAction = tester.widget<TextButton>(button).onPressed!;
    await tester.tap(button);
    await tester.pump();
    expect(tester.widget<TextButton>(button).onPressed, isNull);
    await tester.pump(const Duration(seconds: 2));
    expect(launches, <String>['https://school.invalid/?id=QA01']);
    preferences.values[Constants.confirmFormUrl] = ' ';
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    final Uri fallback = Uri.parse(launches[1]);
    expect(fallback.host, 'regweb.nsysu.edu.tw');
    expect(fallback.queryParameters['STUID'], 'QA01');

    await session.logout();
    await tester.pumpAndSettle();
    expect(find.text(local.app.pleaseConfirmForm), findsNothing);
    oldAction();
    await tester.pump(const Duration(seconds: 2));
    expect(launches, hasLength(2));
  });

  testWidgets(
    'home discards a covered automatic 401 after a newer sign-in attempt',
    (WidgetTester tester) async {
      await receiveAutomatic401WhileCovered(tester);
      final Future<ApiResult<GeneralResponse>?> pending = session.login(
        username: 'QA01',
        password: 'replacement',
        autoLogin: false,
        rememberPassword: false,
      );
      clients.last.reject(400);
      await pending;
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text(local.app.pleaseConfirmForm), findsNothing);
      expect(launches, isEmpty);
    },
  );
  Future<void> exerciseLogout(
    WidgetTester tester, {
    bool switchAccounts = false,
  }) async {
    prepareSession(tester);
    final Directory temp = Directory.systemTemp.createTempSync(
      'logout-review-',
    );
    addTearDown(() => temp.deleteSync(recursive: true));
    final _Paths paths = _Paths(temp.path);
    final PathProviderPlatform previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = paths;
    addTearDown(() => PathProviderPlatform.instance = previousPaths);
    final List<String> widgetCalls = await configureHome(tester);
    final Future<ApiResult<GeneralResponse>?> login = session.login(
      username: 'QA01',
      password: 'synthetic',
      autoLogin: false,
      rememberPassword: false,
    );
    clients.single.result.complete(
      ApiSuccess<GeneralResponse>(GeneralResponse.success()),
    );
    await login;
    final String aTag = AccountCourseCache.tag(
      'QA01',
      AccountCourseCache.currentSemester,
    );
    final String aKey = '${ApConstants.packageName}.course_data_$aTag';
    preferences.rejectedCourseKey = aKey;
    addTearDown(() => preferences.rejectedCourseKey = null);
    await pumpHome(tester);
    // A settled current-semester write reaches the already-mounted home page.
    final HomePageState home = tester.state<HomePageState>(
      find.byType(HomePage),
    );
    expect(home.courseData, isNull);
    const CourseData timetable = CourseData(
      courses: <Course>[],
      timeCodes: <TimeCode>[],
    );
    await AccountCourseCache.save(
      account: session.account,
      semester: AccountCourseCache.currentSemester,
      official: timetable,
      displayed: timetable,
      isCurrent: () => true,
    );
    await tester.pump();
    expect(home.courseData, isNotNull);

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    final Finder logout = find.text(ap.logout);
    await tester.ensureVisible(logout);
    final Completer<void> enrolled = Completer<void>();
    final EnrollmentCertificateSession enrollment =
        EnrollmentCertificateSession(onCancel: () => enrolled.future);
    await tester.tap(logout);
    await tester.pumpAndSettle();
    expect(session.isAuthenticated, isFalse);
    expect(enrollment.isCancelled, isTrue);
    expect(preferences.removals, contains(aKey));
    expect(paths.certificateLookups, 0);
    expect(find.text(ap.logout), findsNothing);
    expect(find.widgetWithText(SnackBarAction, ap.login), findsOneWidget);

    Future<void> signInB({required bool succeeds}) async {
      final Future<ApiResult<GeneralResponse>?> login = session.login(
        username: 'QA02',
        password: 'synthetic',
        autoLogin: false,
        rememberPassword: false,
      );
      if (succeeds) {
        clients.last.result.complete(
          ApiSuccess<GeneralResponse>(GeneralResponse.success()),
        );
      } else {
        clients.last.reject(400);
      }
      await login;
      await tester.pumpAndSettle();
    }

    if (switchAccounts) await signInB(succeeds: false);
    enrolled.complete();
    await tester.pump();
    Future<void> waitForCleanup(bool failed) async {
      for (int i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump();
        if ((find.text(local.app.logoutCleanupFailed).evaluate().isNotEmpty) ==
            failed) {
          return;
        }
      }
      fail('Logout cleanup did not reach its expected UI');
    }

    await waitForCleanup(true);
    expect(paths.certificateLookups, 1);
    final Finder retry = find.widgetWithText(TextButton, ap.retry);
    final VoidCallback staleRetry = tester.widget<TextButton>(retry).onPressed!;
    preferences.rejectedCourseKey = null;
    if (switchAccounts) {
      await signInB(succeeds: true);
      await AccountCourseCache.save(
        account: 'QA02',
        semester: AccountCourseCache.currentSemester,
        official: timetable,
        displayed: timetable,
        isCurrent: () => true,
      );
      await tester.pumpAndSettle();
      expect(retry, findsOneWidget);
    }
    final int callsBeforeRetry = widgetCalls.length;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    await waitForCleanup(false);
    expect(preferences.values.containsKey(aKey), isFalse);
    if (switchAccounts) {
      expect(AccountCourseCache.loadCurrent('QA02'), timetable);
      expect(widgetCalls.length, callsBeforeRetry);
    } else {
      await signInB(succeeds: true);
    }
    staleRetry();
    expect(session.account, 'QA02');
    expect(session.isAuthenticated, isTrue);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets(
    'failed timetable cleanup closes the drawer and can be retried',
    exerciseLogout,
  );
  testWidgets(
    'A cleanup remains retryable after B fails then signs in',
    (WidgetTester tester) => exerciseLogout(tester, switchAccounts: true),
  );
}
