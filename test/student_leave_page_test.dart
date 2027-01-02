import 'dart:async';

import 'package:ap_common/ap_common.dart'
    hide AppLocale, AppLocaleUtils, LocaleSettings, TranslationProvider;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nsysu_ap/l10n/strings.g.dart';
import 'package:nsysu_ap/pages/student_leave_page.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final _TestUi ui = _TestUi();
  setUpAll(() async {
    registerApCommonService(analytics: _FakeAnalyticsUtil());
    registerApCommonFlutter(
      ui: ui,
      platform: ApPlatformUtil(),
      media: ApMediaUtil(),
      platformCalendar: ApPlatformCalendarUtil(),
      notification: ApNotificationUtil(),
      appStore: ApAppStoreUtil(),
    );
    await LocaleSettings.setLocale(AppLocale.en);
  });

  setUp(() {
    ui.messages.clear();
    LocaleSettings.setLocaleSync(AppLocale.zhHantTw);
  });

  testWidgets('new leave form is clear and fits a phone viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.showForm();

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

  testWidgets(
    'SIS maxlength counts UTF-16 units and blocks oversized reasons',
    (WidgetTester tester) async {
      final _LeaveHelper helper = await tester.showForm();
      await tester.enterText(find.byType(TextField), '😀' * 51);
      await tester.pump();
      expect(find.text('102 / 100'), findsOneWidget);
      await tester.tapAndSettle(find.text(app.studentLeaveSubmit));
      expect(
        find.text('${app.studentLeaveReason} (102 / 100)'),
        findsOneWidget,
      );
      expect(helper.previewCount, 0);
      await tester.enterText(find.byType(TextField), '😀' * 50);
      await tester.pumpAndSettle();
      expect(find.text('100 / 100'), findsOneWidget);
      expect(find.text('${app.studentLeaveReason} (102 / 100)'), findsNothing);
    },
  );

  testWidgets('unreadable proof keeps the draft and can be removed', (
    WidgetTester tester,
  ) async {
    const MethodChannel picker = MethodChannel(
      'miguelruivo.flutter.plugins.filepicker',
    );
    final TestDefaultBinaryMessenger messenger =
        tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      picker,
      (MethodCall call) async => <Map<String, Object>>[
        <String, Object>{
          'name': 'proof.pdf',
          'path': '/missing/proof.pdf',
          'size': 64,
        },
      ],
    );
    addTearDown(() => messenger.setMockMethodCallHandler(picker, null));
    final _LeaveHelper helper = await tester.showForm();
    await tester.enterText(find.byType(TextField), 'draft reason');
    await tester.ensureVisible(find.text(app.studentLeavePickAttachment));
    await tester.pumpAndSettle();
    await tester.tapAndSettle(find.text(app.studentLeavePickAttachment));
    expect(find.text('proof.pdf'), findsOneWidget);
    await tester.tapAndSettle(find.text(app.studentLeaveSubmit));
    expect(helper.previewCount, 1);
    expect(ui.messages, <String>[app.studentLeaveAttachmentUnavailable]);
    expect(find.text('draft reason'), findsOneWidget);
    await tester.ensureVisible(
      find.byTooltip(app.studentLeaveRemoveAttachment),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(app.studentLeaveRemoveAttachment));
    await tester.pumpAndSettle();
    expect(find.text('proof.pdf'), findsNothing);
    expect(find.text('draft reason'), findsOneWidget);
  });

  testWidgets('end time picker excludes times before the selected start', (
    WidgetTester tester,
  ) async {
    LocaleSettings.setLocaleSync(AppLocale.en);
    await tester.showForm();
    await tester.tapAndSettle(find.text('09:30'));
    final BuildContext context = tester.element(find.byType(DatePickerDialog));
    await tester.tap(
      find.text(MaterialLocalizations.of(context).okButtonLabel),
    );
    await tester.pumpAndSettle();
    expect(find.text('07:30'), findsNothing);
    await tester.ensureVisible(find.text('12:00'));
    await tester.tapAndSettle(find.text('12:00'));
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

  for (final bool staleRefresh in <bool>[true, false]) {
    testWidgets(
      staleRefresh
          ? 'unknown delete waits for a stale refresh then queries again'
          : 'an uncertain deletion refreshes the list without retrying',
      (WidgetTester tester) async {
        final _LeaveHelper helper = await tester.loadRecords();
        if (staleRefresh) helper.deleteGate = Completer<void>();
        helper.completeNextRecords(_record('SL1130001', pending: true));
        await tester.pumpAndSettle();
        final Finder delete = find.byIcon(Icons.delete_outline);
        await tester.ensureVisible(delete);
        await tester.tap(delete);
        await tester.finishTransition();
        await tester.tap(find.text(app.optionComfirm));
        await tester.finishTransition();
        expect(helper.deleteRequestCount, 1);

        if (staleRefresh) {
          await tester.tap(find.byIcon(Icons.refresh));
          await tester.pump();
          expect(helper.recordRequestCount, 2);
          helper.deleteGate!.complete();
          await tester.pump();
          expect(helper.recordRequestCount, 2);
          helper._pending.complete(
            ApiError<List<StudentLeaveRecord>>(GeneralResponse.unknownError()),
          );
          await tester.pump();
        }
        expect(helper.recordRequestCount, staleRefresh ? 3 : 2);
        expect(find.text(app.studentLeaveDeleteUnknownResult), findsOneWidget);
        expect(find.text(app.studentLeaveDeleteFailed), findsNothing);
        helper.completeNextRecords();
        await tester.pumpAndSettle();
        expect(find.text(app.studentLeaveEmpty), findsOneWidget);
        expect(delete, findsNothing);
        expect(helper.deleteRequestCount, 1);
      },
    );
  }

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
          messages: <String>['請確認假單資料', notices.last, '假單時間有錯誤'],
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
    expect(find.text('假單時間有錯誤'), findsOneWidget);

    await tester.tapAndSettle(find.text(app.studentLeaveNoticeTitle));

    expect(find.text('假單資料'), findsOneWidget);
    expect(find.text('事假'), findsOneWidget);
    expect(find.text(app.studentLeaveFinalSubmit), findsOneWidget);

    await tester.tapAndSettle(find.text(app.studentLeaveFinalSubmit));

    expect(find.text(app.studentLeaveSubmitConfirmTitle), findsOneWidget);
    expect(find.text(app.studentLeaveSubmitConfirmContent), findsOneWidget);
    await tester.tapAndSettle(find.text(app.optionCancel));

    expect(find.text(app.studentLeaveFinalSubmit), findsOneWidget);
  });

  testWidgets(
    'connection timeout returns to the draft without reporting submission',
    (WidgetTester tester) async {
      final _LeaveHelper helper = _LeaveHelper()
        ..submitFailure = DioException(
          requestOptions: RequestOptions(),
          type: DioExceptionType.connectionTimeout,
        );
      await tester.pumpWidget(_testApp(const Scaffold(body: TextField())));
      await tester.enterText(find.byType(TextField), 'draft reason');
      final Future<bool?> refresh = tester.pushPreview(helper);
      await tester.confirmPreview();
      expect(find.text('draft reason'), findsOneWidget);
      expect(await refresh, isFalse);
      expect(helper.confirmRequestCount, 1);
    },
  );

  for (final bool rejected in <bool>[true, false]) {
    testWidgets(
      rejected
          ? 'rejection replaces the preview and removes the consumed action'
          : 'unknown submission returns for a refresh without retrying',
      (WidgetTester tester) async {
        final _LeaveHelper helper = _LeaveHelper();
        const String reason = '假單送出失敗，請假時間重疊';
        helper.submitResult = _result(rejected ? reason : null);

        await tester.pumpWidget(
          _testApp(const Scaffold(body: Text('records'))),
        );
        final Future<bool?> refresh = tester.pushPreview(helper);
        await tester.confirmPreview();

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
              '請假事由': '事假(回診)',
              '課目名稱': '無',
            }),
          ),
        );
        expect(find.text('事假(回診)'), findsOneWidget);
        expect(find.text('無'), findsOneWidget);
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
  Future<void> tapAndSettle(Finder target) async {
    await tap(target);
    await pumpAndSettle();
  }

  Future<_LeaveHelper> showForm() async {
    final _LeaveHelper helper = _LeaveHelper();
    await showPage(
      StudentLeaveAddPage(
        initialConstraints: _testConstraints(),
        helper: helper,
      ),
    );
    return helper;
  }

  Future<bool?> pushPreview(_LeaveHelper helper) =>
      Navigator.of(element(find.byType(Scaffold))).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => StudentLeaveResultPage(
            previewResult: _preview(const <String, String>{}),
            helper: helper,
          ),
        ),
      );

  Future<void> confirmPreview() async {
    await pumpAndSettle();
    await tapAndSettle(find.text(app.studentLeaveFinalSubmit));
    await tapAndSettle(find.text(app.optionComfirm));
  }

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

class _TestUi implements UiUtil {
  final List<String> messages = <String>[];
  @override
  void showToast(BuildContext context, String message, {int? gravity}) {
    messages.add(message);
  }
}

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
  Completer<void>? deleteGate;
  DioException? submitFailure;
  int deleteRequestCount = 0;
  int previewCount = 0;
  @override
  Future<ApiResult<StudentLeavePreviewResult>> previewLeave({
    required String username,
    required String password,
    required StudentLeaveRequest request,
  }) async {
    previewCount++;
    expect(request.attachment?.fileName, 'proof.pdf');
    return const ApiError<StudentLeavePreviewResult>(
      GeneralResponse(
        statusCode: StudentLeaveHelper.attachmentUnavailableCode,
        message: 'attachment unavailable',
      ),
    );
  }

  int confirmRequestCount = 0;
  late StudentLeaveSubmitResult submitResult;

  @override
  Future<ApiResult<StudentLeaveSubmitResult>> confirmLeave({
    required StudentLeaveConfirmForm confirmForm,
  }) async {
    confirmRequestCount++;
    if (submitFailure != null) {
      return ApiFailure<StudentLeaveSubmitResult>(submitFailure!);
    }
    return ApiSuccess<StudentLeaveSubmitResult>(submitResult);
  }

  @override
  Future<ApiResult<StudentLeaveDeleteResult>> checkAndDeleteLeave({
    required String username,
    required String password,
    required String leaveNumber,
  }) async {
    deleteRequestCount++;
    if (deleteGate != null) await deleteGate!.future;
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
