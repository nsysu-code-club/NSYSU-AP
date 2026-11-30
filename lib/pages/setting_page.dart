import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/account_course_cache.dart';
import 'package:nsysu_ap/utils/course_reminders.dart';
import 'package:nsysu_ap/utils/school_login_session.dart';
import 'package:nsysu_ap/widgets/app_language_setting_item.dart';
import 'package:nsysu_ap/widgets/course_reminder_picker.dart';
import 'package:nsysu_ap/widgets/share_data_widget.dart';
import 'package:package_info_plus/package_info_plus.dart';

class SettingPage extends StatefulWidget {
  static const String routerName = '/setting';

  @override
  SettingPageState createState() => SettingPageState();
}

class SettingPageState extends State<SettingPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  bool displayPicture = true;

  String appVersion = '1.0.0';
  String buildNumber = '1';

  @override
  void initState() {
    super.initState();
    AnalyticsUtil.instance.setCurrentScreen('SettingPage', 'setting_page.dart');
    _getPreference();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final SchoolLoginSession session = ShareDataWidget.of(
      context,
    )!.data.loginSession;
    final int attempt = session.loginAttempt;
    final String notifyTag = session.isAuthenticated
        ? AccountCourseCache.tag(
            session.account,
            AccountCourseCache.currentSemester,
          )
        : 'signed-out';
    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(title: Text(ap.settings)),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SettingTitle(
              text: ap.notificationItem,
              icon: Icons.notifications_outlined,
            ),
            SettingCard(
              children: <Widget>[
                SettingItem(
                  text: ap.courseNotify,
                  subText: ap.courseNotifySubTitle,
                  icon: Icons.notifications_outlined,
                  onTap: () => showCourseReminderPicker(
                    context,
                    session: session,
                    tag: notifyTag,
                    isCurrent: () =>
                        mounted &&
                        session.isAuthenticated &&
                        session.isCurrentAttempt(attempt),
                  ),
                ),
                SettingItem(
                  text: ap.cancelAllNotify,
                  subText: ap.cancelAllNotifySubTitle,
                  icon: Icons.notifications_off_outlined,
                  onTap: _clearAllNotifications,
                ),
              ],
            ),
            SettingTitle(text: ap.otherSettings, icon: Icons.tune_outlined),
            SettingCard(
              children: <Widget>[
                SettingSwitch(
                  text: ap.headPhotoSetting,
                  subText: ap.headPhotoSettingSubTitle,
                  icon: Icons.person_outline,
                  value: displayPicture,
                  onChanged: (bool b) {
                    setState(() {
                      displayPicture = !displayPicture;
                    });
                    PreferenceUtil.instance.setBool(
                      Constants.prefDisplayPicture,
                      displayPicture,
                    );
                  },
                ),
                AppLanguageSettingItem(
                  preferenceCode: ShareDataWidget.of(
                    context,
                  )!.data.languagePreference,
                  onChanged: ShareDataWidget.of(context)!.data.loadLanguage,
                ),
                ChangeThemeModeItem(
                  onChange: (ThemeMode themeMode) {
                    ShareDataWidget.of(context)!.data.loadTheme(themeMode);
                  },
                ),
                ChangeIconStyleItem(
                  onChange: (String code) {
                    ShareDataWidget.of(context)!.data.update();
                  },
                ),
                ChangeThemeColorItem(
                  onChanged: (Color color) {
                    final int index = ApTheme.themeColors.indexWhere(
                      (ThemeColor tc) =>
                          tc.color.toARGB32() == color.toARGB32(),
                    );
                    final int newIndex = (index != -1)
                        ? index
                        : ApTheme.customColorIndex;
                    final Color? newCustomColor = (index != -1) ? null : color;
                    ShareDataWidget.of(
                      context,
                    )!.data.loadThemeColor(newIndex, newCustomColor);
                    ApTheme.of(context).saveSettings(
                      index: newIndex,
                      customColor: newCustomColor,
                    );
                  },
                ),
              ],
            ),
            SettingTitle(text: ap.otherInfo, icon: Icons.info_outline),
            SettingCard(
              children: <Widget>[
                SettingItem(
                  text: ap.feedback,
                  subText: ap.feedbackViaFacebook,
                  icon: Icons.feedback_outlined,
                  isExternalLink: true,
                  onTap: () {
                    ApUtils.launchFbFansPage(context, Constants.fansPageId);
                    AnalyticsUtil.instance.logEvent('feedback_click');
                  },
                ),
                SettingInfoItem(
                  text: ap.appVersion,
                  icon: Icons.info_outline,
                  value: 'v$appVersion ($buildNumber)',
                ),
              ],
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Future<void> _clearAllNotifications() async {
    final NotificationUtil notifications = NotificationUtil.instance;
    if (!notifications.isSupport) {
      UiUtil.instance.showToast(context, ap.platformError);
      return;
    }
    try {
      await CourseReminders.clearAll(notifications);
      if (mounted) UiUtil.instance.showToast(context, ap.cancelNotifySuccess);
    } catch (_) {
      if (mounted) UiUtil.instance.showToast(context, ap.somethingError);
    }
  }

  Future<void> _getPreference() async {
    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() {
      appVersion = packageInfo.version;
      buildNumber = packageInfo.buildNumber;
      displayPicture = PreferenceUtil.instance.getBool(
        Constants.prefDisplayPicture,
        true,
      );
    });
  }
}
