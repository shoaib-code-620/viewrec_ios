import 'package:flutter/material.dart';
import 'biometric.dart';
import 'widgets.dart';

/// Turn fingerprint sign-in on or off. Shown only when the phone has a fingerprint (or face) set up.
/// [asCard] puts it in its own card, for pages where it stands alone.
class FingerprintTile extends StatefulWidget {
  final bool asCard;
  const FingerprintTile({super.key, this.asCard = false});
  @override
  State<FingerprintTile> createState() => _FingerprintTileState();
}

class _FingerprintTileState extends State<FingerprintTile> {
  bool? available, on;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = await Biometric.available, e = await Biometric.enabled;
    if (mounted) {
      setState(() {
        available = a;
        on = e;
      });
    }
  }

  Future<void> _toggle() async {
    if (on == true) {
      await Biometric.disable();
      if (mounted) showMsg(context, 'Fingerprint sign-in is off.');
    } else if (!await Biometric.enable()) {
      if (mounted) showMsg(context, 'Fingerprint sign-in was not turned on.');
    } else if (mounted) {
      showMsg(context, 'Fingerprint sign-in is on.');
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (available != true) return const SizedBox.shrink();
    final tile = Tile(
      key: const ValueKey('fingerprint_tile'),
      icon: Icons.fingerprint_rounded,
      title: 'Fingerprint sign-in',
      subtitle: on == true ? 'On. Sign in with a touch instead of your password' : 'Off. Turn on to sign in with a touch',
      divider: !widget.asCard,
      trailing: Switch(key: const ValueKey('fingerprint_switch'), value: on == true, onChanged: (_) => _toggle()),
      onTap: _toggle,
    );
    if (!widget.asCard) return tile;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: AppCard(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), child: tile),
    );
  }
}
