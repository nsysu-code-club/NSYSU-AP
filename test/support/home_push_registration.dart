import 'package:ap_common/ap_common.dart';
import 'package:ap_common_firebase/ap_common_firebase.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/pages/home_page.dart';
import 'package:nsysu_ap/utils/app_localizations.dart' as campus;
import 'package:package_info_plus/package_info_plus.dart';

class _Preferences extends Fake implements PreferenceUtil {
  bool readCourseCache = false;

  @override
  String getString(String key, String defaultValue) {
    if (key.contains('.course_data_')) readCourseCache = true;
    if (key == Constants.prefLastChangelogVersion) return '2.1.1';
    return defaultValue;
  }

  @override
  String getStringSecurity(String key, String defaultValue) => defaultValue;

  @override
  bool getBool(String key, bool defaultValue) => defaultValue;

  @override
  int getInt(String key, int defaultValue) => defaultValue;
}

Future<void> _backgroundMessage(RemoteMessage message) async {}

void verifyHomeWithPushFailure(TargetPlatform platform) {
  final bool missingService = platform == TargetPlatform.android;
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  testWidgets(
    missingService
        ? 'home and announcements open without Google Play messaging'
        : 'home and announcements open while token registration recovers',
    (WidgetTester tester) async {
      final _Preferences preferences = _Preferences();
      registerApCommonCore(preference: preferences);
      registerApCommonService();
      registerApCommonFlutter(
        ui: ApUiUtil(),
        platform: ApPlatformUtil(),
        media: ApMediaUtil(),
        platformCalendar: ApPlatformCalendarUtil(),
        notification: ApNotificationUtil(),
        appStore: ApAppStoreUtil(),
      );
      await Firebase.initializeApp();
      PackageInfo.setMockInitialValues(
        appName: 'NSYSU',
        packageName: 'com.nsysu.ap',
        version: '2.1.1',
        buildNumber: '20106',
        buildSignature: '',
      );

      int requests = 0;
      const MethodChannel messaging = MethodChannel(
        'plugins.flutter.io/firebase_messaging',
      );
      final TestDefaultBinaryMessenger messenger =
          tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(messaging, (MethodCall call) async {
        switch (call.method) {
          case 'Messaging#startBackgroundIsolate':
            return <String, dynamic>{};
          case 'Messaging#getNotificationSettings':
          case 'Messaging#requestPermission':
            return <String, int>{'authorizationStatus': 1};
          case 'Messaging#getAPNSToken':
            return <String, String>{'token': 'apns'};
          case 'Messaging#getToken':
            requests++;
            if (missingService) {
              throw PlatformException(
                code: 'unknown',
                message: 'MISSING_INSTANCEID_SERVICE',
              );
            }
            if (requests == 1) {
              throw PlatformException(code: 'unavailable');
            }
            return <String, String>{'token': 'recovered'};
          default:
            throw StateError('Unexpected messaging call: ${call.method}');
        }
      });
      messenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
        (_) async => null,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('app_tracking_transparency'),
        (_) async => 3,
      );

      // main() installs the top-level handler before HomePage starts.
      FirebaseMessaging.onBackgroundMessage(_backgroundMessage);
      AnnouncementHelper.instance.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest:
              (RequestOptions request, RequestInterceptorHandler handler) {
                handler.resolve(
                  Response<Map<String, dynamic>>(
                    requestOptions: request,
                    statusCode: 204,
                  ),
                );
              },
        ),
      );
      await tester.pumpWidget(
        TranslationProvider(
          child: campus.TranslationProvider(
            child: ApTheme(
              themeMode: ThemeMode.light,
              preferences: preferences,
              child: MaterialApp(home: HomePage()),
            ),
          ),
        ),
      );
      await tester.pump(Duration.zero);
      await tester.pump(const Duration(milliseconds: 50));
      expect(requests, 1);
      expect(AnnouncementHelper.instance.fcmToken, isNull);
      expect(preferences.readCourseCache, isTrue);
      expect(
        tester.state<HomePageState>(find.byType(HomePage)).state,
        HomeState.empty,
      );
      expect(find.byType(NavigationBar), findsOneWidget);

      await tester.tap(find.byIcon(Icons.post_add));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AnnouncementHomePage), findsOneWidget);
      expect(requests, 1);
      if (missingService) {
        await tester.pump(const Duration(seconds: 45));
        expect(requests, 1);
        expect(AnnouncementHelper.instance.fcmToken, isNull);
      } else {
        await tester.pump(const Duration(seconds: 2));
        expect(requests, 2);
        expect(AnnouncementHelper.instance.fcmToken, 'recovered');
        await messenger.handlePlatformMessage(
          messaging.name,
          messaging.codec.encodeMethodCall(
            const MethodCall('Messaging#onTokenRefresh', 'rotated'),
          ),
          (_) {},
        );
        await tester.pump();
        expect(AnnouncementHelper.instance.fcmToken, 'rotated');
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
    variant: TargetPlatformVariant.only(platform),
  );
}
