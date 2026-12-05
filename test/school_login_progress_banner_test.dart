import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/school_login_progress_banner.dart';

void main() {
  testWidgets(
    'login progress lets taps reach the page underneath on both routes',
    (WidgetTester tester) async {
      final ValueNotifier<SchoolLoginProgress> progress =
          ValueNotifier<SchoolLoginProgress>(
            SchoolLoginProgress.authenticating,
          );
      addTearDown(progress.dispose);
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            builder: (BuildContext context, Widget? navigator) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: ValueListenableBuilder<SchoolLoginProgress>(
                valueListenable: progress,
                builder: (_, SchoolLoginProgress value, _) =>
                    SchoolLoginProgressBanner(
                      progress: value,
                      child: navigator!,
                    ),
              ),
            ),
            home: Builder(
              builder: (BuildContext context) => Scaffold(
                body: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => Scaffold(
                        body: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.of(context).pop(),
                          child: const Center(child: Text('Preview')),
                        ),
                      ),
                    ),
                  ),
                  child: const Center(child: Text('Home')),
                ),
              ),
            ),
          ),
        ),
      );
      final Finder signingIn = find.text(app.signingInPreview);
      await tester.tapAt(tester.getCenter(signingIn));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Preview'), findsOneWidget);
      expect(signingIn, findsOneWidget);

      progress.value = SchoolLoginProgress.loadingProfile;
      await tester.pump();
      final Finder updating = find.text(app.updatingProfilePreview);
      expect(signingIn, findsNothing);
      await tester.tapAt(tester.getCenter(updating));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Home'), findsOneWidget);
      expect(updating, findsOneWidget);

      progress.value = SchoolLoginProgress.idle;
      await tester.pumpAndSettle();
      expect(updating, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
