import 'package:ap_common/ap_common.dart' hide TranslationProvider;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/school_login_progress_banner.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart' show SelcrsHelper;

void main() {
  testWidgets('progress passes taps through, failures offer actions', (
    WidgetTester t,
  ) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    int actions = 0;
    int dismissed = 0;
    final GlobalKey<NavigatorState> nav = GlobalKey<NavigatorState>();
    Widget page(String name) => GestureDetector(
      onTap: () => name == 'Home'
          ? nav.currentState!.pushNamed('/next')
          : nav.currentState!.pop(),
      child: Scaffold(body: Text(name)),
    );
    Future<void> show(
      SchoolLoginProgress progress, [
      SchoolLoginFailure? failure,
    ]) {
      final Widget app = MaterialApp(
        navigatorKey: nav,
        home: page('Home'),
        routes: <String, WidgetBuilder>{'/next': (_) => page('Next')},
        builder: (_, Widget? child) => SchoolLoginProgressBanner(
          progress: progress,
          failure: failure,
          onAction: () => actions++,
          onDismiss: () => dismissed++,
          child: child!,
        ),
      );
      return t.pumpWidget(TranslationProvider(child: app));
    }

    Future<void> tapThrough(String label, String destination) async {
      await t.tapAt(t.getCenter(find.text(label)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text(destination), findsOneWidget);
      expect(find.text(label), findsOneWidget);
    }

    await show(SchoolLoginProgress.authenticating);
    await tapThrough(app.signingInPreview, 'Next');
    await show(SchoolLoginProgress.loadingProfile);
    await tapThrough(app.updatingProfilePreview, 'Home');
    await show(SchoolLoginProgress.idle);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    for (final (ApiResult<GeneralResponse>? result, String hint, bool login)
        in <(ApiResult<GeneralResponse>?, String, bool)>[
          (
            const ApiError<GeneralResponse>(
              GeneralResponse(statusCode: 400, message: ''),
            ),
            ap.loginFail,
            true,
          ),
          (
            const ApiError<GeneralResponse>(
              GeneralResponse(
                statusCode: SelcrsHelper.identityRetriesExhausted,
                message: '',
              ),
            ),
            ap.loginFail,
            true,
          ),
          (
            ApiError<GeneralResponse>(GeneralResponse.unknownError()),
            ap.unknownError,
            false,
          ),
          (
            ApiFailure<GeneralResponse>(
              DioException(
                requestOptions: RequestOptions(),
                type: DioExceptionType.connectionError,
              ),
            ),
            ap.noInternet,
            false,
          ),
          (
            ApiFailure<GeneralResponse>(
              DioException(
                requestOptions: RequestOptions(),
                type: DioExceptionType.connectionTimeout,
              ),
            ),
            ap.timeoutMessage,
            false,
          ),
          (null, ap.somethingError, false),
        ]) {
      await show(SchoolLoginProgress.idle, SchoolLoginFailure(result));
      expect(find.text(hint), findsOneWidget);
      await t.tap(find.text(login ? ap.login : ap.retry));
      await t.tap(find.byIcon(Icons.close));
    }
    expect((actions, dismissed), (6, 6));
  });
}
