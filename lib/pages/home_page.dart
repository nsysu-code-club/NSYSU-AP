import 'package:ap_common/ap_common.dart';
import 'package:ap_common_firebase/ap_common_firebase.dart';
import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nsysu_ap/app.dart';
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
import 'package:nsysu_ap/utils/enroll_certificate/enroll_certificate_cache.dart';
import 'package:nsysu_ap/utils/enroll_certificate/enrollment_certificate_session.dart';
import 'package:nsysu_ap/utils/enroll_certificate/registration_cookie_store.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/utils/utils.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';
import 'package:package_info_plus/package_info_plus.dart';

class HomePage extends StatefulWidget {
  static const String routerName = '/home';

  @override
  HomePageState createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
  final GlobalKey<HomePageScaffoldState> _homeKey =
      GlobalKey<HomePageScaffoldState>();

  bool get isTablet => MediaQuery.of(context).size.shortestSide > 680;

  HomeState state = HomeState.loading;

  bool get isLogin => ShareDataWidget.of(context)?.data.isLogin ?? false;

  UserInfo? get userInfo => ShareDataWidget.of(context)?.data.userInfo;

  Widget? content;

  List<Announcement> announcements = <Announcement>[];

  CourseData? courseData;
  String? _courseAccount;
  bool _courseWidgetInitialized = false;
  // Keep account cleanup failures across sign-ins. True while retrying.
  final Map<String, bool> _accountCleanupRetries = <String, bool>{};
  int? _failedDeviceCleanupAttempt;

  int? _confirmationAttempt;
  bool _openingConfirmation = false;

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
    Future<void>.microtask(() async {
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          systemNavigationBarContrastEnforced: true,
          systemNavigationBarColor: Colors.transparent,
        ),
      );
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      _getAllAnnouncement();
      if (PreferenceUtil.instance.getBool(Constants.prefAutoLogin, false)) {
        _login();
      } else {
        _checkLoginState();
      }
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
  void dispose() {
    AccountCourseCache.changes.removeListener(_loadCourseData);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final MyAppState appState = ShareDataWidget.of(context)!.data;
    final String? account = appState.isLogin
        ? appState.loginSession.account
        : null;
    if (_courseWidgetInitialized && account == _courseAccount) return;
    _courseWidgetInitialized = true;
    _courseAccount = account;
    courseData = account == null
        ? null
        : AccountCourseCache.loadCurrent(account);
    AccountCourseCache.showCurrentWidget(
      courseData,
      isCurrent: () =>
          mounted &&
          (appState.isLogin ? appState.loginSession.account : null) == account,
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget scaffold = HomePageScaffold(
      key: _homeKey,
      isLogin: isLogin,
      state: state,
      title: app.appName,
      content: content,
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
      dashboardWidgets: _buildDashboardWidgets(),
      announcements: announcements,
      onTabTapped: onTabTapped,
      bottomNavigationBarItems: <NavigationDestination>[
        NavigationDestination(icon: Icon(ApIcon.directionsBus), label: ap.bus),
        NavigationDestination(icon: Icon(ApIcon.classIcon), label: ap.course),
        NavigationDestination(icon: Icon(ApIcon.assignment), label: ap.score),
      ],
    );
    final Widget home = _withConfirmationAction(scaffold);
    final SchoolLoginSession session = ShareDataWidget.of(
      context,
    )!.data.loginSession;
    final String? pendingAccount = _accountCleanupRetries.keys
        .where((String account) => account != session.account)
        .firstOrNull;
    final int? deviceAttempt =
        session.account.isEmpty &&
            _failedDeviceCleanupAttempt == session.loginAttempt
        ? _failedDeviceCleanupAttempt
        : null;
    if (pendingAccount == null && deviceAttempt == null) return home;
    return Column(
      children: <Widget>[
        Expanded(child: home),
        SafeArea(
          top: false,
          child: MaterialBanner(
            content: Text(app.logoutCleanupFailed),
            actions: <Widget>[
              TextButton(
                onPressed:
                    _accountCleanupRetries[pendingAccount] == true &&
                        deviceAttempt == null
                    ? null
                    : () =>
                          _retryCleanup(session, pendingAccount, deviceAttempt),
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
        if (isLogin) {
          await Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => CoursePage()));
          _loadCourseData();
        } else {
          UiUtil.instance.showToast(context, ap.notLoginHint);
        }
      case 2:
        if (isLogin) {
          ApUtils.pushCupertinoStyle(context, ScorePage());
        } else {
          UiUtil.instance.showToast(context, ap.notLoginHint);
        }
    }
  }

  Future<void> _getAllAnnouncement() async {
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

  Widget _withConfirmationAction(Widget home) {
    final int? attempt = _confirmationAttempt;
    final SchoolLoginSession session = ShareDataWidget.of(
      context,
    )!.data.loginSession;
    if (attempt == null ||
        !session.isCurrentAttempt(attempt) ||
        ModalRoute.isCurrentOf(context) != true) {
      return home;
    }
    return Column(
      children: <Widget>[
        Expanded(child: home),
        SafeArea(
          top: false,
          child: MaterialBanner(
            content: Text(app.pleaseConfirmForm),
            actions: <Widget>[
              TextButton(
                onPressed: _openingConfirmation
                    ? null
                    : () async {
                        if (!mounted ||
                            _openingConfirmation ||
                            !session.isCurrentAttempt(attempt)) {
                          return;
                        }
                        setState(() => _openingConfirmation = true);
                        try {
                          await Utils.openConfirmForm(
                            context,
                            username: session.account,
                            isCurrentAttempt: () =>
                                session.isCurrentAttempt(attempt),
                          );
                        } finally {
                          if (mounted) {
                            setState(() => _openingConfirmation = false);
                          }
                        }
                      },
                child: Text(ap.confirm),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _checkLoginState() async {
    if (!mounted) return;
    final SchoolLoginSession session = ShareDataWidget.of(
      context,
    )!.data.loginSession;
    final int? confirmation = _confirmationAttempt;
    if (isLogin ||
        session.progress != SchoolLoginProgress.idle ||
        (confirmation != null && session.isCurrentAttempt(confirmation))) {
      _homeKey.currentState!.hideSnackBar();
    } else {
      _homeKey.currentState!.showSnackBar(
        text: ap.notLogin,
        actionText: ap.login,
        onSnackBarTapped: openLoginPage,
      );
    }
  }

  Future<void> _login() async {
    final MyAppState appState = ShareDataWidget.of(context)!.data;
    final SchoolLoginSession session = appState.loginSession;
    final ModalRoute<dynamic>? route = ModalRoute.of(context);
    final Future<ApiResult<GeneralResponse>?> login = session.restore(
      loadProfile: appState.getUserInfo,
    );
    final int attempt = session.loginAttempt;
    final ApiResult<GeneralResponse>? result = await login;
    if (!mounted || !session.isCurrentAttempt(attempt)) return;
    if (result case ApiError<GeneralResponse>(
      response: GeneralResponse(statusCode: 401),
    )) {
      _homeKey.currentState?.hideSnackBar();
      setState(() => _confirmationAttempt = attempt);
      return;
    }
    if (route?.isCurrent != true) return;
    switch (result) {
      case ApiSuccess<GeneralResponse>():
        _homeKey.currentState!.hideSnackBar();
      case ApiError<GeneralResponse>(:final GeneralResponse response):
        if (response.statusCode == 400) {
          _homeKey.currentState!.showBasicHint(text: ap.loginFail);
        } else {
          _homeKey.currentState!.showBasicHint(text: ap.unknownError);
        }
      case ApiFailure<GeneralResponse>(:final DioException exception):
        _homeKey.currentState!.showBasicHint(
          text: exception.i18nMessage ?? ap.unknownError,
        );
      case null:
        break;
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
    _homeKey.currentState!.hideSnackBar();
    final bool? result = await Navigator.of(
      context,
    ).push(MaterialPageRoute<bool>(builder: (_) => LoginPage()));
    if (result ?? false) {
      if (state != HomeState.finish) {
        _getAllAnnouncement();
      }
      if (!mounted) return;
      _homeKey.currentState!.hideSnackBar();
    } else {
      _checkLoginState();
    }
  }

  Widget _buildDrawer() {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final SchoolLoginSession session = ShareDataWidget.of(
      context,
    )!.data.loginSession;
    // ApDrawer labels a null profile as signed out. Show only the verified
    // account and a status label until the school supplies its profile.
    final UserInfo? header =
        session.profile ??
        (session.isAuthenticated
            ? UserInfo(
                id: session.account,
                name: ap.userInfo,
                department:
                    session.progress == SchoolLoginProgress.loadingProfile
                    ? ap.loading
                    : ap.noData,
              )
            : null);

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
          if (session.profile != null || session.isAuthenticated) {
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
                if (isLogin) _loadCourseData();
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
          if (isLogin || userInfo != null) ...<Widget>[
            const DrawerDivider(),
            DrawerMenuItem(
              icon: ApIcon.powerSettingsNew,
              title: ap.logout,
              iconColor: colorScheme.error,
              onTap: () => _logout(session.account),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _logout(String account) async {
    final SchoolLoginSession session = ShareDataWidget.of(
      context,
    )!.data.loginSession;
    final String username = account.isNotEmpty
        ? account
        : PreferenceUtil.instance.getString(Constants.prefUsername, '').trim();
    final Future<void> enrollmentStopped =
        EnrollmentCertificateSession.cancelAll();
    final Future<void> device = _clearDeviceLogin(session, enrollmentStopped);
    final Future<void> owner = _clearAccountData(username, enrollmentStopped);
    setState(() {
      _accountCleanupRetries.remove(username);
      _failedDeviceCleanupAttempt = null;
      courseData = null;
      content = null;
    });
    if (!isTablet) Navigator.of(context).pop();
    _checkLoginState();
    await Future.wait<void>(<Future<void>>[device, owner]);
  }

  Future<void> _clearDeviceLogin(
    SchoolLoginSession session,
    Future<void> enrollmentStopped,
  ) async {
    final Future<void> signedOut = Future<void>.sync(session.logout);
    final int attempt = session.loginAttempt;
    try {
      await Future.wait<void>(<Future<void>>[
        signedOut,
        enrollmentStopped,
        RegistrationCookieStore.clear(
          beforeClear: () => enrollmentStopped.catchError((Object _) {}),
        ),
        AccountCourseCache.showCurrentWidget(
          null,
          isCurrent: () =>
              session.loginAttempt == attempt && session.account.isEmpty,
        ),
        Future<void>.sync(() => GraduationHelper.instance.logout()),
        Future<void>.sync(() => TuitionHelper.instance.logout()),
      ]);
    } catch (error) {
      debugPrint('Device logout cleanup failed: ${error.runtimeType}');
      if (mounted &&
          session.loginAttempt == attempt &&
          session.account.isEmpty) {
        setState(() => _failedDeviceCleanupAttempt = attempt);
      }
    }
  }

  Future<void> _clearAccountData(
    String account,
    Future<void> enrollmentStopped,
  ) async {
    if (account.isEmpty) return;
    try {
      await Future.wait<void>(<Future<void>>[
        AccountCourseCache.clearOfficialForAccount(account),
        enrollmentStopped.whenComplete(
          () => EnrollCertificateCache(username: account).clear(),
        ),
      ]);
      if (mounted && _accountCleanupRetries.containsKey(account)) {
        setState(() => _accountCleanupRetries.remove(account));
      }
    } catch (error) {
      debugPrint('Account logout cleanup failed: ${error.runtimeType}');
      if (mounted) setState(() => _accountCleanupRetries[account] = false);
    }
  }

  Future<void> _retryCleanup(
    SchoolLoginSession session,
    String? account,
    int? deviceAttempt,
  ) async {
    final bool retryOwner =
        account != null &&
        account != session.account &&
        _accountCleanupRetries[account] == false;
    final bool retryDevice =
        deviceAttempt != null &&
        session.account.isEmpty &&
        deviceAttempt == session.loginAttempt &&
        deviceAttempt == _failedDeviceCleanupAttempt;
    if (!retryOwner && !retryDevice) return;
    setState(() {
      if (retryOwner) _accountCleanupRetries[account] = true;
      if (retryDevice) _failedDeviceCleanupAttempt = null;
    });
    // Old account files can be removed while a different user is signed in.
    // Only the original signed-out attempt may retry device-wide operations.
    final Future<void> stopped = retryDevice
        ? EnrollmentCertificateSession.cancelAll()
        : Future<void>.value();
    await Future.wait<void>(<Future<void>>[
      if (retryDevice) _clearDeviceLogin(session, stopped),
      if (retryOwner) _clearAccountData(account, stopped),
    ]);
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
          onTap: () => _openPage(CoursePage(), needLogin: true),
        ),
        DrawerSubMenuItem(
          icon: ApIcon.assignment,
          title: ap.score,
          onTap: () => _openPage(ScorePage(), needLogin: true),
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
      if (isLogin && (courseData?.courses.isNotEmpty ?? false))
        TodayScheduleCard(
          courseData: courseData!,
          onTap: () async {
            if (isLogin) {
              await Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => CoursePage()));
              _loadCourseData();
            }
          },
        )
      else
        _buildEmptyScheduleCard(),
    ];
  }

  Widget _buildEmptyScheduleCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: InkWell(
          onTap: () async {
            if (isLogin) {
              await Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => CoursePage()));
              _loadCourseData();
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
                    !isLogin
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
    final MyAppState appState = ShareDataWidget.of(context)!.data;
    final String? account = appState.isLogin
        ? appState.loginSession.account
        : null;
    setState(() {
      _courseAccount = account;
      courseData = account == null
          ? null
          : AccountCourseCache.loadCurrent(account);
    });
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
