import 'dart:async';
import 'dart:io';

import 'package:ap_common/ap_common.dart';
import 'package:ap_common_firebase/ap_common_firebase.dart';
import 'package:ap_common_plugin/ap_common_plugin.dart';
import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in_dartio/google_sign_in_dartio.dart';
import 'package:nsysu_ap/app.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/config/sdk_constants.dart';
import 'package:nsysu_ap/firebase_options.dart';
import 'package:nsysu_ap/utils/crawler_bootstrap.dart';
import 'package:nsysu_ap/utils/preference_migrations.dart';
import 'package:package_info_plus/package_info_plus.dart';

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  // WebView title bars run in a separate engine without the app's plugins.
  if (args.isNotEmpty && args.first == 'web_view_title_bar') {
    final int? id = args.length > 1 ? int.tryParse(args[1]) : null;
    final int padding = args.length > 2 ? int.tryParse(args[2]) ?? 0 : 0;
    if (id != null && id >= 0 && padding >= 0) {
      runWebViewTitleBarWidget(args);
    }
    return;
  }

  /// Register all ap_common injection util
  registerOneForAll();

  await (PreferenceUtil.instance as ApPreferenceUtil).init(
    key: Constants.key,
    iv: Constants.iv,
  );

  ApIcon.code = PreferenceUtil.instance.getString(
    Constants.prefIconStyleCode,
    ApIcon.outlined,
  );

  await ApCommonPlugin.configure(appGroupId: 'group.com.nsysu.ap');

  final PackageInfo packageInfo = await PackageInfo.fromPlatform();
  // Ignore the TestFlight suffix when comparing migration versions.
  final String buildNumber = packageInfo.buildNumber;
  final int? currentBuild = int.tryParse(
    !kIsWeb && Platform.isIOS ? buildNumber.split('.').first : buildNumber,
  );
  if (currentBuild == null) {
    throw StateError('App build number must be an integer');
  }
  await migratePreferences(PreferenceUtil.instance, currentBuild: currentBuild);
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  if (FirebaseUtils.isSupportCore || (!kIsWeb && Platform.isWindows)) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  if (kDebugMode) {
    if (FirebaseCrashlyticsUtils.isSupported) {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(false);
    }
    if (FirebasePerformancesUtils.isSupported) {
      await FirebasePerformance.instance.setPerformanceCollectionEnabled(false);
    }
  }
  if (!kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
    GoogleSignInDart.register(
      clientId: SdkConstants.googleSignInDesktopClientId,
    );
  }

  if (!kDebugMode && FirebaseCrashlyticsUtils.isSupported) {
    FlutterError.onError = (FlutterErrorDetails errorDetails) {
      FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
    };
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      FirebaseCrashlytics.instance.recordError(error, stack);
      return true;
    };
  }

  bootstrapCrawler();

  runApp(const MyApp());
}
