import 'dart:async';

import 'package:ap_common/ap_common.dart';
import 'package:flutter/foundation.dart';
import 'package:nsysu_ap/config/constants.dart';
import 'package:nsysu_ap/utils/preference_writes.dart';
import 'package:nsysu_crawler/nsysu_crawler.dart';

enum SchoolLoginProgress { idle, authenticating, loadingProfile }

class SchoolLoginFailure {
  const SchoolLoginFailure(this.result);

  final ApiResult<GeneralResponse>? result;

  bool get requiresLogin => switch (result) {
    ApiError<GeneralResponse>(:final GeneralResponse response) =>
      response.statusCode == 400 ||
          response.statusCode == SelcrsHelper.identityRetriesExhausted,
    _ => false,
  };

  String get message => switch (result) {
    ApiFailure<GeneralResponse>(:final DioException exception) =>
      exception.i18nMessage ?? ap.unknownError,
    ApiError<GeneralResponse>() =>
      requiresLogin ? ap.loginFail : ap.unknownError,
    _ => ap.somethingError,
  };
}

typedef _LoginResult = ApiResult<GeneralResponse>?;

/// Keep credentials only while the school request is outstanding.
class _PendingLogin {
  _PendingLogin(this.account, this.password);

  final String account;
  final String password;
  final Completer<_LoginResult> result = Completer<_LoginResult>();
  bool Function()? manualFeedbackIsActive;
}

/// A saved profile may be displayed while school authentication is pending.
/// Only a successful login on the current client grants access to school APIs.
class SchoolLoginSession extends ChangeNotifier {
  SchoolLoginSession(
    this._prefs, {
    Future<void> Function(String previousAccount)? clearAccountData,
    SelcrsHelper Function()? newClient,
    this.onProfileResult,
    this.onAuthenticated,
  }) : _clearAccountData = clearAccountData,
       _newClient = newClient ?? SelcrsHelper.startSession;

  final void Function(ApiResult<UserInfo>)? onProfileResult;
  final void Function(SchoolLoginSession)? onAuthenticated;
  final PreferenceUtil _prefs;
  late final PreferenceWrites _store = PreferenceWrites(_prefs);
  _PendingLogin? _pending;
  bool _automatic = false;
  final Future<void> Function(String previousAccount)? _clearAccountData;
  final SelcrsHelper Function() _newClient;
  SelcrsHelper? _client;
  String _account = '';
  bool _isAuthenticated = false;
  bool _needsConfirmation = false;
  bool _autoLoginRevoked = false;
  bool _hasPendingLogoutCleanup = false;
  bool _disposed = false;
  bool _passwordRejected = false;
  bool _hasLiveProfile = false;
  int _loginAttempt = 0;
  SchoolLoginProgress _progress = SchoolLoginProgress.idle;
  UserInfo? _profile;
  int _profileRevision = 0;
  final PreferenceWriteQueue _write = PreferenceWriteQueue();

  SchoolLoginFailure? _restoreFailure;
  SchoolLoginFailure? get restoreFailure => _restoreFailure;

  void dismissRestoreFailure() {
    _restoreFailure = null;
    notifyListeners();
  }

  // Only a saved automatic session may preview data before authentication.
  // A typed username on the login form must never grant cache access.
  String? get previewAccount =>
      _account.isNotEmpty && (_isAuthenticated || _automatic) ? _account : null;

  bool get needsConfirmation => _needsConfirmation;
  bool get isAuthenticated => _isAuthenticated;
  bool get hasPendingLogoutCleanup => _hasPendingLogoutCleanup;
  SelcrsHelper? get authenticatedClient => _isAuthenticated ? _client : null;
  UserInfo? get profile => _profile;
  String get account => _account;
  bool get hasLiveProfile => _hasLiveProfile;
  int get loginAttempt => _loginAttempt;
  bool isCurrentAttempt(int attempt) =>
      _client != null && attempt == _loginAttempt;
  bool canEditProfile(String account, int attempt) =>
      _hasLiveProfile &&
      isCurrentAttempt(attempt) &&
      account.trim().toUpperCase() == _account;

  SchoolLoginProgress get progress => _progress;

  String get rememberedPassword =>
      _passwordRejected ? '' : _readSavedPassword();

  String _readSavedPassword() {
    try {
      return _prefs.getStringSecurity(Constants.prefPassword, '');
    } catch (error) {
      debugPrint('Could not read remembered login: ${error.runtimeType}');
      return '';
    }
  }

  Future<void> restoreInBackground() async {
    try {
      await restore();
    } catch (error) {
      // The session publishes the failure to every route via the banner.
      debugPrint('Automatic login failed: ${error.runtimeType}');
    }
  }

  Future<_LoginResult> restore() {
    if (_autoLoginRevoked || !_prefs.getBool(Constants.prefAutoLogin, false)) {
      return Future<_LoginResult>.value();
    }
    final String username = _savedAccount;
    final String password = rememberedPassword;
    if (username.isEmpty || password.isEmpty) {
      return Future<_LoginResult>.value();
    }
    return _start(username, password, restoring: true);
  }

  static String normalizeUsername(String input) =>
      input.replaceAll(' ', '').toUpperCase();

  Future<_LoginResult> login({
    required String username,
    required String password,
    bool Function()? manualFeedbackIsActive,
  }) => _start(
    normalizeUsername(username),
    password,
    restoring: false,
    manualFeedbackIsActive: manualFeedbackIsActive,
  );

  Future<_LoginResult> _start(
    String account,
    String password, {
    required bool restoring,
    bool Function()? manualFeedbackIsActive,
  }) {
    final _PendingLogin? pending = _pending;
    if (pending != null &&
        pending.account == account &&
        pending.password == password) {
      // A manual submit takes over feedback for the existing request.
      if (!restoring) {
        _automatic = false;
        pending.manualFeedbackIsActive = manualFeedbackIsActive;
      }
      return pending.result.future;
    }
    final _PendingLogin request = _PendingLogin(account, password);
    _pending = request;
    request.result.complete(_login(request, restoring));
    return request.result.future;
  }

  Future<_LoginResult> _login(_PendingLogin request, bool restoring) async {
    final String account = request.account;
    final SelcrsHelper client = _newClient();
    _reset(client);
    final int attempt = _loginAttempt;
    _automatic = restoring;
    if (_automatic) {
      _account = account;
      _profile = _readProfile();
    }
    _progress = SchoolLoginProgress.authenticating;
    notifyListeners();
    ApiResult<GeneralResponse>? result;
    try {
      if (!isCurrentAttempt(attempt)) return null;
      result = await client.login(
        username: account,
        password: request.password,
      );
      if (!isCurrentAttempt(attempt)) return null;
      _pending = null;
      final int? code = result is ApiError<GeneralResponse>
          ? result.response.statusCode
          : null;
      // A manual submit can reuse a background request. If its page has
      // since closed, Home still needs to offer that request's confirmation.
      _needsConfirmation =
          restoring &&
          code == 401 &&
          (_automatic || request.manualFeedbackIsActive?.call() == false);
      if (code == 400 && !restoring && _matchesSavedCredentials(request)) {
        await _write(() async {
          // Account or password writes from an earlier attempt may still be
          // pending. Recheck before removing any persisted credentials.
          if (!isCurrentAttempt(attempt) ||
              !_matchesSavedCredentials(request)) {
            return;
          }
          _autoLoginRevoked = true;
          _passwordRejected = true;
          await _clearCredentials();
        });
      }
      if (restoring && code == 400) {
        // A manual submit can own the toast for a rejected saved password.
        final bool manual = !_automatic;
        _autoLoginRevoked = true;
        _passwordRejected = true;
        final Future<void> revoke = _write(_clearCredentials);
        if (manual) {
          _account = '';
          _profile = null;
          _finishProgress();
        } else {
          _clearSession();
          _restoreFailure = SchoolLoginFailure(result);
          notifyListeners();
        }
        await revoke;
        return manual && isCurrentAttempt(attempt) ? result : null;
      }
      if (result is ApiSuccess<GeneralResponse>) {
        if (!restoring) {
          try {
            await _saveCredentials(request, attempt);
          } catch (_) {
            // The crawler already signed in. Retire its shared credentials
            // without invalidating the current form's error notification.
            if (isCurrentAttempt(attempt)) _client = _newClient();
            rethrow;
          }
          if (!isCurrentAttempt(attempt)) return null;
          _account = account;
          _autoLoginRevoked = false;
          _passwordRejected = false;
        }
        _isAuthenticated = true;
        onAuthenticated?.call(this);
        unawaited(refreshProfile());
      }
      return isCurrentAttempt(attempt) ? result : null;
    } finally {
      if (identical(_pending, request)) _pending = null;
      if (isCurrentAttempt(attempt) &&
          _progress == SchoolLoginProgress.authenticating) {
        if (_automatic && !_isAuthenticated && !_needsConfirmation) {
          _restoreFailure = SchoolLoginFailure(result);
        }
        _finishProgress();
      }
    }
  }

  Future<void> _saveCredentials(
    _PendingLogin request,
    int attempt,
  ) => _write(() async {
    if (!isCurrentAttempt(attempt)) return;
    final String account = request.account;
    final String previous = _savedAccount;
    // Clear the old account before publishing the new username.
    if (_hasPendingLogoutCleanup) {
      // Cleanup touches shared device data. Finish it before publishing
      // credentials or letting the verified account populate those caches.
      await _cleanUpLogout();
    } else if (previous != account) {
      _autoLoginRevoked = true;
      await _forgetSnapshot();
      if (!isCurrentAttempt(attempt)) return;
      await _clearAccountData?.call(previous);
    }
    final List<AsyncCallback> updates = <AsyncCallback>[
      // A stopped account change must never leave mixed credentials.
      if (previous != account) () => _store.remove(Constants.prefPassword),
      () => _store.setString(Constants.prefUsername, account),
      () => _store.setStringSecurity(Constants.prefPassword, request.password),
      () => _store.setBool(Constants.prefAutoLogin, true),
    ];
    for (final AsyncCallback update in updates) {
      if (!isCurrentAttempt(attempt)) return;
      await update();
    }
  });

  bool _matchesSavedCredentials(_PendingLogin request) =>
      request.account == _savedAccount &&
      request.password.isNotEmpty &&
      request.password == _readSavedPassword();

  String get _savedAccount =>
      _prefs.getString(Constants.prefUsername, '').trim().toUpperCase();

  void _finishProgress() {
    if (_progress == SchoolLoginProgress.idle) return;
    _progress = SchoolLoginProgress.idle;
    notifyListeners();
  }

  UserInfo? _readProfile({bool repairing = false}) {
    try {
      final String raw = _prefs.getStringSecurity(
        Constants.prefAutoLoginProfile,
        '',
      );
      if (raw.isEmpty) return null;
      final UserInfo data = UserInfo.fromRawJson(raw);
      if (data.id.trim().isEmpty) {
        throw const FormatException('Missing account');
      }
      return data.id.trim().toUpperCase() == _account ? data : null;
    } catch (error) {
      if (error is FormatException ||
          error is TypeError ||
          error is ArgumentError) {
        if (repairing) rethrow;
        unawaited(_write(_removeMalformedProfile));
      }
      return null;
    }
  }

  // An earlier queued write may have already repaired the stored value.
  Future<void> _removeMalformedProfile() async {
    try {
      _readProfile(repairing: true);
    } catch (_) {
      await _store.remove(Constants.prefAutoLoginProfile);
    }
  }

  Future<ApiResult<UserInfo>?> refreshProfile() async {
    final int attempt = _loginAttempt;
    try {
      final ApiResult<UserInfo>? result = await _fetchProfile(null);
      if (result != null && isCurrentAttempt(attempt)) {
        onProfileResult?.call(result);
      }
      return result;
    } catch (error) {
      debugPrint('Could not refresh profile: ${error.runtimeType}');
      return null;
    }
  }

  Future<ApiResult<UserInfo>?> changeEmail({
    required String newEmail,
    required String account,
    required int attempt,
  }) async {
    if (!canEditProfile(account, attempt)) return null;
    return _fetchProfile(newEmail);
  }

  Future<ApiResult<UserInfo>?> _fetchProfile(String? newEmail) async {
    final SelcrsHelper? client = authenticatedClient;
    if (client == null) return null;
    final int attempt = _loginAttempt;
    final int revision = ++_profileRevision;
    bool current() => isCurrentAttempt(attempt) && revision == _profileRevision;
    try {
      if (newEmail == null) {
        _progress = SchoolLoginProgress.loadingProfile;
        notifyListeners();
        if (!current()) return null;
      }
      final ApiResult<UserInfo> result = newEmail == null
          ? await client.getUserInfo()
          : await client.changeMail(mail: newEmail);
      if (!current()) return null;
      if (result case ApiSuccess<UserInfo>(:final UserInfo data)) {
        if (data.id.trim().toUpperCase() != _account ||
            data.id.trim().isEmpty) {
          return ApiError<UserInfo>(GeneralResponse.unknownError());
        }
        _profile = data;
        _hasLiveProfile = true;
        notifyListeners();
        try {
          await _write(() async {
            if (!current()) return;
            await _prefs.setStringSecurity(
              Constants.prefAutoLoginProfile,
              data.toRawJson(),
            );
          });
        } catch (error) {
          debugPrint('Could not save profile: ${error.runtimeType}');
        }
      }
      return current() ? result : null;
    } finally {
      if (current() && _progress == SchoolLoginProgress.loadingProfile) {
        _finishProgress();
      }
    }
  }

  Future<void> logout() {
    _autoLoginRevoked = true;
    final Future<void> cleared = _write(_cleanUpLogout);
    _clearSession();
    return cleared;
  }

  Future<void> retryLogoutCleanup() => _write(() async {
    if (_hasPendingLogoutCleanup) await _cleanUpLogout();
  });

  Future<void> _cleanUpLogout() async {
    bool succeeded = false;
    try {
      try {
        await _forgetSnapshot();
      } finally {
        await _clearAccountData?.call(_savedAccount);
      }
      succeeded = true;
    } finally {
      final bool pending = !succeeded;
      if (_hasPendingLogoutCleanup != pending) {
        _hasPendingLogoutCleanup = pending;
        if (!_disposed) notifyListeners();
      }
    }
  }

  void _clearSession() {
    final bool retireClient = _client != null;
    _reset(null);
    if (retireClient) _newClient();
    notifyListeners();
  }

  void _reset(SelcrsHelper? client) {
    _loginAttempt++;
    _client = client;
    if (client == null) _pending = null;
    _restoreFailure = null;
    _hasLiveProfile = false;
    _profile = null;
    _account = '';
    _progress = SchoolLoginProgress.idle;
    _needsConfirmation = false;
    _isAuthenticated = false;
  }

  Future<void> _forgetSnapshot() => PreferenceWrites.cleanup(<AsyncCallback>[
    () => _store.setBool(Constants.prefAutoLogin, false),
    () => _store.remove(Constants.prefAutoLoginProfile),
  ]);

  Future<void> _clearCredentials() => PreferenceWrites.cleanup(<AsyncCallback>[
    _forgetSnapshot,
    () => _store.remove(Constants.prefPassword),
  ]);

  @override
  void dispose() {
    _disposed = true;
    _reset(null);
    super.dispose();
  }
}
