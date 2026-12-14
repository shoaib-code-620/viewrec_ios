import 'package:flutter/material.dart';
import 'repo.dart';
import 'screens/welcome.dart';

/// Signs out and returns to the welcome screen. Signing in replaces every screen, so there is nothing underneath to go back to: the welcome screen is put back as the only one.
Future<void> signOutToWelcome(BuildContext context) async {
  final nav = Navigator.of(context, rootNavigator: true);
  repo.signOut().catchError((_) {}); // the phone signs out even when the server cannot be reached
  nav.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const WelcomeScreen()), (r) => false);
}
