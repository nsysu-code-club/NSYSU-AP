import 'package:ap_common/ap_common.dart';
import 'package:ap_common_firebase/ap_common_firebase.dart';
import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/pages/bus/bus_list_page.dart';
import 'package:nsysu_ap/pages/graduation_report_page.dart';
import 'package:nsysu_ap/pages/guide/school_map_page.dart';
import 'package:nsysu_ap/pages/info/shcool_info_page.dart';
import 'package:nsysu_ap/pages/login/login_page.dart';
import 'package:nsysu_ap/pages/setting_page.dart';
import 'package:nsysu_ap/pages/study/course_page.dart';
import 'package:nsysu_ap/pages/study/score_page.dart';
import 'package:nsysu_ap/pages/tuition_and_fees_page.dart';
import 'package:nsysu_ap/pages/user_info_page.dart';
import 'package:nsysu_ap/resources/image_assets.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';
import 'package:package_info_plus/package_info_plus.dart';

class HomePage extends StatefulWidget {
  static const String routerName = '/home';

  @override
  HomePageState createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
  final GlobalKey<HomePageScaffoldState> _homeKey =
      GlobalKey<HomePageScaffoldState>();

  final GlobalKey<ScaffoldMessengerState> _fallbackMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  Object? _loginHintOwner;
  int? _failedLogoutAttempt;
  bool _retryingLogout = false;

  bool get isTablet => MediaQuery.of(context).size.shortestSide >= 680;

  HomeState state = HomeState.loading;

  bool get isLogin => ShareDataWidget.of(context)?.data.isLogin ?? false;

  UserInfo? get userInfo => ShareDataWidget.of(context)?.data.userInfo;

  Widget? content;

  List<Announcement> announcements = <Announcement>[];

  CourseData? courseData;
  late SchoolLoginSession _session;
  bool get _canPreview => _session.previewAccount != null;

  bool isStudyExpanded = false;
  bool isSchoolNavigationExpanded = false;

  String get drawerIcon {
    switch (Theme.of(context).brightness) {
      case Brightness.light:
        return ImageAssets.nsysu;
      case Brightness.dark:
        return ImageAssets.nsysu;
    }
  }

  @override
  void initState() {
    super.initState();
    AccountCourseCache.changes.addListener(_loadCourseData);
    AnalyticsUtil.instance.setCurrentScreen('HomePage', 'home_page.dart');
    Future<void>.microtask(() {
      if (!mounted) return;
      _getAllAnnouncement();
    });
    initPlatformServices();
  }

  @protected
  void initPlatformServices() {
    Future<void>.microtask(() async {
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          systemNavigationBarContrastEnforced: true,
          systemNavigationBarColor: Colors.transparent,
        ),
      );
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      if (FirebaseRemoteConfigUtils.isSupported) {
        _checkUpdate();
      }
      if (await AppStoreUtil.instance.trackingAuthorizationStatus ==
          GeneralPermissionStatus.notDetermined) {
        //ignore: use_build_context_synchronously
        if (!mounted) return;
        AppTrackingUtils.show(context: context);
      }
    });
    FirebaseMessagingUtils.instance.init(
      onClick: (RemoteMessage message) {
        if (kDebugMode) {
          print(message.data);
        }
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _session = ShareDataWidget.of(context)!.data.loginSession;
    _readCourseData();
  }

  @override
  void dispose() {
    AccountCourseCache.changes.removeListener(_loadCourseData);
    super.dispose();
  }

  void _readCourseData() {
    courseData = _canPreview ? AccountCourseCache.loadCurrent() : null;
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkLoginState());
    final List<Widget> dashboard = _buildDashboardWidgets();
    // HomePageScaffold hides the dashboard until its carousel has data.
    final Widget? fallback = state != HomeState.finish
        ? ListView(
            children: <Widget>[
              ...dashboard,
              if (state == HomeState.loading)
                const LinearProgressIndicator()
              else
                TextButton.icon(
                  onPressed: _getAllAnnouncement,
                  icon: const Icon(Icons.refresh),
                  label: Text(
                    state == HomeState.empty
                        ? '${ap.announcementEmpty} · ${ap.retry}'
                        : '${ap.announcements} · ${ap.retry}',
                  ),
                ),
            ],
          )
        : null;
    final HomePageScaffold home = HomePageScaffold(
      key: _homeKey,
      isLogin: isLogin,
      state: state,
      title: app.appName,
      content: content ?? fallback,
      actions: <Widget>[
        IconButton(
          icon: const Icon(Icons.post_add),
          tooltip: ap.announcementReviewSystem,
          onPressed: () async {
            AnnouncementHelper.instance.organization = 'nsysu';
            AnnouncementHelper.instance.appleBundleId = 'com.nsysu.ap';
            ApUtils.pushCupertinoStyle(
              context,
              const AnnouncementHomePage(
                organizationDomain: '@g-mail.nsysu.edu.tw',
              ),
            );
            if (FirebaseMessagingUtils.isSupported) {
              try {
                final FirebaseMessaging messaging = FirebaseMessaging.instance;
                final NotificationSettings settings = await messaging
                    .getNotificationSettings();
                if (settings.authorizationStatus ==
                        AuthorizationStatus.authorized ||
                    settings.authorizationStatus ==
                        AuthorizationStatus.provisional) {
                  final String? token = await messaging.getToken();
                  AnnouncementHelper.instance.fcmToken = token;
                }
              } catch (_) {}
            }
          },
        ),
      ],
      onImageTapped: (Announcement announcement) {
        ApUtils.pushCupertinoStyle(
          context,
          AnnouncementContentPage(announcement: announcement),
        );
      },
      drawer: _buildDrawer(),
      dashboardWidgets: dashboard,
      announcements: announcements,
      onTabTapped: onTabTapped,
      bottomNavigationBarItems: <NavigationDestination>[
        NavigationDestination(icon: Icon(ApIcon.directionsBus), label: ap.bus),
        NavigationDestination(icon: Icon(ApIcon.classIcon), label: ap.course),
        NavigationDestination(icon: Icon(ApIcon.assignment), label: ap.score),
      ],
    );
    final Widget page = isTablet || fallback == null
        ? home
        : ScaffoldMessenger(
            key: _fallbackMessengerKey,
            child: Scaffold(
              appBar: AppBar(title: Text(app.appName), actions: home.actions),
              drawer: home.drawer,
              body: fallback,
              bottomNavigationBar: NavigationBar(
                height: 56,
                indicatorColor: Colors.transparent,
                destinations: home.bottomNavigationBarItems!,
                onDestinationSelected: onTabTapped,
              ),
            ),
          );
    final int? failedAttempt = _failedLogoutAttempt;
    if (failedAttempt == null || failedAttempt != _session.loginAttempt) {
      return page;
    }
    return Column(
      children: <Widget>[
        Expanded(child: page),
        SafeArea(
          top: false,
          child: MaterialBanner(
            content: Text(app.logoutCleanupFailed),
            actions: <Widget>[
              TextButton(
                onPressed: _retryingLogout ? null : _retryLogout,
                child: Text(ap.retry),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> onTabTapped(int index) async {
    switch (index) {
      case 0:
        ApUtils.pushCupertinoStyle(
          context,
          BusListPage(locale: Locale(Intl.defaultLocale!)),
        );
      case 1:
        if (_canPreview) {
          await Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => CoursePage()));
          _loadCourseData();
        } else {
          UiUtil.instance.showToast(context, ap.notLoginHint);
        }
      case 2:
        if (_canPreview) {
          ApUtils.pushCupertinoStyle(context, ScorePage());
        } else {
          UiUtil.instance.showToast(context, ap.notLoginHint);
        }
    }
  }

  Future<void> _getAllAnnouncement() async {
    if (state != HomeState.loading) setState(() => state = HomeState.loading);
    final ApiResult<List<Announcement>> result = await AnnouncementHelper
        .instance
        .getAnnouncements(tags: <String>['nsysu']);
    if (!mounted) return;
    switch (result) {
      case ApiSuccess<List<Announcement>>(:final List<Announcement> data):
        announcements = data;
        setState(() {
          state = announcements.isEmpty ? HomeState.empty : HomeState.finish;
        });
      case ApiError<List<Announcement>>():
      case ApiFailure<List<Announcement>>():
        setState(() => state = HomeState.error);
    }
  }

  void _hideLoginHint() {
    _homeKey.currentState?.hideSnackBar();
    _fallbackMessengerKey.currentState?.hideCurrentSnackBar();
    _loginHintOwner = null;
  }

  void _checkLoginState() {
    if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
    if (_canPreview ||
        _session.progress != SchoolLoginProgress.idle ||
        _session.needsConfirmation ||
        _session.restoreFailure != null) {
      _hideLoginHint();
      return;
    }
    final HomePageScaffoldState? home = _homeKey.currentState;
    final ScaffoldMessengerState? fallback = _fallbackMessengerKey.currentState;
    final Object? owner = home ?? fallback;
    if (owner == null || identical(owner, _loginHintOwner)) return;
    _loginHintOwner = owner;
    if (home != null) {
      home.showSnackBar(
        text: ap.notLogin,
        actionText: ap.login,
        onSnackBarTapped: openLoginPage,
      );
    } else {
      fallback!.showSnackBar(
        SnackBar(
          content: Text(ap.notLogin),
          duration: const Duration(days: 1),
          action: SnackBarAction(label: ap.login, onPressed: openLoginPage),
        ),
      );
    }
  }

  Future<void> _checkUpdate() async {
    if (kIsWeb) return;
    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    final String lastChangelogVersion = PreferenceUtil.instance.getString(
      Constants.prefLastChangelogVersion,
      '',
    );
    if (lastChangelogVersion != packageInfo.version) {
      final Map<String, dynamic>? rawData = await FileAssets.changelogData;
      final Map<String, dynamic>? map = FileAssets.changelogForVersion(
        rawData,
        packageInfo.version,
      );
      if (!mounted) return;
      final String? updateNoteContent = FileAssets.changelogContent(
        map,
        ap.locale,
      );
      final bool visible = map?['visible'] as bool? ?? true;
      if (visible &&
          updateNoteContent != null &&
          updateNoteContent.isNotEmpty) {
        DialogUtils.showUpdateContent(
          context,
          'v${packageInfo.version}\n'
          '$updateNoteContent',
        );
      }
      // Retry missing notes later instead of marking unseen content as read.
      if (!visible || updateNoteContent != null) {
        await PreferenceUtil.instance.setString(
          Constants.prefLastChangelogVersion,
          packageInfo.version,
        );
      }
    }
    if (!Constants.isInDebugMode) {
      final FirebaseRemoteConfig remoteConfig = FirebaseRemoteConfig.instance;
      await remoteConfig.fetch();
      await remoteConfig.activate();
      final VersionInfo versionInfo = remoteConfig.versionInfo;
      //ignore: use_build_context_synchronously
      if (!mounted) return;
      DialogUtils.showNewVersionContent(
        context: context,
        iOSAppId: '146752219',
        defaultUrl: 'https://www.facebook.com/NKUST.ITC/',
        githubRepositoryName: 'nsysu-code-club/NSYSU-AP',
        windowsPath:
            'https://github.com/NKUST-ITC/nsysu-code-club/NSYSU-AP/releases/download/%s/nsysu_ap_windows.zip',
        appName: app.appName,
        versionInfo: versionInfo,
      );
    }
  }

  Future<void> openLoginPage() async {
    _hideLoginHint();
    final bool? result = await Navigator.of(
      context,
    ).push(MaterialPageRoute<bool>(builder: (_) => LoginPage()));
    if (!mounted) return;
    if (result ?? false) {
      if (state != HomeState.finish) {
        _getAllAnnouncement();
      }
      _hideLoginHint();
    } else {
      _checkLoginState();
    }
  }

  Widget _buildDrawer() {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final SchoolLoginSession session = _session;
    // ApDrawer labels a null profile as signed out. Show only the verified
    // account and a status label until the school supplies its profile.
    UserInfo? header = session.profile;
    if (header == null && isLogin) {
      final bool loading =
          session.progress == SchoolLoginProgress.loadingProfile;
      header = UserInfo(
        id: session.account,
        name: ap.userInfo,
        department: loading ? ap.loading : ap.noData,
      );
    }

    return MediaQuery.removePadding(
      context: context,
      removeLeft: true,
      removeRight: true,
      child: ApDrawer(
        userInfo: header,
        displayPicture: PreferenceUtil.instance.getBool(
          Constants.prefDisplayPicture,
          true,
        ),
        onTapHeader: () {
          if (header != null) {
            ApUtils.pushCupertinoStyle(
              context,
              UserInfoPage(account: session.account),
            );
          } else {
            if (!isTablet) Navigator.of(context).pop();
            openLoginPage();
          }
        },
        widgets: <Widget>[
          if (isTablet)
            DrawerMenuItem(
              icon: ApIcon.home,
              title: ap.home,
              onTap: () {
                setState(() => content = null);
                // Desktop keeps HomePage mounted while other pages are shown
                // in `content`, so re-read the course cache on return. Skip it
                // while logged out so a previous user's cached timetable is
                // not shown again after logout.
                _loadCourseData();
              },
            ),
          _buildStudySection(),
          DrawerMenuItem(
            icon: ApIcon.directionsBus,
            title: ap.bus,
            onTap: () =>
                _openPage(BusListPage(locale: Locale(Intl.defaultLocale!))),
          ),
          _buildSchoolNavigationSection(),
          DrawerMenuItem(
            icon: ApIcon.school,
            title: app.graduationCheckChecklist,
            onTap: () =>
                _openPage(const GraduationReportPage(), needLogin: true),
          ),
          DrawerMenuItem(
            icon: ApIcon.monetizationOn,
            title: app.tuitionAndCert,
            onTap: () => _openPage(const TuitionAndFeesPage(), needLogin: true),
          ),
          DrawerMenuItem(
            icon: ApIcon.info,
            title: ap.schoolInfo,
            onTap: () => _openPage(SchoolInfoPage(), useCupertinoRoute: false),
          ),
          DrawerMenuItem(
            icon: ApIcon.face,
            title: ap.about,
            onTap: () => _openPage(
              AboutUsPage(
                assetImage: ImageAssets.nsysu,
                githubName: 'nsysu-code-club',
                email: 'nsysu.gdsc@gmail.com',
                appLicense: app.aboutOpenSourceContent,
                fbFanPageId: '100906232372556',
                instagramUsername: 'gdsc_nsysu',
                fbFanPageUrl: 'https://www.facebook.com/NSYSUGDSC',
                githubUrl: 'https://github.com/nsysu-code-club',
              ),
            ),
          ),
          DrawerMenuItem(
            icon: ApIcon.settings,
            title: ap.settings,
            onTap: () => _openPage(SettingPage()),
          ),
          if (!isLogin && userInfo != null)
            DrawerMenuItem(
              icon: Icons.login,
              title: ap.login,
              onTap: openLoginPage,
            ),
          if (_canPreview || userInfo != null) ...<Widget>[
            const DrawerDivider(),
            DrawerMenuItem(
              icon: ApIcon.powerSettingsNew,
              title: ap.logout,
              iconColor: colorScheme.error,
              onTap: () => _logout(session),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _logout(SchoolLoginSession session) async {
    final Future<void> signedOut = Future<void>.sync(session.logout);
    final int attempt = session.loginAttempt;
    setState(() {
      _failedLogoutAttempt = null;
      courseData = null;
      content = null;
    });
    if (!isTablet) Navigator.of(context).pop();
    await _finishLogout(signedOut, attempt);
  }

  Future<void> _finishLogout(Future<void> signedOut, int attempt) async {
    try {
      await signedOut;
      if (mounted && _failedLogoutAttempt == attempt) {
        setState(() => _failedLogoutAttempt = null);
      }
    } catch (error) {
      debugPrint('Logout cleanup failed: ${error.runtimeType}');
      if (mounted &&
          _session.loginAttempt == attempt &&
          _session.account.isEmpty) {
        setState(() => _failedLogoutAttempt = attempt);
      }
    }
  }

  Future<void> _retryLogout() async {
    if (_retryingLogout || _failedLogoutAttempt != _session.loginAttempt) {
      return;
    }
    final Future<void> signedOut = Future<void>.sync(_session.logout);
    final int attempt = _session.loginAttempt;
    setState(() {
      _retryingLogout = true;
      _failedLogoutAttempt = attempt;
    });
    await _finishLogout(signedOut, attempt);
    if (mounted) {
      setState(() => _retryingLogout = false);
    }
  }

  Widget _buildStudySection() {
    return DrawerMenuSection(
      icon: ApIcon.school,
      title: ap.courseInfo,
      initiallyExpanded: isStudyExpanded,
      onExpansionChanged: (bool value) {
        setState(() {
          isStudyExpanded = value;
        });
      },
      children: <DrawerSubMenuItem>[
        DrawerSubMenuItem(
          icon: ApIcon.classIcon,
          title: ap.course,
          onTap: () => _openPage(CoursePage(), needLogin: !_canPreview),
        ),
        DrawerSubMenuItem(
          icon: ApIcon.assignment,
          title: ap.score,
          onTap: () => _openPage(ScorePage(), needLogin: !_canPreview),
        ),
        DrawerSubMenuItem(
          icon: ApIcon.exitToApp,
          title: app.courseSelector,
          onTap: () async {
            final Uri uri = Uri.parse(Constants.courseSelectorUrl);
            if (uri.scheme == 'https') {
              final bool? shouldLaunch = await showDialog<bool>(
                context: context,
                builder: (BuildContext dialogContext) => AlertDialog(
                  title: Text(app.openingBrowserTitle),
                  content: Text(
                    '${app.openingBrowserContent}:\n'
                    '${Constants.courseSelectorUrl}',
                  ),
                  actions: <Widget>[
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: Text(app.optionCancel),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: Text(app.optionComfirm),
                    ),
                  ],
                ),
              );
              if (!mounted || shouldLaunch != true) return;
              PlatformUtil.instance.launchUrl(uri.toString());
            } else {
              UiUtil.instance.showToast(context, app.visitingUnSafeLink);
              debugPrint(
                'Attempted to launch an insecure URL: '
                '${Constants.courseSelectorUrl}',
              );
            }
          },
        ),
      ],
    );
  }

  Widget _buildSchoolNavigationSection() {
    return DrawerMenuSection(
      icon: ApIcon.navigation,
      title: ap.schoolNavigation,
      initiallyExpanded: isSchoolNavigationExpanded,
      onExpansionChanged: (bool value) {
        setState(() {
          isSchoolNavigationExpanded = value;
        });
      },
      children: <DrawerSubMenuItem>[
        DrawerSubMenuItem(
          icon: ApIcon.map,
          title: ap.schoolMap,
          onTap: () => _openPage(SchoolMapPage(), useCupertinoRoute: false),
        ),
      ],
    );
  }

  Future<void> _openPage(
    Widget page, {
    bool needLogin = false,
    bool useCupertinoRoute = true,
  }) async {
    if (!isTablet) Navigator.of(context).pop();
    if (needLogin && !isLogin) {
      UiUtil.instance.showToast(context, ap.notLoginHint);
    } else {
      if (isTablet) {
        setState(() => content = page);
      } else {
        if (useCupertinoRoute) {
          await Navigator.of(
            context,
          ).push(MaterialPageRoute<dynamic>(builder: (_) => page));
        } else {
          await Navigator.push(
            context,
            CupertinoPageRoute<dynamic>(builder: (_) => page),
          );
        }
        _loadCourseData();
        _checkLoginState();
      }
    }
  }

  List<Widget> _buildDashboardWidgets() {
    return <Widget>[
      const SizedBox(height: 16),
      if (_canPreview && (courseData?.courses.isNotEmpty ?? false))
        TodayScheduleCard(courseData: courseData!, onTap: () => onTabTapped(1))
      else
        _buildEmptyScheduleCard(),
    ];
  }

  Widget _buildEmptyScheduleCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: InkWell(
          onTap: () {
            if (_canPreview) {
              onTabTapped(1);
            } else {
              openLoginPage();
            }
          },
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.today_rounded,
                  size: 32,
                  color: Theme.of(context).colorScheme.outline,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    !_canPreview
                        ? ap.notLogin
                        : courseData == null
                        ? app.courseNotLoaded
                        : ap.courseEmpty,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: Theme.of(context).colorScheme.outline,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _loadCourseData() {
    if (!mounted) return;
    setState(_readCourseData);
  }

  Future<void> openDesktopWebViewPage(
    String url, {
    required String title,
  }) async {
    final Webview webView = await WebviewWindow.create(
      configuration: CreateConfiguration(title: title),
    );
    webView.launch(url);
  }
}
