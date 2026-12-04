import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'repo.dart';

/// The phone's fingerprint (or face) check and its locked storage. Swapped for a fake in tests.
abstract class BiometricBackend {
  /// True when the phone has a fingerprint or face set up that the app can use.
  Future<bool> available();

  /// Shows the system fingerprint prompt. True only when the person passed it.
  Future<bool> confirm(String reason);

  Future<String?> read();

  /// Stores the value in the phone's locked storage, or removes it when null.
  Future<void> save(String? value);
}

class DeviceBiometric implements BiometricBackend {
  final _auth = LocalAuthentication();
  final _store = const FlutterSecureStorage();
  static const _key = 'viewrec_fingerprint_session';

  @override
  Future<bool> available() async {
    if (kIsWeb) return false;
    try {
      return await _auth.isDeviceSupported() && (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> confirm(String reason) async {
    try {
      return await _auth.authenticate(localizedReason: reason, biometricOnly: true, persistAcrossBackgrounding: true);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> read() async {
    try {
      return await _store.read(key: _key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(String? value) async {
    try {
      if (value == null) {
        await _store.delete(key: _key);
      } else {
        await _store.write(key: _key, value: value);
      }
    } catch (_) {
      // Storage is not available: fingerprint sign-in simply stays off.
    }
  }
}

/// Fingerprint sign-in. What is kept is the server's renewable sign-in token, never the password, and it sits in the phone's locked storage.
/// The server replaces that token every time it is used, so the new one is saved each time. The token only comes back out after a fingerprint.
class Biometric {
  static BiometricBackend backend = DeviceBiometric();

  /// Signs in again from the saved token. Replaced in tests.
  static Future<bool> Function(String token) resume = (t) => repo.resumeSession(t);

  /// The stored value when there is no server (sample data), so the feature can still be shown.
  static const sampleToken = 'sample-session';

  static Future<bool> get available => backend.available();
  static Future<bool> get enabled async => await backend.read() != null;

  /// Turns fingerprint sign-in on for the person who is signed in right now. They must pass the fingerprint check once to prove it works.
  static Future<bool> enable() async {
    if (!await backend.available()) return false;
    if (!await backend.confirm('Confirm your fingerprint to turn on fingerprint sign-in')) return false;
    final token = ApiAuth.refreshToken ?? (usingMock ? sampleToken : null);
    if (token == null) return false;
    await backend.save(token);
    ApiAuth.persist = backend.save;
    return true;
  }

  static Future<void> disable() async {
    ApiAuth.persist = null;
    await backend.save(null);
  }

  /// Signs in with the fingerprint. True when it worked. Throws a short message when the saved sign-in has run out and a password is needed.
  static Future<bool> signIn() async {
    final token = await backend.read();
    if (token == null) return false;
    if (!await backend.confirm('Sign in to ViewRec')) return false;
    // The server replaces the token while signing in, so the saving of the new one must already be in place, or it is lost and the next try fails.
    ApiAuth.persist = backend.save;
    final ok = await resume(token);
    if (!ok) {
      // The renewable token is cleared only when the server clearly refused it. Anything else (no network, a busy server) keeps fingerprint sign-in on.
      if (ApiAuth.refreshToken == null) {
        await disable();
        throw Exception('Your saved sign-in has run out. Please sign in with your email and password.');
      }
      throw Exception('Could not reach the server. Check your connection and try again.');
    }
    return true;
  }
}
