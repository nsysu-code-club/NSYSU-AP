import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart' show SelcrsHelper;

/// A semester selection survives the transition from preview to verified data,
/// but not a new login. Only the latest selection can update the page.
abstract class StudyPageState<T extends StatefulWidget> extends State<T> {
  late SchoolLoginSession session;
  SelcrsHelper? school;
  SemesterData? semesterData;
  SemesterPickerController picker = SemesterPickerController();
  int attempt = -1;
  int _request = 0;
  String? _account;
  String? _selection;
  int _selectionRevision = 0;

  bool get offline =>
      school == null && session.progress == SchoolLoginProgress.idle;

  void loadPreview();
  void readSemester();
  Future<void> fetchSemesters(SelcrsHelper client);
  Future<void> refresh();

  SelcrsHelper? get activeSchool =>
      identical(school, session.authenticatedClient) ? school : null;

  void markSemester(Semester semester, bool empty) {
    if (empty) {
      picker.markSemesterEmpty(semester);
    } else {
      picker.markSemesterHasData(semester);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    session = ShareDataWidget.of(context)!.data.loginSession;
    final String? account = session.previewAccount;
    final SelcrsHelper? client = session.authenticatedClient;
    final bool reset = attempt != session.loginAttempt || _account != account;
    if (!reset && identical(school, client)) return;
    school = client;
    _request++;
    if (reset) {
      attempt = session.loginAttempt;
      _account = account;
      _selection = null;
      _selectionRevision++;
      picker.dispose();
      picker = SemesterPickerController();
      semesterData = null;
      if (account != null) loadPreview();
      readSemester();
    }
    if (client != null && account != null) fetchSemesters(client);
  }

  // A closed page can still populate the cache for the same login.
  bool Function() beginRequest() {
    final int request = ++_request;
    return () =>
        request == _request &&
        session.isCurrentAttempt(attempt) &&
        activeSchool != null;
  }

  void setSemesters(SemesterData options, {bool preview = false}) {
    final String code = _selection ?? options.defaultSemester.code;
    final int index = options.data.indexWhere((Semester s) => s.code == code);
    semesterData = options.copyWith(
      currentIndex: index < 0 ? options.defaultIndex : index,
    );
    if (!preview) setState(readSemester);
  }

  Future<void> selectSemester(int index) async {
    final Semester previous = semesterData!.currentSemester;
    final Semester selected = semesterData!.data[index];
    final int revision = ++_selectionRevision;
    // A superseded request must never dismiss a later selection's sheet.
    if (previous.code != selected.code && picker.isSemesterLoading(previous)) {
      picker.markSemesterHasData(previous);
    }
    setState(() {
      semesterData = semesterData!.copyWith(currentIndex: index);
      _selection = selected.code;
      readSemester();
    });
    try {
      if (activeSchool != null) await refresh();
    } finally {
      // The picker starts loading before onSelect. A cache miss or failed
      // request must leave the term selectable, unlike a confirmed empty term.
      if (mounted &&
          revision == _selectionRevision &&
          picker.isSemesterLoading(selected)) {
        picker.markSemesterHasData(selected);
      }
    }
  }

  Widget buildStudy(BuildContext context);

  @override
  Widget build(BuildContext context) => _account == null
      ? Scaffold(
          appBar: AppBar(),
          body: Center(child: Text(ap.notLogin)),
        )
      : buildStudy(context);

  @override
  void dispose() {
    picker.dispose();
    super.dispose();
  }
}
