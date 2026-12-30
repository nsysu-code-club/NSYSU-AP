import 'dart:async';
import 'dart:typed_data';

import 'package:ap_common/ap_common.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:nsysu_ap/l10n/strings.g.dart' as nsysu_l10n;
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

part 'student_leave/add_page.dart';
part 'student_leave/form_widgets.dart';
part 'student_leave/record_card.dart';
part 'student_leave/result_page.dart';
part 'student_leave/shared.dart';

class StudentLeavePage extends StatefulWidget {
  static const String routerName = '/studentLeave';

  const StudentLeavePage({super.key, this.helper});

  final StudentLeaveHelper? helper;

  @override
  State<StudentLeavePage> createState() => _StudentLeavePageState();
}

class _StudentLeavePageState extends State<StudentLeavePage> {
  DataState<List<StudentLeaveRecord>> state =
      const DataLoading<List<StudentLeaveRecord>>();
  late final List<StudentLeaveSemester> _semesterOptions;
  late StudentLeaveSemester _selectedSemester;
  Future<void>? _recordsRefresh;
  String? _deletingRecordNumber;
  String? _openingProofUrl;

  StudentLeaveHelper get _studentLeaveHelper =>
      widget.helper ?? StudentLeaveHelper.instance;

  @override
  void initState() {
    super.initState();
    _semesterOptions = StudentLeaveSemester.recent();
    _selectedSemester = _semesterOptions.first;
    AnalyticsUtil.instance.setCurrentScreen(
      'StudentLeavePage',
      'student_leave_page.dart',
    );
    _getRecords();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(app.studentLeave),
        actions: <Widget>[
          IconButton(
            tooltip: app.studentLeaveRefresh,
            onPressed: _recordsRefresh == null ? _getRecords : null,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: _leaveDropdown<StudentLeaveSemester>(
              key: ValueKey<String>(_selectedSemester.code),
              label: app.studentLeaveSelectSemester,
              icon: Icons.school_outlined,
              name: (StudentLeaveSemester item) => app.studentLeaveYearSemester(
                year: item.schoolYear,
                semester: item.semester,
              ),
              options: _semesterOptions,
              selected: _selectedSemester,
              onChanged: _selectSemester,
            ),
          ),
          Expanded(child: _body()),
          _ActionBar(
            icon: Icons.add,
            label: app.studentLeaveAdd,
            onPressed: _openAddPage,
          ),
        ],
      ),
    );
  }

  Widget _retry(String message) => InkWell(
    onTap: _getRecords,
    child: HintContent(icon: Icons.assignment, content: message),
  );

  Widget _recordsHeader(int count) {
    final TextTheme text = Theme.of(context).textTheme;
    return Row(
      children: <Widget>[
        Expanded(child: Text(app.studentLeaveRecords, style: text.titleLarge)),
        Text(
          app.studentLeaveRecordsCount(count: count),
          style: text.labelLarge,
        ),
      ],
    );
  }

  Widget _body() {
    return state.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_) => _retry(ap.clickToRetry),
      empty: (_) => _retry(app.studentLeaveEmpty),
      loaded: (List<StudentLeaveRecord> records, String? hint) =>
          RefreshIndicator(
            onRefresh: _getRecords,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 20.0),
              itemCount: records.length + 1,
              separatorBuilder: (_, int index) =>
                  SizedBox(height: index == 0 ? 12.0 : 10.0),
              itemBuilder: (BuildContext context, int index) {
                if (index == 0) return _recordsHeader(records.length);
                final StudentLeaveRecord record = records[index - 1];
                return _LeaveRecordCard(
                  record: record,
                  isDeleting: _deletingRecordNumber == record.number,
                  isOpeningProof: _openingProofUrl == record.proofUrl,
                  onOpenProof: record.proofUrl == null
                      ? null
                      : () => _openProof(record),
                  onDelete: record.canDelete
                      ? () => _deleteRecord(record)
                      : null,
                );
              },
            ),
          ),
    );
  }

  Future<void> _openAddPage() async {
    final bool? shouldRefresh = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const StudentLeaveAddPage()),
    );
    if (mounted && shouldRefresh == true) await _getRecords();
  }

  Future<void> _getRecords() => _recordsRefresh ??= _refresh().whenComplete(() {
    _recordsRefresh = null;
    if (mounted) setState(() {});
  });

  Future<void> _refresh() async {
    while (mounted) {
      final StudentLeaveSemester semester = _selectedSemester;
      await _loadRecords(semester);
      if (semester == _selectedSemester) return;
    }
  }

  Future<void> _loadRecords(StudentLeaveSemester semester) async {
    setState(() => state = const DataLoading<List<StudentLeaveRecord>>());
    final ApiResult<List<StudentLeaveRecord>> result = await _studentLeaveHelper
        .getLeaveRecords(
          username: SelcrsHelper.instance.username,
          password: SelcrsHelper.instance.password,
          semester: semester,
        );
    if (!mounted || semester != _selectedSemester) return;
    switch (result) {
      case ApiSuccess<List<StudentLeaveRecord>>(
        :final List<StudentLeaveRecord> data,
      ):
        setState(() {
          state = data.isEmpty
              ? const DataEmpty<List<StudentLeaveRecord>>()
              : DataLoaded<List<StudentLeaveRecord>>(data);
        });
      case ApiError<List<StudentLeaveRecord>>():
        setState(() => state = const DataError<List<StudentLeaveRecord>>());
      case ApiFailure<List<StudentLeaveRecord>>(:final DioException exception):
        if (exception.i18nMessage != null) {
          UiUtil.instance.showToast(context, exception.i18nMessage!);
        }
        setState(() => state = const DataError<List<StudentLeaveRecord>>());
    }
  }

  void _selectSemester(StudentLeaveSemester? semester) {
    if (semester == null || semester == _selectedSemester) return;
    setState(() => _selectedSemester = semester);
    _getRecords();
  }

  Future<void> _deleteRecord(StudentLeaveRecord record) async {
    if (_deletingRecordNumber != null) return;
    setState(() => _deletingRecordNumber = record.number);
    final bool confirmed = await _confirmAction(
      context,
      app.studentLeaveDeleteConfirmTitle,
      app.studentLeaveDeleteConfirmContent,
    );
    if (!mounted) return;
    if (!confirmed) {
      setState(() => _deletingRecordNumber = null);
      return;
    }

    final ApiResult<StudentLeaveDeleteResult> result = await _studentLeaveHelper
        .checkAndDeleteLeave(
          username: SelcrsHelper.instance.username,
          password: SelcrsHelper.instance.password,
          leaveNumber: record.number,
        );
    if (!mounted) return;
    setState(() => _deletingRecordNumber = null);
    switch (result) {
      case ApiSuccess<StudentLeaveDeleteResult>(
        :final StudentLeaveDeleteResult data,
      ):
        if (data.looksSuccessful == false) {
          _showDeleteFailure();
          return;
        }
        if (data.looksSuccessful == true) {
          UiUtil.instance.showToast(context, app.studentLeaveDeleteSuccess);
        } else {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(app.studentLeaveDeleteUnknownResult),
                duration: const Duration(seconds: 5),
              ),
            );
        }
        await _getRecords();
      case ApiError<StudentLeaveDeleteResult>():
        _showDeleteFailure();
      case ApiFailure<StudentLeaveDeleteResult>(:final DioException exception):
        UiUtil.instance.showToast(
          context,
          exception.i18nMessage ?? app.studentLeaveDeleteFailed,
        );
    }
  }

  Future<void> _openProof(StudentLeaveRecord record) async {
    final String? proofUrl = record.proofUrl;
    if (proofUrl == null || _openingProofUrl != null) return;
    setState(() => _openingProofUrl = proofUrl);
    final Uint8List? data;
    try {
      data = await _leaveData(
        context,
        _studentLeaveHelper.downloadProof(
          username: SelcrsHelper.instance.username,
          password: SelcrsHelper.instance.password,
          proofUrl: proofUrl,
        ),
        progress: ap.loading,
        reportLoginError: false,
      );
    } finally {
      if (mounted) setState(() => _openingProofUrl = null);
    }
    if (!mounted || data == null) return;
    ApUtils.pushCupertinoStyle(
      context,
      PdfView(state: PdfState.finish, data: data),
    );
  }

  void _showDeleteFailure() {
    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => DefaultDialog(
        title: app.studentLeaveDeleteFailedTitle,
        contentWidget: Text(app.studentLeaveDeleteFailed),
        actionText: app.optionComfirm,
        actionFunction: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }
}
