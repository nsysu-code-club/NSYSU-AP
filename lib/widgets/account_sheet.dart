import 'dart:typed_data';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';
import 'package:nsysu_ap/utils/app_localizations.dart';

class AccountSheet extends StatelessWidget {
  final UserInfo? userInfo;
  final bool displayPicture;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenAbout;
  final VoidCallback onLogout;

  const AccountSheet({
    super.key,
    required this.userInfo,
    required this.displayPicture,
    required this.onOpenProfile,
    required this.onOpenSettings,
    required this.onOpenAbout,
    required this.onLogout,
  });

  static Future<void> show({
    required BuildContext context,
    required UserInfo? userInfo,
    required bool displayPicture,
    required VoidCallback onOpenProfile,
    required VoidCallback onOpenSettings,
    required VoidCallback onOpenAbout,
    required VoidCallback onLogout,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: Theme.of(context).colorScheme.surface,
      constraints: const BoxConstraints(maxWidth: 540),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (BuildContext sheetContext) {
        return AccountSheet(
          userInfo: userInfo,
          displayPicture: displayPicture,
          onOpenProfile: () {
            Navigator.of(sheetContext).pop();
            onOpenProfile();
          },
          onOpenSettings: () {
            Navigator.of(sheetContext).pop();
            onOpenSettings();
          },
          onOpenAbout: () {
            Navigator.of(sheetContext).pop();
            onOpenAbout();
          },
          onLogout: () {
            Navigator.of(sheetContext).pop();
            onLogout();
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String name = userInfo?.name?.trim() ?? '';
    final String details = <String>[
      if (userInfo?.id case final String id when id.isNotEmpty) id,
      if (userInfo?.department case final String dept when dept.isNotEmpty)
        dept,
    ].join(' · ');
    final Uint8List? picture = displayPicture ? userInfo?.pictureBytes : null;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 12, bottom: 4),
                decoration: BoxDecoration(
                  color: colors.onSurfaceVariant.withAlpha(77),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Text(
                app.accountSheetTitle,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface,
                ),
              ),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: CircleAvatar(
                backgroundColor: colors.secondaryContainer,
                foregroundColor: colors.onSecondaryContainer,
                foregroundImage: picture != null && picture.isNotEmpty
                    ? MemoryImage(picture)
                    : null,
                child: ExcludeSemantics(
                  child: name.isEmpty
                      ? Icon(ApIcon.person)
                      : Text(name.characters.first),
                ),
              ),
              title: Text(name.isEmpty ? ap.userInfo : name),
              subtitle: details.isEmpty ? null : Text(details),
              trailing: Icon(ApIcon.chevronRight),
              onTap: onOpenProfile,
            ),
            const Divider(height: 1, indent: 20, endIndent: 20),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: Icon(ApIcon.settings),
              title: Text(ap.settings),
              trailing: Icon(ApIcon.chevronRight),
              onTap: onOpenSettings,
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: Icon(ApIcon.face),
              title: Text(ap.about),
              trailing: Icon(ApIcon.chevronRight),
              onTap: onOpenAbout,
            ),
            const Divider(height: 1, indent: 20, endIndent: 20),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: Icon(ApIcon.powerSettingsNew),
              title: Text(ap.logout),
              iconColor: colors.error,
              textColor: colors.error,
              onTap: onLogout,
            ),
          ],
        ),
      ),
    );
  }
}
