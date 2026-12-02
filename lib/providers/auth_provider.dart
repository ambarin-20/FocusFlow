import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../repositories/user_repository.dart';
import '../services/auth_service.dart';

enum AuthStatus { unknown, unauthenticated, emailUnverified, authenticated }

class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthService? authService, UserRepository? userRepository})
      : _authService = authService ?? AuthService(),
        _userRepository = userRepository ?? UserRepository() {
    _subscription = _authService.authStateChanges.listen(_onAuthChanged);
  }

  final AuthService _authService;
  final UserRepository _userRepository;
  late final StreamSubscription<User?> _subscription;

  AuthStatus _status = AuthStatus.unknown;
  UserModel? _profile;
  bool _isBusy = false;
  bool _suppressAuthEvents = false;
  String? _errorMessage;
  String? _profileError;

  AuthStatus get status => _status;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get isBusy => _isBusy;
  UserModel? get profile => _profile;
  String? get errorMessage => _errorMessage;
  String? get profileError => _profileError;

  bool get hasPasswordProvider => _authService.hasPasswordProvider;

  String get signInMethodLabel {
    final ids = _authService.providerIds;
    final hasPassword = ids.contains('password');
    final hasGoogle = ids.contains('google.com');
    if (hasPassword && hasGoogle) return 'Email & Google';
    if (hasPassword) return 'Email & password';
    if (hasGoogle) return 'Google';
    return 'Unknown';
  }

  String get displayName {
    final fromProfile = _profile?.name;
    if (fromProfile != null && fromProfile.isNotEmpty) return fromProfile;
    final fromAuth = _authService.currentUser?.displayName;
    if (fromAuth != null && fromAuth.isNotEmpty) return fromAuth;
    return 'Student';
  }

  String get email => _profile?.email ?? _authService.currentUser?.email ?? '';

  String get photoBase64 => _profile?.photoBase64 ?? '';

  String? get photoUrl {
    final fromProfile = _profile?.photoUrl;
    if (fromProfile != null && fromProfile.isNotEmpty) return fromProfile;
    return _authService.currentUser?.photoURL;
  }

  // ---------------------------------------------------------------------------
  // Sign up / sign in
  // ---------------------------------------------------------------------------

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) {
    return _guard(() async {
      await _authService.register(
        name: name,
        email: email,
        password: password,
      );

      _profile = null;
      _profileError = null;

      try {
        await _authService.sendEmailVerification();
      } catch (e) {
        debugPrint('Verification email failed: $e');
      }

      _status = AuthStatus.emailUnverified;
    }, suppressEvents: true);
  }

  Future<bool> signIn({required String email, required String password}) {
    return _guard(() async {
      final user = await _authService.signIn(email: email, password: password);
      await _resolveUser(user);
    }, suppressEvents: true);
  }

  Future<bool> signInWithGoogle() {
    return _guard(() async {
      final user = await _authService.signInWithGoogle();
      await _resolveUser(user);
    }, suppressEvents: true);
  }

  Future<bool> sendPasswordReset(String email) {
    return _guard(() => _authService.sendPasswordReset(email));
  }

  Future<bool> resendVerificationEmail() {
    return _guard(() => _authService.sendEmailVerification());
  }

  Future<bool> checkEmailVerified({bool showErrors = false}) async {
    if (showErrors) _errorMessage = null;
    try {
      final user = await _authService.reloadUser();
      if (user == null || !user.emailVerified) return false;
      await _loadProfile(user);
      return true;
    } on AuthFailure catch (e) {
      if (showErrors) _errorMessage = e.message;
      return false;
    } catch (e) {
      debugPrint('Email verification check failed: $e');
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Account & Profile management
  // ---------------------------------------------------------------------------

  Future<bool> updateName(String name) {
    return updateProfileFields({'name': name.trim()});
  }

  Future<bool> updateProfileFields(Map<String, dynamic> fields) {
    return _guard(() async {
      final user = _authService.currentUser;
      if (user == null) throw const AuthFailure('You are not logged in.');
      final clean = Map<String, dynamic>.of(fields);
      if (clean['name'] is String) {
        final trimmed = (clean['name'] as String).trim();
        clean['name'] = trimmed;
        if (trimmed.isNotEmpty) {
          try {
            await _authService.updateDisplayName(trimmed);
          } catch (e) {
            debugPrint('Display name update failed: $e');
          }
        }
      }
      await _userRepository.updateProfile(user.uid, clean);
      await reloadProfile();
    });
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _guard(() {
      return _authService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
    });
  }

  Future<bool> deleteAccount({String? password}) {
    return _guard(() async {
      final user = _authService.currentUser;
      if (user == null) throw const AuthFailure('You are not logged in.');
      await _authService.reauthenticate(password: password);
      await _userRepository.deleteAllUserData(user.uid);
      await _authService.deleteAccount();
    });
  }

  /// Marks the account as deactivated and signs out. Data is kept.
  /// Signing in again reactivates the account automatically.
  Future<bool> deactivateAccount() {
    return _guard(() async {
      final user = _authService.currentUser;
      if (user == null) throw const AuthFailure('You are not logged in.');
      await _userRepository.updateProfile(user.uid, {
        'isDeactivated': true,
        'deactivatedAt': DateTime.now(),
      });
      await _authService.signOut();
    });
  }

  Future<void> signOut() => _authService.signOut();

  Future<void> discardUnverifiedAccount() async {
    final user = _authService.currentUser;
    if (user == null || user.emailVerified) return;
    try {
      await _authService.deleteAccount();
    } catch (e) {
      debugPrint('Could not delete unverified account: $e');
    }
    await _authService.signOut();
  }

  Future<void> reloadProfile() async {
    final user = _authService.currentUser;
    if (user != null) await _loadProfile(user);
  }

  // ---------------------------------------------------------------------------
  // Internal
  // ---------------------------------------------------------------------------

  Future<void> _onAuthChanged(User? user) async {
    if (user == null) {
      _profile = null;
      _profileError = null;
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }
    if (_suppressAuthEvents) return;
    await _resolveUser(user);
  }

  Future<void> _resolveUser(User user) async {
    if (!user.emailVerified) {
      _profile = null;
      _status = AuthStatus.emailUnverified;
      notifyListeners();
      return;
    }
    await _loadProfile(user);
  }

  Future<void> _loadProfile(User user) async {
    try {
      var profile = await _userRepository.getUser(user.uid);
      profile ??= await _userRepository.createProfile(
        uid: user.uid,
        name: _fallbackName(user),
        email: user.email ?? '',
        photoUrl: user.photoURL,
      );
      try {
        await _userRepository.reactivateIfNeeded(user.uid);
      } catch (e) {
        debugPrint('Reactivation check failed: $e');
      }
      _profile = profile;
      _profileError = null;
    } catch (e) {
      debugPrint('Profile load failed: $e');
      _profile = null;
      _profileError =
          'Could not load your profile. Check your connection and try again.';
    }
    _status = AuthStatus.authenticated;
    notifyListeners();
  }

  String _fallbackName(User user) {
    final name = user.displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final email = user.email;
    if (email != null && email.contains('@')) return email.split('@').first;
    return 'Student';
  }

  Future<bool> _guard(
    Future<void> Function() action, {
    bool suppressEvents = false,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    _suppressAuthEvents = suppressEvents;
    notifyListeners();
    try {
      await action();
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.isCancellation ? null : e.message;
      return false;
    } catch (e) {
      debugPrint('Unexpected auth error: $e');
      _errorMessage = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _suppressAuthEvents = false;
      _isBusy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
