import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/pages/user_info_page.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';

import 'support/fake_school.dart';

void main() {
  final UserInfo fresh = testProfile('B1');
  late SchoolLoginSession session;
  late FakeSchool school;
  setUpAll(registerApCommonService);
  final Finder retry = find.text(ap.retry);
  final Finder edit = find.byIcon(Icons.edit);
  final Finder spinner = find.byType(CircularProgressIndicator);

  void startSession([UserInfo? cached]) {
    final FakeLoginPreferences prefs = FakeLoginPreferences(cached);
    session = SchoolLoginSession(prefs, newClient: () => school = FakeSchool());
    addTearDown(session.dispose);
    unawaited(session.restore());
  }

  Future<void> showProfile(WidgetTester t, String account) async {
    final Widget page = MaterialApp(home: UserInfoPage(account: account));
    await t.pumpWidget(FakeLoginAppState(session).wrap(page));
  }

  testWidgets('only current user can retry', (WidgetTester t) async {
    startSession();
    final FakeSchool original = school;
    school.accept();
    await showProfile(t, 'B2');
    expect(find.text(ap.notLogin), findsOneWidget);
    expect(retry, findsNothing);

    await showProfile(t, 'B1');
    expect(spinner, findsOneWidget);
    expect(retry, findsNothing);
    school.profileResult.fail();
    await t.pump();
    expect(find.text(ap.noData), findsOneWidget);
    school.nextProfile = Reply<UserInfo>();
    await t.tap(retry);
    await t.tap(retry);
    await t.pump();
    expect(school.profileCalls, 2);
    expect(spinner, findsOneWidget);

    school.nextProfile!.succeed(fresh);
    await t.pumpAndSettle();
    expect(find.text('Updated'), findsOneWidget);
    expect(retry, findsNothing);
    expect(school, same(original));
  });

  testWidgets('cached profile is read-only', (WidgetTester t) async {
    startSession(fresh.copyWith(name: 'Cached'));
    await showProfile(t, 'B1');
    expect(find.text('Cached'), findsOneWidget);
    expect(find.text(ap.offlineMode), findsNothing);
    expect(edit, findsNothing);
    await t.tap(find.byIcon(Icons.refresh_rounded));
    expect(school.profileCalls, 0);
    school.accept();
    await t.pump();
    expect(edit, findsNothing);
    school.profileResult.succeed(fresh);
    await t.pump();
    expect(find.text('Updated'), findsOneWidget);
    expect(edit, findsOneWidget);
    await t.tap(edit);
    await t.pumpAndSettle();
    unawaited(session.restore());
    school.accept();
    school.profileResult.succeed(fresh);
    await t.pump();
    expect(session.hasLiveProfile, isTrue);
    await t.tap(find.text(ap.confirm));
    await t.pumpAndSettle();
    expect(school.emailCalls, 0);
    await session.logout();
    await t.pump();
    expect(find.text('Updated'), findsNothing);
    expect(edit, findsNothing);
  });
}
