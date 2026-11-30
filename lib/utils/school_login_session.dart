import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/foundation.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

enum SchoolLoginProgress { idle, authenticating, loadingProfile }

/// A saved profile may be displayed while school authentication is pending.
/// Only a successful login on the current client grants access to school APIs.
class SchoolLoginSession extends ChangeNotifier {
  SchoolLoginSession(this._preferences, {SelcrsHelper Function()? newClient})
    : _newClient = newClient ?? SelcrsHelper.startSession;

  final PreferenceUtil _preferences;
  final SelcrsHelper Function() _newClient;
  SelcrsHelper? _client;
  String _account = '';
  bool _isAuthenticated = false;
  bool _saveProfile = false;
  SchoolLoginProgress _progress = SchoolLoginProgress.idle;
  UserInfo? _profile;
  int _profileRevision = 0;
  Future<void> _writes = Future<void>.value();

  bool get isAuthenticated => _isAuthenticated;
  SelcrsHelper? get authenticatedClient => _isAuthenticated ? _client : null;
  UserInfo? get profile => _profile;
  String get account => _account;
  SchoolLoginProgress get progress => _progress;

  String get rememberedPassword {
    if (!_preferences.getBool(Constants.prefRememberPassword, true)) return '';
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
    if (!_preferences.getBool(Constants.prefAutoLogin, false)) return null;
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
    _client = client;
    _account = account;
    _saveProfile = autoLogin;
    _isAuthenticated = false;
    _profile = automatic ? _readProfile(account) : null;
    _progress = loadProfile == null
        ? SchoolLoginProgress.idle
        : SchoolLoginProgress.authenticating;
    notifyListeners();

    try {
      if (!automatic) {
        await _write(() async {
          // Keep an existing opt-in for this account while a retry is pending.
          // Replacement credentials are saved only after school verification.
          final String savedAccount = _preferences
              .getString(Constants.prefUsername, '')
              .trim()
              .toUpperCase();
          if (!autoLogin || savedAccount != account) await _forgetSnapshot();
        });
        if (_client != client) return null;
      }
      final ApiResult<GeneralResponse> result = await client.login(
        username: account,
        password: password,
      );
      if (_client != client) return null;
      if (result is ApiSuccess<GeneralResponse>) {
        if (!automatic) {
          await _write(() async {
            await _preferences.setString(Constants.prefUsername, account);
            await _preferences.setBool(
              Constants.prefRememberPassword,
              rememberPassword || autoLogin,
            );
            if (rememberPassword || autoLogin) {
              await _preferences.setStringSecurity(
                Constants.prefPassword,
                password,
              );
            } else {
              await _preferences.remove(Constants.prefPassword);
            }
            await _preferences.setBool(Constants.prefIsOfflineLogin, false);
            await _preferences.setBool(Constants.prefAutoLogin, autoLogin);
          });
          if (_client != client) return null;
        }
        _isAuthenticated = true;
        if (loadProfile != null) _progress = SchoolLoginProgress.loadingProfile;
        notifyListeners();
        if (loadProfile != null &&
            _client == client &&
            _progress == SchoolLoginProgress.loadingProfile) {
          unawaited(_loadProfile(client, loadProfile));
        }
      }
      return result;
    } finally {
      if (_client == client &&
          _progress == SchoolLoginProgress.authenticating) {
        _finishProgress();
      }
    }
  }

  Future<void> _loadProfile(
    SelcrsHelper client,
    Future<void> Function() loadProfile,
  ) async {
    final int startingRevision = _profileRevision;
    try {
      await loadProfile();
    } catch (error) {
      debugPrint('Could not refresh profile: ${error.runtimeType}');
    } finally {
      // A later refresh owns the loading indicator until its request settles.
      if (_client == client && _profileRevision == startingRevision) {
        _finishProgress();
      }
    }
  }

  void _finishProgress() {
    if (_progress == SchoolLoginProgress.idle) return;
    _progress = SchoolLoginProgress.idle;
    notifyListeners();
  }

  UserInfo? _readProfile(String account) {
    try {
      final String raw = _preferences.getStringSecurity(
        Constants.prefAutoLoginProfile,
        '',
      );
      if (raw.isEmpty) return null;
      final UserInfo data = UserInfo.fromRawJson(raw);
      return data.id.trim().toUpperCase() == account ? data : null;
    } catch (error) {
      debugPrint('Could not read saved profile: ${error.runtimeType}');
      return null;
    }
  }

  Future<ApiResult<UserInfo>?> refreshProfile({String? newEmail}) async {
    final SelcrsHelper? client = _client;
    if (!_isAuthenticated || client == null) return null;
    final int revision = ++_profileRevision;
    try {
      final ApiResult<UserInfo> result = newEmail == null
          ? await client.getUserInfo()
          : await client.changeMail(mail: newEmail);
      if (_client != client || revision != _profileRevision) return null;
      if (result case ApiSuccess<UserInfo>(:final UserInfo data)) {
        if (data.id.trim().toUpperCase() != _account ||
            data.id.trim().isEmpty) {
          return ApiError<UserInfo>(GeneralResponse.unknownError());
        }
        _profile = data;
        notifyListeners();
        if (_saveProfile) {
          try {
            await _write(() async {
              if (_client != client ||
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
      return _client == client && revision == _profileRevision ? result : null;
    } finally {
      if (_client == client &&
          revision == _profileRevision &&
          _progress == SchoolLoginProgress.loadingProfile) {
        _finishProgress();
      }
    }
  }

  Future<void> setRememberPassword(bool remember) {
    if (!remember) _stopAutoLogin();
    return _write(() async {
      if (!remember) {
        await _forgetSnapshot();
        await _preferences.remove(Constants.prefPassword);
      }
      await _preferences.setBool(Constants.prefRememberPassword, remember);
    });
  }

  Future<void> disableAutoLogin() {
    _stopAutoLogin();
    return _write(_forgetSnapshot);
  }

  void _stopAutoLogin() {
    _saveProfile = false;
    if (_isAuthenticated) {
      _finishProgress();
    } else {
      _clearSession();
    }
  }

  Future<void> logout() {
    _clearSession();
    return _write(_forgetSnapshot);
  }

  void _clearSession() {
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
    await _preferences.setBool(Constants.prefAutoLogin, false);
    await _preferences.remove(Constants.prefAutoLoginProfile);
  }

  // A logout must remove even a snapshot write that was already in progress.
  Future<void> _write(Future<void> Function() operation) {
    final Future<void> result = _writes.then((_) => operation());
    _writes = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  void dispose() {
    _client = null;
    super.dispose();
  }
}
