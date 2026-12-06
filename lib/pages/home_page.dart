import 'package:ap_common/ap_common.dart';
import 'package:ap_common_firebase/ap_common_firebase.dart';
import 'package:ap_common_plugin/ap_common_plugin.dart';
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
import 'package:nsysu_ap/utils/app_localizations.dart';
import 'package:nsysu_ap/utils/enroll_certificate/enroll_certificate_cache.dart';
import 'package:nsysu_ap/utils/enroll_certificate/enrollment_certificate_session.dart';
import 'package:nsysu_ap/utils/enroll_certificate/registration_cookie_store.dart';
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
      _loadCourseData();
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HomePageScaffold(
      key: _homeKey,
      isLogin: isLogin,
      state: state,
      title: app.appName,
      content: content,
      actions: <Widget>[
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: app.refreshAnnouncements,
          onPressed: state == HomeState.loading ? null : _refreshAnnouncements,
        ),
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

  Future<void> _refreshAnnouncements() async {
    setState(() => state = HomeState.loading);
    await _getAllAnnouncement();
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

  Future<void> _checkLoginState() async {
    if (!mounted) return;
    if (isLogin) {
      _homeKey.currentState!.hideSnackBar();
    } else {
      _homeKey.currentState!
          .showSnackBar(
            text: ap.notLogin,
            actionText: ap.login,
            onSnackBarTapped: openLoginPage,
          )
          ?.closed
          .then((SnackBarClosedReason reason) {
            _checkLoginState();
          });
    }
  }

  Future<void> _login() async {
    final String username = PreferenceUtil.instance
        .getString(Constants.prefUsername, '')
        .toUpperCase();
    final String password = PreferenceUtil.instance.getStringSecurity(
      Constants.prefPassword,
      '',
    );
    final ApiResult<GeneralResponse> result = await SelcrsHelper.instance.login(
      username: username,
      password: password,
    );
    if (!mounted) return;
    switch (result) {
      case ApiSuccess<GeneralResponse>():
        _homeKey.currentState!.showBasicHint(text: ap.loginSuccess);
        setState(() {
          ShareDataWidget.of(context)!.data.isLogin = true;
        });
        ShareDataWidget.of(context)!.data.getUserInfo();
        _loadCourseData();
      case ApiError<GeneralResponse>(:final GeneralResponse response):
        if (response.statusCode == 400) {
          _homeKey.currentState!.showBasicHint(text: ap.loginFail);
        } else if (response.statusCode == 401) {
          UiUtil.instance.showToast(context, app.pleaseConfirmForm);
          Utils.openConfirmForm(context, mounted: mounted, username: username);
        } else {
          _homeKey.currentState!.showBasicHint(text: ap.unknownError);
        }
      case ApiFailure<GeneralResponse>(:final DioException exception):
        _homeKey.currentState!.showBasicHint(text: exception.i18nMessage!);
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
    final bool? result = await Navigator.of(
      context,
    ).push(MaterialPageRoute<bool>(builder: (_) => LoginPage()));
    if (result ?? false) {
      if (state != HomeState.finish) {
        _getAllAnnouncement();
      }
      if (!mounted) return;
      ShareDataWidget.of(context)!.data.isLogin = true;
      ShareDataWidget.of(context)!.data.getUserInfo();
      _homeKey.currentState!.hideSnackBar();
    } else {
      _checkLoginState();
    }
  }

  Widget _buildDrawer() {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return MediaQuery.removePadding(
      context: context,
      removeLeft: true,
      removeRight: true,
      child: ApDrawer(
        userInfo: userInfo,
        displayPicture: PreferenceUtil.instance.getBool(
          Constants.prefDisplayPicture,
          true,
        ),
        onTapHeader: () {
          if (isLogin) {
            if (userInfo != null) {
              ApUtils.pushCupertinoStyle(
                context,
                UserInfoPage(userInfo: userInfo!),
              );
            }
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
          if (isLogin) ...<Widget>[
            const DrawerDivider(),
            DrawerMenuItem(
              icon: ApIcon.powerSettingsNew,
              title: ap.logout,
              iconColor: colorScheme.error,
              onTap: () async {
                final String activeUsername = SelcrsHelper.instance.username
                    .trim();
                final String username = activeUsername.isNotEmpty
                    ? activeUsername
                    : PreferenceUtil.instance
                          .getString(Constants.prefUsername, '')
                          .trim();
                // Revoke active pages before the first await, then drain any
                // write already in progress before removing account data.
                final Future<void> enrollmentStopped =
                    EnrollmentCertificateSession.cancelAll();
                final Future<void> cookiesCleared =
                    RegistrationCookieStore.clear(
                      beforeClear: () => enrollmentStopped,
                    );
                SelcrsHelper.instance.logout();
                GraduationHelper.instance.logout();
                TuitionHelper.instance.logout();
                setState(() {
                  ShareDataWidget.of(context)!.data.isLogin = false;
                  ShareDataWidget.of(context)!.data.userInfo = null;
                  courseData = null;
                  content = null;
                });
                await PreferenceUtil.instance.setBool(
                  Constants.prefAutoLogin,
                  false,
                );
                await enrollmentStopped;
                await cookiesCleared;
                await _clearEnrollmentCertificateCache(username);
                await ApCommonPlugin.clearCourseWidget();
                if (!mounted) return;
                if (!isTablet) {
                  Navigator.of(context).pop();
                }
                _checkLoginState();
              },
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _clearEnrollmentCertificateCache(String username) async {
    if (username.isEmpty) return;

    try {
      await EnrollCertificateCache(username: username).clear();
    } on Exception catch (error) {
      debugPrint(
        'Failed to clear enrollment certificate cache during logout: '
        '${error.runtimeType}',
      );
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
      if (courseData?.courses.isNotEmpty ?? false)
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

  Future<void> _loadCourseData() async {
    if (!mounted) return;
    final CourseData? cached = CourseData.load(
      PreferenceUtil.instance.getString(
        ApConstants.currentSemesterCode,
        ApConstants.semesterLatest,
      ),
    );
    // Replace rather than keep the previous value: a missing cache (e.g.
    // right after a semester rollover) should not leave last semester's
    // timetable on screen, and an intentionally empty timetable is kept so
    // the card can say "no courses" instead of "not loaded".
    setState(() => courseData = cached);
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
