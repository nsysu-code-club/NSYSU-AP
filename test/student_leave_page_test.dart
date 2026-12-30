import 'dart:async';

import 'package:ap_common/ap_common.dart'
    hide AppLocale, AppLocaleUtils, LocaleSettings, TranslationProvider;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/l10n/strings.g.dart';
import 'package:nsysu_ap/pages/student_leave_page.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    registerApCommonService(analytics: _FakeAnalyticsUtil());
    await LocaleSettings.setLocale(AppLocale.en);
  });

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.zhHantTw);
  });

  testWidgets('new leave form is clear and fits a phone viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.showPage(
      StudentLeaveAddPage(initialConstraints: _testConstraints()),
    );

    expect(find.text(app.studentLeaveRequestDetails), findsOneWidget);
    expect(find.text(app.studentLeavePeriod), findsOneWidget);
    expect(find.text(app.studentLeaveReason), findsOneWidget);
    expect(find.text(app.studentLeaveSubmit), findsOneWidget);

    final double fieldLeft = tester.getTopLeft(find.byType(TextFormField)).dx;
    expect(fieldLeft, 16);
    for (final IconData icon in <IconData>[
      Icons.description_outlined,
      Icons.date_range_outlined,
      Icons.edit_note_outlined,
      Icons.attach_file,
    ]) {
      expect(tester.getTopLeft(find.byIcon(icon)).dx, fieldLeft);
    }

    final TextField reasonField = tester.widget<TextField>(
      find.byType(TextField),
    );
    expect(reasonField.controller?.text, isEmpty);
    expect(reasonField.maxLength, 100);
    expect(find.textContaining('PDF'), findsOneWidget);
    expect(find.textContaining('1.5 MB'), findsOneWidget);
  });

  testWidgets('end time picker excludes times before the selected start', (
    WidgetTester tester,
  ) async {
    LocaleSettings.setLocaleSync(AppLocale.en);
    await tester.showPage(
      StudentLeaveAddPage(initialConstraints: _testConstraints()),
    );
    await tester.tap(find.text('09:30'));
    await tester.pumpAndSettle();
    final BuildContext context = tester.element(find.byType(DatePickerDialog));
    await tester.tap(
      find.text(MaterialLocalizations.of(context).okButtonLabel),
    );
    await tester.pumpAndSettle();
    expect(find.text('07:30'), findsNothing);
    await tester.ensureVisible(find.text('12:00'));
    await tester.tap(find.text('12:00'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('12:00'), findsOneWidget);
    expect(find.text('09:30'), findsNothing);
  });

  testWidgets('initial start skips a day with no valid end time', (
    WidgetTester tester,
  ) async {
    final DateTime today = DateUtils.dateOnly(DateTime.now());
    final DateTime yesterday = today.subtract(const Duration(days: 1));
    await tester.showPage(
      StudentLeaveAddPage(
        initialConstraints: _testConstraints(
          first: yesterday,
          last: today,
          starts: const <String>['23:00'],
          ends: const <String>['22:00'],
        ),
      ),
    );

    final BuildContext context = tester.element(
      find.byType(StudentLeaveAddPage),
    );
    final String expectedDate = MaterialLocalizations.of(
      context,
    ).formatMediumDate(yesterday);
    expect(find.text(expectedDate), findsOneWidget);
    expect(find.text('23:00'), findsOneWidget);
    expect(find.text('22:00'), findsOneWidget);
  });

  testWidgets('leave semester selector updates the selected semester', (
    WidgetTester tester,
  ) async {
    final _LeaveHelper helper = await tester.loadRecords();
    helper.completeNextRecords();
    await tester.pumpAndSettle();
    final StudentLeaveSemester selected = await tester.changeSemester();
    expect(helper.requestedSemesters.last, selected);
    helper.completeNextRecords();
    await tester.pumpAndSettle();
    expect(find.text(_semesterLabel(selected)), findsOneWidget);
  });

  testWidgets('record refresh is disabled while one load is in progress', (
    WidgetTester tester,
  ) async {
    final _LeaveHelper helper = await tester.loadRecords();

    expect(helper.recordRequestCount, 1);
    final Finder refreshButtonFinder = find.ancestor(
      of: find.byIcon(Icons.refresh),
      matching: find.byType(IconButton),
    );
    IconButton refreshButton = tester.widget<IconButton>(refreshButtonFinder);
    expect(refreshButton.onPressed, isNull);

    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump();
    expect(helper.recordRequestCount, 1);

    helper.completeNextRecords(_record('SL1130001'));

    await tester.pumpAndSettle();

    final Finder period = find.descendant(
      of: find.byType(InfoRow),
      matching: find.byType(Row),
    );
    expect(
      tester.getTopLeft(period).dx,
      tester.getTopLeft(find.text(app.studentLeaveReviewProgress)).dx,
    );

    refreshButton = tester.widget<IconButton>(refreshButtonFinder);
    expect(refreshButton.onPressed, isNotNull);
    expect(helper.recordRequestCount, 1);
  });

  testWidgets('an uncertain deletion refreshes the list without retrying', (
    WidgetTester tester,
  ) async {
    final _LeaveHelper helper = await tester.loadRecords();

    helper.completeNextRecords(_record('SL1130001', pending: true));

    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byIcon(Icons.delete_outline));
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.finishTransition();
    await tester.tap(find.text(app.optionComfirm));
    await tester.finishTransition();

    expect(helper.deleteRequestCount, 1);
    expect(helper.recordRequestCount, 2);
    expect(find.text(app.studentLeaveDeleteUnknownResult), findsOneWidget);
    expect(find.text(app.studentLeaveDeleteFailed), findsNothing);

    helper.completeNextRecords();
    await tester.pumpAndSettle();
    expect(find.text(app.studentLeaveEmpty), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    expect(helper.deleteRequestCount, 1);
  });

  testWidgets('semester changes during a load fetch only the latest semester', (
    WidgetTester tester,
  ) async {
    final List<StudentLeaveSemester> options = StudentLeaveSemester.recent();
    final _LeaveHelper helper = await tester.loadRecords();

    expect(helper.requestedSemesters, <StudentLeaveSemester>[options.first]);

    await tester.changeSemester();
    expect(helper.recordRequestCount, 1);
    helper.completeNextRecords(_record('SL-old'));

    await tester.pump();

    expect(helper.requestedSemesters, <StudentLeaveSemester>[
      options.first,
      options[1],
    ]);

    helper.completeNextRecords(_record('SL-new', semester: '2'));

    await tester.pumpAndSettle();

    expect(find.text('SL-old'), findsNothing);
    expect(find.text('SL-new'), findsOneWidget);
  });

  testWidgets('preview page presents structured fields and final action', (
    WidgetTester tester,
  ) async {
    const List<String> notices = <String>[
      '請同學注意以下說明：',
      '(1)不需課程請假期間：依校務系統顯示為準。',
      '(2)請同學檢查請假單內容是否正確，如有錯誤請回上一頁修改。',
    ];
    await tester.showPage(
      StudentLeaveResultPage(
        previewResult: _preview(
          const <String, String>{
            '假別': '事假',
            '請假時間': '2026-07-14 09:00 - 12:00',
          },
          messages: const <String>['請確認假單資料'],
          notices: notices,
        ),
      ),
    );

    expect(find.text(app.studentLeaveFinalCheck), findsOneWidget);
    expect(find.text(app.studentLeaveNoticeTitle), findsOneWidget);
    for (final String notice in notices) {
      expect(find.text(notice), findsOneWidget);
    }
    expect(find.text('請確認假單資料'), findsNothing);

    await tester.tap(find.text(app.studentLeaveNoticeTitle));
    await tester.pumpAndSettle();

    expect(find.text('假單資料'), findsOneWidget);
    expect(find.text('事假'), findsOneWidget);
    expect(find.text(app.studentLeaveFinalSubmit), findsOneWidget);

    await tester.tap(find.text(app.studentLeaveFinalSubmit));
    await tester.pumpAndSettle();

    expect(find.text(app.studentLeaveSubmitConfirmTitle), findsOneWidget);
    expect(find.text(app.studentLeaveSubmitConfirmContent), findsOneWidget);
    await tester.tap(find.text(app.optionCancel));
    await tester.pumpAndSettle();

    expect(find.text(app.studentLeaveFinalSubmit), findsOneWidget);
  });

  for (final bool rejected in <bool>[true, false]) {
    testWidgets(
      rejected
          ? 'rejection replaces the preview and removes the consumed action'
          : 'unknown submission returns for a refresh without retrying',
      (WidgetTester tester) async {
        final _LeaveHelper helper = _LeaveHelper();
        const String reason = '假單送出失敗，請假時間重疊';
        helper.submitResult = _result(rejected ? reason : null);
        final StudentLeavePreviewResult preview = _preview(
          const <String, String>{},
        );

        await tester.pumpWidget(
          _testApp(const Scaffold(body: Text('records'))),
        );
        final Future<bool?> refresh =
            Navigator.of(tester.element(find.text('records'))).push<bool>(
              MaterialPageRoute<bool>(
                builder: (_) => StudentLeaveResultPage(
                  previewResult: preview,
                  helper: helper,
                ),
              ),
            );
        await tester.pumpAndSettle();
        await tester.tap(find.text(app.studentLeaveFinalSubmit));
        await tester.pumpAndSettle();
        await tester.tap(find.text(app.optionComfirm));
        await tester.pumpAndSettle();

        expect(helper.confirmRequestCount, 1);
        expect(find.text(app.studentLeaveFinalSubmit), findsNothing);
        expect(find.text('preview'), findsNothing);
        if (rejected) {
          expect(find.text(app.studentLeaveSubmitFailedTitle), findsOneWidget);
          expect(find.text(reason), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(await refresh, isNull);
        } else {
          expect(find.text('records'), findsOneWidget);
          expect(
            find.text(app.studentLeaveSubmitUnknownResult),
            findsOneWidget,
          );
          expect(await refresh, isTrue);
        }
      },
    );
  }

  for (final bool success in <bool>[true, false]) {
    testWidgets(
      success
          ? 'submitted result keeps the server response message'
          : 'failed submitted result does not use the success header',
      (WidgetTester tester) async {
        final String message = success ? '假單新增成功' : '假單送出失敗，請稍後再試';
        await tester.showPage(
          StudentLeaveResultPage(submitResult: _result(message)),
        );
        expect(find.text(message), findsOneWidget);
        expect(find.text(app.studentLeaveNoticeTitle), findsNothing);
        if (!success) {
          expect(find.text(app.studentLeaveSubmitFailedTitle), findsOneWidget);
          expect(find.text(app.studentLeaveSubmitSuccess), findsNothing);
        }
      },
    );
  }
  for (final bool english in <bool>[true, false]) {
    testWidgets(
      english
          ? 'English leave review values translate 檢視 as View'
          : 'Chinese confirmation values preserve arbitrary parentheses',
      (WidgetTester tester) async {
        if (english) LocaleSettings.setLocaleSync(AppLocale.en);
        await tester.showPage(
          StudentLeaveResultPage(
            previewResult: _preview(<String, String>{
              if (english) '課程審核': '檢視',
              if (english) '假別': '事假(Personal leave)',
              '備註': 'Doctor visit (follow-up)',
            }),
          ),
        );
        expect(find.text('Doctor visit (follow-up)'), findsOneWidget);
        expect(find.text(english ? 'follow-up' : 'Doctor visit'), findsNothing);
        if (english) {
          expect(find.text('View'), findsOneWidget);
          expect(find.text('Personal leave'), findsOneWidget);
          expect(find.text('檢視'), findsNothing);
        }
      },
    );
  }
}

String _semesterLabel(StudentLeaveSemester semester) =>
    app.studentLeaveYearSemester(
      year: semester.schoolYear,
      semester: semester.semester,
    );

extension on WidgetTester {
  Future<void> finishTransition() async {
    await pump();
    await pump(const Duration(seconds: 1));
  }

  Future<StudentLeaveSemester> changeSemester() async {
    final List<StudentLeaveSemester> options = StudentLeaveSemester.recent();
    // A pending records request keeps the loading indicator animating.
    for (final StudentLeaveSemester option in options.take(2)) {
      await tap(find.text(_semesterLabel(option)).last);
      await finishTransition();
    }
    return options[1];
  }

  Future<void> showPage(Widget page) async {
    await pumpWidget(_testApp(page));
    await pumpAndSettle();
  }

  Future<_LeaveHelper> loadRecords() async {
    final _LeaveHelper helper = _LeaveHelper();
    await pumpWidget(
      _testApp(
        ApTheme(
          themeMode: ThemeMode.light,
          preferences: _FakePreferences(),
          child: StudentLeavePage(helper: helper),
        ),
      ),
    );
    await pump();
    return helper;
  }
}

StudentLeaveRecord _record(
  String number, {
  bool pending = false,
  String semester = '1',
}) => StudentLeaveRecord(
  number: number,
  schoolYear: '113',
  semester: semester,
  category: '事假',
  dateRange: '2026-08-11 09:00 ~ 2026-08-11 10:00',
  tutorStatus: pending ? '未確認' : '已通過',
  chairStatus: pending ? '未確認' : '已通過',
  instructorStatus: pending ? '未確認' : '免審核',
  proofText: '無',
  canDelete: pending,
);

StudentLeavePreviewResult _preview(
  Map<String, String> fields, {
  List<String> messages = const <String>[],
  List<String> notices = const <String>[],
}) => StudentLeavePreviewResult(
  statusCode: 200,
  body: '',
  confirmation: StudentLeaveConfirmation(
    messages: messages,
    rawText: fields.isEmpty ? 'preview' : '',
    noticeLines: notices,
    sections: <StudentLeaveConfirmationSection>[
      if (fields.isNotEmpty)
        StudentLeaveConfirmationSection(
          title: '假單資料',
          fields: <StudentLeaveConfirmationField>[
            for (final MapEntry<String, String> entry in fields.entries)
              StudentLeaveConfirmationField(
                label: entry.key,
                value: entry.value,
              ),
          ],
        ),
    ],
  ),
  confirmForm: const StudentLeaveConfirmForm(
    action: 'SLAMS_stuLeave_add_act.php',
    fields: <String, String>{'confirm': '1'},
  ),
);

StudentLeaveSubmitResult _result(String? message) => StudentLeaveSubmitResult(
  statusCode: message == null ? null : 200,
  body: message ?? '',
  confirmation: StudentLeaveConfirmation(
    messages: <String>[?message],
    rawText: message ?? '',
    sections: const <StudentLeaveConfirmationSection>[],
  ),
);

class _FakeAnalyticsUtil extends Fake implements AnalyticsUtil {
  @override
  Future<void> setCurrentScreen(
    String screenName,
    String screenClassOverride,
  ) async {}
}

class _FakePreferences extends Fake implements PreferenceUtil {}

typedef _RecordsRequest = Completer<ApiResult<List<StudentLeaveRecord>>>;

class _LeaveHelper extends Fake implements StudentLeaveHelper {
  late _RecordsRequest _pending;
  final List<StudentLeaveSemester> requestedSemesters =
      <StudentLeaveSemester>[];

  int get recordRequestCount => requestedSemesters.length;
  int deleteRequestCount = 0;
  int confirmRequestCount = 0;
  late StudentLeaveSubmitResult submitResult;

  @override
  Future<ApiResult<StudentLeaveSubmitResult>> confirmLeave({
    required StudentLeaveConfirmForm confirmForm,
  }) async {
    confirmRequestCount++;
    return ApiSuccess<StudentLeaveSubmitResult>(submitResult);
  }

  @override
  Future<ApiResult<StudentLeaveDeleteResult>> checkAndDeleteLeave({
    required String username,
    required String password,
    required String leaveNumber,
  }) async {
    deleteRequestCount++;
    return const ApiSuccess<StudentLeaveDeleteResult>(
      StudentLeaveDeleteResult(statusCode: 503, body: 'Service Unavailable'),
    );
  }

  @override
  Future<ApiResult<List<StudentLeaveRecord>>> getLeaveRecords({
    required String username,
    required String password,
    StudentLeaveSemester? semester,
  }) {
    requestedSemesters.add(semester ?? StudentLeaveSemester.current());
    _pending = _RecordsRequest();
    return _pending.future;
  }

  void completeNextRecords([StudentLeaveRecord? record]) {
    _pending.complete(
      ApiSuccess<List<StudentLeaveRecord>>(<StudentLeaveRecord>[?record]),
    );
  }
}

Widget _testApp(Widget child) {
  return TranslationProvider(
    child: MaterialApp(
      locale: LocaleSettings.currentLocale.flutterLocale,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: AppLocaleUtils.supportedLocales,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: child,
    ),
  );
}

StudentLeaveFormConstraints _testConstraints({
  DateTime? first,
  DateTime? last,
  List<String> starts = const <String>['07:00', '09:00', '12:00'],
  List<String> ends = const <String>['07:30', '09:30', '12:00'],
}) {
  final DateTime today = DateUtils.dateOnly(DateTime.now());
  first ??= today.subtract(const Duration(days: 30));
  last ??= today.add(const Duration(days: 30));

  return StudentLeaveFormConstraints(
    leaveTypes: StudentLeaveType.values,
    firstStartDate: first,
    lastStartDate: last,
    firstEndDate: first,
    lastEndDate: last,
    startTimes: starts,
    endTimes: ends,
    maxReasonLength: 100,
    allowedAttachmentExtensions: const <String>['pdf'],
    maxAttachmentBytes: 1572864,
  );
}
