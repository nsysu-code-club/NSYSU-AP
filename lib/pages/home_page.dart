import 'package:ap_common/ap_common.dart' hide TranslationProvider;
import 'package:flutter/material.dart';
import 'package:nsysu_ap/resources/nsysu_home_messages.dart';
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_ap/widgets/nsysu_home_landscape.dart';

/// Owns NSYSU home data; navigation and account state come from AppNavigation.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.isLogin,
    required this.userInfo,
    required this.displayPicture,
    required this.onAvatarTap,
    required this.onLoginTap,
    required this.onOpenCourse,
    required this.onOpenAnnouncementSubmission,
    this.enableStartupSideEffects = true,
    this.refreshRevision = 0,
    this.additionalEntries = const <Widget>[],
    this.dashboardWidgets = const <Widget>[],
  });

  static const String routerName = '/home';
  final bool isLogin;
  final UserInfo? userInfo;
  final bool displayPicture;
  final VoidCallback onAvatarTap;
  final VoidCallback onLoginTap;
  final VoidCallback onOpenCourse;
  final VoidCallback onOpenAnnouncementSubmission;
  final bool enableStartupSideEffects;
  final int refreshRevision;
  final List<Widget> additionalEntries;
  final List<Widget> dashboardWidgets;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  HomeState _state = HomeState.loading;
  List<Announcement> _announcements = <Announcement>[];
  CourseData? _courseData;
  NsysuHomeMessage? _message;
  bool _homeTabActive = false;

  @override
  void initState() {
    super.initState();
    _loadCourseData();
    if (!widget.enableStartupSideEffects) _state = HomeState.empty;
    if (widget.enableStartupSideEffects) _getAllAnnouncement();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // ApAppShell keeps inactive tabs mounted and disables their tickers.
    final bool active = TickerMode.valuesOf(context).enabled;
    if (active && !_homeTabActive) {
      _message = pickNsysuHomeMessage(DateTime.now());
    }
    _homeTabActive = active;
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isLogin != widget.isLogin ||
        oldWidget.refreshRevision != widget.refreshRevision) {
      _loadCourseData();
    }
  }

  void _loadCourseData() {
    _courseData = widget.isLogin
        ? CourseData.load(
            PreferenceUtil.instance.getString(
              ApConstants.currentSemesterCode,
              ApConstants.semesterLatest,
            ),
          )
        : null;
  }

  Future<void> _getAllAnnouncement() async {
    final ApiResult<List<Announcement>> result = await AnnouncementHelper
        .instance
        .getAnnouncements(tags: <String>['nsysu']);
    if (!mounted) return;
    switch (result) {
      case ApiSuccess<List<Announcement>>(:final List<Announcement> data):
        setState(() {
          _announcements = data;
          _state = data.isEmpty ? HomeState.empty : HomeState.finish;
        });
      case ApiError<List<Announcement>>() || ApiFailure<List<Announcement>>():
        setState(() => _state = HomeState.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color themedWater = Color.lerp(
      theme.scaffoldBackgroundColor,
      theme.colorScheme.secondaryContainer,
      .68,
    )!;
    final Color ocean = Color.lerp(themedWater, const Color(0xFF2776BD), .14)!;
    final Color headerColor = theme.brightness == Brightness.dark
        ? Color.alphaBlend(nsysuHomeLandscape.darkSkyTint, ocean)
        : ocean;
    final String languageCode = TranslationProvider.of(
      context,
    ).flutterLocale.languageCode;
    return ColoredBox(
      color: ocean,
      child: Theme(
        data: theme.copyWith(
          scaffoldBackgroundColor: ocean,
          appBarTheme: theme.appBarTheme.copyWith(backgroundColor: headerColor),
        ),
        child: _buildHomeContent(
          context,
          _message?.forLanguage(languageCode) ?? '',
        ),
      ),
    );
  }

  Widget _buildHomeContent(BuildContext context, String message) =>
      ApHomeContent(
        title: app.appName,
        background: nsysuHomeLandscape,
        showAccountName: false,
        labels: ApHomeContentLabels(
          loginTitle: app.loginCardTitle,
          loginSubtitle: app.loginCardSubtitle,
          latestAnnouncements: app.latestAnnouncements,
          postAnnouncement: app.postAnnouncement,
          courseNotLoaded: app.courseNotLoaded,
        ),
        isLogin: widget.isLogin,
        userInfo: widget.userInfo,
        displayPicture: widget.displayPicture,
        announcementState: _state,
        announcements: _announcements,
        announcementExcerpt: (Announcement item) =>
            carouselExcerpt(item.description),
        courseData: _courseData,
        onAvatarTap: widget.onAvatarTap,
        onLoginTap: widget.onLoginTap,
        onOpenCourse: widget.onOpenCourse,
        onOpenAnnouncementReview: widget.onOpenAnnouncementSubmission,
        additionalEntries: widget.additionalEntries,
        dashboardWidgets: <Widget>[
          if (message.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                32,
                16,
                switch (MediaQuery.sizeOf(context)) {
                  Size(height: < 500) => 96,
                  Size(width: final double width, height: final double height)
                      when width > height =>
                    222,
                  _ => 148,
                },
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ...widget.dashboardWidgets,
        ],
        onAnnouncementTap: (Announcement announcement) {
          ApUtils.pushCupertinoStyle(
            context,
            CarouselArticlePage(item: announcement),
          );
        },
        onRefreshAnnouncements: _getAllAnnouncement,
      );
}
