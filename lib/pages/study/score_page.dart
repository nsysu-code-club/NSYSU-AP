import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:nsysu_ap/pages/study/semester_picker_config.dart';
import 'package:nsysu_ap/pages/study/study_page_state.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

class ScorePage extends StatefulWidget {
  static const String routerName = '/score';

  @override
  ScorePageState createState() => ScorePageState();
}

class ScorePageState extends StudyPageState<ScorePage> {
  ScoreState state = ScoreState.loading;
  ScoreData? scoreData;

  bool get hasPreScore {
    for (final Score score in scoreData?.scores ?? <Score>[]) {
      if (score.isPreScore) return true;
    }
    return false;
  }

  bool get hasPreAverage {
    if (scoreData?.detail.average != 0.0 && scoreData?.detail.classRank == '') {
      return true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    AnalyticsUtil.instance.setCurrentScreen('ScorePage', 'score_page.dart');
  }

  @override
  void loadPreview() => semesterData = AccountCourseCache.loadScoreSemesters();

  String _key(Semester semester) => '${semester.year}_${semester.value}';

  @override
  void readSemester() {
    final Semester? current = semesterData?.currentSemester;
    _displayScores(
      current == null ? null : AccountCourseCache.loadScore(_key(current)),
    );
  }

  void _displayScores(ScoreData? data) {
    scoreData = data;
    state = data == null
        ? ScoreState.loading
        : data.scores.isEmpty
        ? ScoreState.empty
        : ScoreState.finish;
  }

  @override
  Widget buildStudy(BuildContext context) {
    return ScoreScaffold(
      key: ValueKey<int>(attempt),
      state: offline && scoreData == null ? ScoreState.offlineEmpty : state,
      scoreData: scoreData,
      semesterData: semesterData,
      semesterPickerController: picker,
      semesterPickerUiConfig: semesterPickerUiConfig,
      onSelect: selectSemester,
      middleTitle: ap.credits,
      customHint: hasPreScore ? app.hasPreScoreHint : null,
      onRefresh: school == null ? null : refresh,
      showPRCard: false,
    );
  }

  SemesterData _toSemesterData(ScoreSemesterData data) {
    final List<Semester> semesters = <Semester>[];
    for (final SemesterOptions yearOption in data.years) {
      for (final SemesterOptions semOption in data.semesters) {
        semesters.add(
          Semester(
            year: yearOption.value,
            value: semOption.value,
            text: '${yearOption.text} ${semOption.text}',
          ),
        );
      }
    }
    final int defaultIndex =
        data.selectYearsIndex * data.semesters.length +
        data.selectSemesterIndex;
    final Semester defaultSemester = semesters[defaultIndex];
    return SemesterData(
      data: semesters,
      defaultSemester: defaultSemester,
      currentIndex: defaultIndex,
    );
  }

  @override
  Future<void> fetchSemesters(SelcrsHelper client) async {
    final bool Function() valid = beginRequest();
    final ApiResult<ScoreSemesterData> result = await client
        .getScoreSemesterData();
    if (!mounted || !valid()) return;
    if (result case ApiSuccess<ScoreSemesterData>(:final ScoreSemesterData data)
        when data.years.asMap().containsKey(data.selectYearsIndex) &&
            data.semesters.asMap().containsKey(data.selectSemesterIndex)) {
      final SemesterData fresh = _toSemesterData(data);
      setSemesters(fresh);
      unawaited(AccountCourseCache.saveScoreSemesters(fresh));
    }
    if (semesterData == null) {
      setState(() => state = ScoreState.error);
      return;
    }
    await refresh();
  }

  @override
  Future<void> refresh() async {
    final SelcrsHelper? client = activeSchool;
    if (client == null) return;
    if (semesterData == null) return fetchSemesters(client);
    final Semester current = semesterData!.currentSemester;
    final bool Function() valid = beginRequest();
    final int month = DateTime.now().month;
    final ApiResult<ScoreData> result = await client.getScoreData(
      year: current.year,
      semester: current.value,
      searchPreScore: month == 6 || month == 7 || month == 1 || month == 2,
    );
    if (!mounted || !valid()) return;
    if (result case ApiSuccess<ScoreData>(:final ScoreData data)) {
      setState(() => _displayScores(data));
      markSemester(current, data.scores.isEmpty);
      await AccountCourseCache.saveScore(_key(current), data);
    } else if (scoreData == null) {
      setState(() => state = ScoreState.error);
    } else if (mounted && ModalRoute.isCurrentOf(context) == true) {
      UiUtil.instance.showToast(context, ap.somethingError);
    }
  }
}
