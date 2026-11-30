import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/foundation.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/preference_writes.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

enum SchoolLoginProgress { idle, authenticating, loadingProfile }

enum SchoolLoginPreferenceChange {
  enableRememberPassword,
  disableRememberPassword,
  disableAutoLogin,
}

/// A saved profile may be displayed while school authentication is pending.
/// Only a successful login on the current client grants access to school APIs.
class SchoolLoginSession extends ChangeNotifier {
  SchoolLoginSession(
    this._preferences, {
    required Future<void> Function(String account) adoptLegacyCourses,
    SelcrsHelper Function()? newClient,
  }) : _adoptLegacyCourses = adoptLegacyCourses,
       _newClient = newClient ?? SelcrsHelper.startSession;

  final PreferenceUtil _preferences;
  final Future<void> Function(String account) _adoptLegacyCourses;
  final SelcrsHelper Function() _newClient;
  SelcrsHelper? _client;
  String _account = '';
  bool _isAuthenticated = false;
  bool _saveProfile = false;
  bool _restoreRevoked = false;
  bool _rememberPasswordRevoked = false;
  Future<void>? _preferenceWrite;
  SchoolLoginPreferenceChange? _pendingPreferenceChange;
  bool _hasLiveProfile = false;
  int _loginAttempt = 0;
  SchoolLoginProgress _progress = SchoolLoginProgress.idle;
  UserInfo? _profile;
  int _profileRevision = 0;
  Future<void> _writes = Future<void>.value();

  bool get isAuthenticated => _isAuthenticated;
  SelcrsHelper? get authenticatedClient => _isAuthenticated ? _client : null;
  UserInfo? get profile => _profile;
  String get account => _account;
  bool get hasLiveProfile => _hasLiveProfile;
  int get loginAttempt => _loginAttempt;
  bool isCurrentAttempt(int attempt) =>
      _client != null && attempt == _loginAttempt;
  SchoolLoginProgress get progress => _progress;
  bool get autoLoginRevoked => _restoreRevoked;
  SchoolLoginPreferenceChange? get pendingPreferenceChange =>
      _pendingPreferenceChange;
  Future<void>? get preferenceWrite => _preferenceWrite;

  String get rememberedPassword {
    if (_rememberPasswordRevoked ||
        !_preferences.getBool(Constants.prefRememberPassword, true)) {
      return '';
    }
    try {
      return _preferences.getStringSecurity(Constants.prefPassword, '');
    } catch (error) {
      debugPrint('Could not read remembered login: ${error.runtimeType}');
      return '';
    }
  }

  /// Restores the snapshot and returns the login result as soon as the school
  /// responds. [loadProfile] can supply the app's normal refresh handling.
  Future<ApiResult<GeneralResponse>?> restore({
    Future<void> Function()? loadProfile,
  }) async {
    if (_restoreRevoked ||
        !_preferences.getBool(Constants.prefAutoLogin, false)) {
      return null;
    }
    final String username = _preferences.getString(Constants.prefUsername, '');
    final String password = rememberedPassword;
    if (username.isEmpty || password.isEmpty) return null;
    return _login(
      username,
      password,
      automatic: true,
      loadProfile: loadProfile ?? refreshProfile,
      autoLogin: true,
      rememberPassword: true,
    );
  }

  /// Verifies the submitted credentials. Supplying [loadProfile] keeps the
  /// subsequent refresh running when the login page closes.
  Future<ApiResult<GeneralResponse>?> login({
    required String username,
    required String password,
    required bool autoLogin,
    required bool rememberPassword,
    Future<void> Function()? loadProfile,
  }) => _login(
    username,
    password,
    automatic: false,
    loadProfile: loadProfile,
    autoLogin: autoLogin,
    rememberPassword: rememberPassword,
  );

  Future<ApiResult<GeneralResponse>?> _login(
    String username,
    String password, {
    required bool automatic,
    required Future<void> Function()? loadProfile,
    required bool autoLogin,
    required bool rememberPassword,
  }) async {
    final String account = username.trim().toUpperCase();
    final SelcrsHelper client = _newClient();
    final int attempt = ++_loginAttempt;
    _client = client;
    _account = account;
    _saveProfile = autoLogin;
    _isAuthenticated = false;
    _hasLiveProfile = false;
    _profile = automatic ? _readProfile(account) : null;
    _progress = loadProfile == null
        ? SchoolLoginProgress.idle
        : SchoolLoginProgress.authenticating;
    notifyListeners();
    if (!isCurrentAttempt(attempt)) return null;

    try {
      if (!automatic) {
        await _write(() async {
          if (!isCurrentAttempt(attempt)) return;
          // Keep an existing opt-in for this account while a retry is pending.
          // Replacement credentials are saved only after school verification.
          if (!autoLogin || _savedAccount != account) await _forgetSnapshot();
        });
        if (!isCurrentAttempt(attempt)) return null;
      }
      final ApiResult<GeneralResponse> result = await client.login(
        username: account,
        password: password,
      );
      if (!isCurrentAttempt(attempt)) return null;
      if (result is ApiSuccess<GeneralResponse>) {
        // Reserve the verified owner before a later sign-in can claim the data.
        try {
          await _adoptLegacyCourses(account);
        } catch (error) {
          // The same owner can retry on their next verified login.
          debugPrint('Could not migrate saved courses: ${error.runtimeType}');
        }
        if (!isCurrentAttempt(attempt)) return null;
        if (!automatic) {
          await _write(() async {
            final bool remember = rememberPassword || autoLogin;
            final List<Future<void> Function()>
            updates = <Future<void> Function()>[
              // A stopped account change must never leave mixed credentials.
              if (_savedAccount != account || !remember)
                () => _removePreference(Constants.prefPassword),
              () => PreferenceWrites.setString(
                _preferences,
                Constants.prefUsername,
                account,
              ),
              () => PreferenceWrites.setBool(
                _preferences,
                Constants.prefRememberPassword,
                remember,
              ),
              if (remember)
                () => PreferenceWrites.setStringSecurity(
                  _preferences,
                  Constants.prefPassword,
                  password,
                ),
              () => _preferences.setBool(Constants.prefIsOfflineLogin, false),
              () => PreferenceWrites.setBool(
                _preferences,
                Constants.prefAutoLogin,
                autoLogin,
              ),
            ];
            for (final Future<void> Function() update in updates) {
              if (!isCurrentAttempt(attempt)) return;
              await update();
            }
          });
          if (!isCurrentAttempt(attempt)) return null;
        }
        if (!automatic) {
          _restoreRevoked = !autoLogin;
          _rememberPasswordRevoked = !(rememberPassword || autoLogin);
        }
        _isAuthenticated = true;
        if (loadProfile != null) _progress = SchoolLoginProgress.loadingProfile;
        notifyListeners();
        if (loadProfile != null &&
            isCurrentAttempt(attempt) &&
            _progress == SchoolLoginProgress.loadingProfile) {
          unawaited(_loadProfile(attempt, loadProfile));
        }
      }
      return isCurrentAttempt(attempt) ? result : null;
    } finally {
      if (isCurrentAttempt(attempt) &&
          _progress == SchoolLoginProgress.authenticating) {
        _finishProgress();
      }
    }
  }

  String get _savedAccount =>
      _preferences.getString(Constants.prefUsername, '').trim().toUpperCase();

  Future<void> _loadProfile(
    int attempt,
    Future<void> Function() loadProfile,
  ) async {
    final int startingRevision = _profileRevision;
    try {
      await loadProfile();
    } catch (error) {
      debugPrint('Could not refresh profile: ${error.runtimeType}');
    } finally {
      // A later refresh owns the loading indicator until its request settles.
      if (isCurrentAttempt(attempt) && _profileRevision == startingRevision) {
        _finishProgress();
      }
    }
  }

  void _finishProgress() {
    if (_progress == SchoolLoginProgress.idle) return;
    _progress = SchoolLoginProgress.idle;
    notifyListeners();
  }

  UserInfo? _decodeSavedProfile() {
    final String raw = _preferences.getStringSecurity(
      Constants.prefAutoLoginProfile,
      '',
    );
    if (raw.isEmpty) return null;
    final UserInfo data = UserInfo.fromRawJson(raw);
    if (data.id.trim().isEmpty) throw const FormatException('Missing account');
    return data;
  }

  bool _isMalformed(Object error) =>
      error is FormatException || error is TypeError || error is ArgumentError;

  UserInfo? _readProfile(String account) {
    try {
      final UserInfo? data = _decodeSavedProfile();
      return data?.id.trim().toUpperCase() == account ? data : null;
    } catch (error) {
      debugPrint('Could not read saved profile: ${error.runtimeType}');
      if (_isMalformed(error)) unawaited(_write(_removeMalformedProfile));
      return null;
    }
  }

  Future<void> _removeMalformedProfile() async {
    // An earlier, queued write may already have repaired the stored value.
    try {
      _decodeSavedProfile();
    } catch (error) {
      if (!_isMalformed(error)) rethrow;
      await _removePreference(Constants.prefAutoLoginProfile);
    }
  }

  Future<ApiResult<UserInfo>?> refreshProfile() => _updateProfile();

  Future<ApiResult<UserInfo>?> changeEmail({
    required String newEmail,
    required String account,
    required int attempt,
  }) async {
    if (!hasLiveProfile ||
        !isCurrentAttempt(attempt) ||
        account.trim().toUpperCase() != _account) {
      return null;
    }
    return _updateProfile(newEmail: newEmail);
  }

  Future<ApiResult<UserInfo>?> _updateProfile({String? newEmail}) async {
    final SelcrsHelper? client = _client;
    if (!_isAuthenticated || client == null) return null;
    final int attempt = _loginAttempt;
    final int revision = ++_profileRevision;
    try {
      final ApiResult<UserInfo> result = newEmail == null
          ? await client.getUserInfo()
          : await client.changeMail(mail: newEmail);
      if (!isCurrentAttempt(attempt) || revision != _profileRevision) {
        return null;
      }
      if (result case ApiSuccess<UserInfo>(:final UserInfo data)) {
        if (data.id.trim().toUpperCase() != _account ||
            data.id.trim().isEmpty) {
          return ApiError<UserInfo>(GeneralResponse.unknownError());
        }
        _profile = data;
        _hasLiveProfile = true;
        notifyListeners();
        if (_saveProfile) {
          try {
            await _write(() async {
              if (!isCurrentAttempt(attempt) ||
                  revision != _profileRevision ||
                  !_saveProfile) {
                return;
              }
              await _preferences.setStringSecurity(
                Constants.prefAutoLoginProfile,
                data.toRawJson(),
              );
            });
          } catch (error) {
            debugPrint('Could not save profile: ${error.runtimeType}');
          }
        }
      }
      return isCurrentAttempt(attempt) && revision == _profileRevision
          ? result
          : null;
    } finally {
      if (isCurrentAttempt(attempt) &&
          revision == _profileRevision &&
          _progress == SchoolLoginProgress.loadingProfile) {
        _finishProgress();
      }
    }
  }

  Future<void> setRememberPassword(bool remember) {
    if (remember) {
      return _changePreference(
        SchoolLoginPreferenceChange.enableRememberPassword,
        () => PreferenceWrites.setBool(
          _preferences,
          Constants.prefRememberPassword,
          true,
        ),
      );
    }
    _rememberPasswordRevoked = true;
    return _changePreference(
      SchoolLoginPreferenceChange.disableRememberPassword,
      () async {
        try {
          await _forgetSnapshot();
        } finally {
          try {
            await _removePreference(Constants.prefPassword);
          } finally {
            await PreferenceWrites.setBool(
              _preferences,
              Constants.prefRememberPassword,
              false,
            );
          }
        }
      },
    );
  }

  Future<void> disableAutoLogin() => _changePreference(
    SchoolLoginPreferenceChange.disableAutoLogin,
    _forgetSnapshot,
  );

  Future<void> _changePreference(
    SchoolLoginPreferenceChange change,
    Future<void> Function() operation,
  ) {
    _pendingPreferenceChange = change;
    final Future<void> saved = _preferenceWrite = _write(operation);
    unawaited(
      saved.then<void>(
        (_) {
          if (_preferenceWrite != saved) return;
          _preferenceWrite = null;
          _pendingPreferenceChange = null;
          if (change == SchoolLoginPreferenceChange.enableRememberPassword) {
            _rememberPasswordRevoked = false;
          }
          notifyListeners();
        },
        onError: (Object _) {
          if (_preferenceWrite != saved) return;
          _preferenceWrite = null;
          notifyListeners();
        },
      ),
    );
    if (change == SchoolLoginPreferenceChange.enableRememberPassword) {
      notifyListeners();
    } else {
      _stopAutoLogin();
    }
    return saved;
  }

  void _stopAutoLogin() {
    _restoreRevoked = true;
    _saveProfile = false;
    if (_isAuthenticated) {
      if (!_hasLiveProfile) _profile = null;
      _progress = SchoolLoginProgress.idle;
      notifyListeners();
    } else {
      _clearSession();
    }
  }

  Future<void> logout() {
    // Revoke before notifying listeners or queueing the preference cleanup.
    _restoreRevoked = true;
    final Future<void> cleared = _write(_forgetSnapshot);
    _clearSession();
    return cleared;
  }

  void _clearSession() {
    _loginAttempt++;
    _hasLiveProfile = false;
    if (_client != null) _newClient();
    _client = null;
    _saveProfile = false;
    _profile = null;
    _account = '';
    _progress = SchoolLoginProgress.idle;
    _isAuthenticated = false;
    notifyListeners();
  }

  Future<void> _forgetSnapshot() async {
    try {
      await PreferenceWrites.setBool(
        _preferences,
        Constants.prefAutoLogin,
        false,
      );
    } finally {
      await _removePreference(Constants.prefAutoLoginProfile);
    }
  }

  Future<void> _removePreference(String key) =>
      PreferenceWrites.remove(_preferences, key, allowMissing: true);

  // A logout must remove even a snapshot write that was already in progress.
  Future<void> _write(Future<void> Function() operation) {
    final Future<void> result = _writes.then((_) => operation());
    _writes = result.then<void>(
      (_) {},
      onError: (Object error) {
        debugPrint(
          'School login preference write failed: ${error.runtimeType}',
        );
      },
    );
    return result;
  }

  @override
  void dispose() {
    _loginAttempt++;
    _preferenceWrite = null;
    _restoreRevoked = true;
    _hasLiveProfile = false;
    _client = null;
    super.dispose();
  }
}
