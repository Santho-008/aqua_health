import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static Future<Map<String, dynamic>> register({
    required String firstName,
    required String email,
    required String password,
  }) async {
    try {
      // Step 1: Create user
      final credential = await _auth
          .createUserWithEmailAndPassword(
            email: email.trim(),
            password: password,
          )
          .timeout(const Duration(seconds: 15), onTimeout: () {
        throw FirebaseAuthException(
          code: 'network-request-failed',
          message: 'Registration timed out',
        );
      });

      final user = credential.user!;
      if (kDebugMode) debugPrint('Auth: User created — ${user.uid}');

      // Step 2: Update display name
      await user.updateDisplayName(firstName.trim()).timeout(
        const Duration(seconds: 8),
        onTimeout: () {
          if (kDebugMode) debugPrint('Auth: updateDisplayName timed out (skipped)');
        },
      );

      // Step 3: Send verification email
      await user.sendEmailVerification().timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          if (kDebugMode) debugPrint('Auth: sendEmailVerification timed out (skipped)');
        },
      );
      if (kDebugMode) debugPrint('Auth: Verification email sent.');

      // Step 4: Write to Firestore — with timeout so it never hangs forever
      try {
        await _db.collection('users').doc(user.uid).set({
          'uid': user.uid,
          'firstName': firstName.trim(),
          'email': email.trim(),
          'displayName': firstName.trim(),
          'emailVerified': false,
          'createdAt': FieldValue.serverTimestamp(),
        }).timeout(const Duration(seconds: 8));
        if (kDebugMode) debugPrint('Auth: Firestore write success');
      } catch (e) {
        // Don't block registration if Firestore write fails/times out
        if (kDebugMode) debugPrint('Auth: Firestore write skipped: $e');
      }

      // Step 5: Sign out so user must verify before logging in
      await _auth.signOut();

      return {'success': true};
    } on FirebaseAuthException catch (e) {
      if (kDebugMode) debugPrint('Auth: Register error [${e.code}]');
      return {'success': false, 'error': getErrorMessage(e.code)};
    } catch (e) {
      if (kDebugMode) debugPrint('Auth: Unexpected register error');
      return {'success': false, 'error': 'An unexpected error occurred.'};
    }
  }

  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth
          .signInWithEmailAndPassword(
            email: email.trim(),
            password: password,
          )
          .timeout(const Duration(seconds: 30), onTimeout: () {
        throw FirebaseAuthException(
          code: 'network-request-failed',
          message: 'Login timed out',
        );
      });

      final user = credential.user!;

      // Reload to get latest emailVerified status
      await user.reload().timeout(const Duration(seconds: 10), onTimeout: () {
        if (kDebugMode) debugPrint('Auth: user.reload() timed out');
      });

      final refreshedUser = _auth.currentUser!;
      if (kDebugMode) debugPrint('Auth: emailVerified = ${refreshedUser.emailVerified}');

      if (!refreshedUser.emailVerified) {
        try {
          await refreshedUser.sendEmailVerification();
          if (kDebugMode) debugPrint('Auth: Resent verification email');
        } catch (e) {
          if (kDebugMode) debugPrint('Auth: Could not resend verification: $e');
        }
        await _auth.signOut();
        return {
          'success': false,
          'error':
              'Email not verified. A new link has been sent to $email. Check inbox/spam.',
        };
      }

      // Firestore update with timeout so it never hangs
      try {
        await _db
            .collection('users')
            .doc(refreshedUser.uid)
            .update({'emailVerified': true}).timeout(
          const Duration(seconds: 8),
        );
        if (kDebugMode) debugPrint('Auth: Firestore emailVerified updated');
      } catch (e) {
        if (kDebugMode) debugPrint('Auth: Firestore update skipped: $e');
      }

      return {'success': true};
    } on FirebaseAuthException catch (e) {
      if (kDebugMode) debugPrint('Auth: Login error [${e.code}]');
      return {'success': false, 'error': getErrorMessage(e.code)};
    } catch (e) {
      if (kDebugMode) debugPrint('Auth: Unexpected login error');
      return {'success': false, 'error': 'An unexpected error occurred.'};
    }
  }

  static Future<void> signOut() async {
    await _auth.signOut();
  }

  static User? get currentUser => _auth.currentUser;

  static String getErrorMessage(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'This email is already registered. Try logging in.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'user-not-found':
        return 'No account found with this email.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'invalid-credential':
        return 'Incorrect email or password. Please try again.';
      case 'network-request-failed':
        return 'Network error. Check your connection.';
      default:
        return 'An error occurred [$code]. Please try again.';
    }
  }
}