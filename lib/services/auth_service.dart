import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// A user-friendly error that the UI can show directly.
class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.isCancellation = false});

  final String message;

  /// True when the user closed the Google popup/sheet on purpose.
  final bool isCancellation;

  @override
  String toString() => message;
}

class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  static const Set<String> _cancelCodes = {
    'popup-closed-by-user',
    'cancelled-popup-request',
    'web-context-canceled',
    'web-context-cancelled',
    'canceled',
    'user-cancelled',
  };

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  List<String> get providerIds =>
      _auth.currentUser?.providerData.map((p) => p.providerId).toList() ??
          const [];

  bool get hasPasswordProvider => providerIds.contains('password');

  // ---------------------------------------------------------------------------
  // Email / password
  // ---------------------------------------------------------------------------

  Future<User> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Could not create the account. Please try again.');
      }
      try {
        await user.updateDisplayName(name.trim());
      } catch (_) {
        // Best effort. The name is also stored in the Firestore profile.
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw _failure(e);
    }
  }

  Future<User> signIn({required String email, required String password}) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Could not log in. Please try again.');
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw _failure(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Google
  // ---------------------------------------------------------------------------

  GoogleAuthProvider _googleProvider() {
    final provider = GoogleAuthProvider();
    provider.addScope('email');
    provider.setCustomParameters({'prompt': 'select_account'});
    return provider;
  }

  Future<User> signInWithGoogle() async {
    try {
      final provider = _googleProvider();
      final credential = kIsWeb
          ? await _auth.signInWithPopup(provider)
          : await _auth.signInWithProvider(provider);
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Google sign-in failed. Please try again.');
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw _failure(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Email verification and password reset
  // ---------------------------------------------------------------------------

  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('You are not logged in.');
    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw _failure(e);
    }
  }

  /// Reloads the user from Firebase and returns the fresh user object.
  Future<User?> reloadUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      throw _failure(e);
    }
    return _auth.currentUser;
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _failure(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Account management
  // ---------------------------------------------------------------------------

  Future<void> updateDisplayName(String name) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('You are not logged in.');
    try {
      await user.updateDisplayName(name.trim());
    } on FirebaseAuthException catch (e) {
      throw _failure(e);
    }
  }

  /// Confirms the user's identity again before sensitive actions.
  /// Password users must pass [password]; Google users get the Google popup.
  Future<void> reauthenticate({String? password}) async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('You are not logged in.');
    try {
      if (hasPasswordProvider) {
        final email = user.email;
        if (email == null || password == null || password.isEmpty) {
          throw const AuthFailure('Please enter your current password.');
        }
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: email, password: password),
        );
      } else {
        final provider = _googleProvider();
        if (kIsWeb) {
          await user.reauthenticateWithPopup(provider);
        } else {
          await user.reauthenticateWithProvider(provider);
        }
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'invalid-credential' || e.code == 'wrong-password') {
        throw const AuthFailure('Incorrect current password.');
      }
      throw _failure(e);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await reauthenticate(password: currentPassword);
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('You are not logged in.');
    try {
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw _failure(e);
    }
  }

  /// Deletes the Firebase Auth user. Call [reauthenticate] first.
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) throw const AuthFailure('You are not logged in.');
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      throw _failure(e);
    }
  }

  Future<void> signOut() => _auth.signOut();

  // ---------------------------------------------------------------------------
  // Errors
  // ---------------------------------------------------------------------------

  AuthFailure _failure(FirebaseAuthException e) {
    if (_cancelCodes.contains(e.code)) {
      return const AuthFailure('Sign-in was cancelled.', isCancellation: true);
    }
    return AuthFailure(_messageFor(e));
  }

  String _messageFor(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
        return 'No account found with this email. Please register first.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'invalid-credential':
      // Only appears if email enumeration protection is still enabled.
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account already exists for this email. Please log in.';
      case 'account-exists-with-different-credential':
        return 'An account already exists for this email with a different '
            'sign-in method. Log in with your email and password instead.';
      case 'weak-password':
        return 'Password is too weak. Please follow all the password requirements.';
      case 'requires-recent-login':
        return 'For security, please log out, log in again and retry.';
      case 'popup-blocked':
        return 'The sign-in popup was blocked. Allow popups for this site and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'No internet connection. Please check your network.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled in Firebase.';
      default:
        return 'Authentication failed (${e.code}). Please try again.';
    }
  }
}