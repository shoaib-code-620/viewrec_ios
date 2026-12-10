import 'package:flutter/foundation.dart';
import 'repo.dart';

/// The name of the business that is signed in, read once from its profile and shown in the headers and on the avatars.
final ValueNotifier<String> businessName = ValueNotifier('');

String myEmail = '', myCategory = '';

String get myBusiness => businessName.value.isEmpty ? 'Your business' : businessName.value;

Future<void> loadIdentity() async {
  try {
    final p = await repo.profile();
    myEmail = p.email;
    myCategory = p.category;
    if (p.name.isNotEmpty) businessName.value = p.name;
  } catch (_) {
    // Without it the headers say "Your business", and nothing else breaks.
  }
}
