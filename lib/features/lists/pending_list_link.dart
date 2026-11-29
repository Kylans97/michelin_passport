import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/member_list.dart';
import 'member_list_screen.dart';

/// A shared list waiting to be opened on this phone: the token from a
/// `mantelier.app/l/<token>` link (Universal Link, `/l/*` in
/// apple-app-site-association). Kept on the device, so a link that
/// opened the app before sign-in still opens the list afterwards.
class PendingListLink {
  PendingListLink._();

  static final PendingListLink instance = PendingListLink._();

  static const _prefsKey = 'pending_member_list_token';

  final ValueNotifier<String?> token = ValueNotifier<String?>(null);

  StreamSubscription<Uri>? _links;

  /// Called once from main().
  Future<void> start() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      token.value ??= prefs.getString(_prefsKey);
    } catch (_) {}
    try {
      _links = AppLinks().uriLinkStream.listen((uri) {
        final t = memberListTokenFrom(uri.toString());
        if (t != null) unawaited(set(t));
      });
    } catch (_) {
      // Tests and platforms without the plugin: links simply don't arrive.
    }
  }

  Future<void> set(String value) async {
    token.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, value);
    } catch (_) {}
  }

  /// Forgets the link at once; the stored copy goes in the background.
  void clear() {
    token.value = null;
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) => prefs.remove(_prefsKey))
          .then((_) {}, onError: (Object _) {}),
    );
  }

  @visibleForTesting
  Future<void> dispose() async => _links?.cancel();
}

/// Opens a shared list over the signed-in app when its link arrives
/// (PendingListLink). AuthGate puts it beside InviteLinkGate.
class MemberListLinkGate extends StatefulWidget {
  const MemberListLinkGate({
    super.key,
    required this.child,
    this.pending,
    this.buildScreen,
  });

  final Widget child;
  final PendingListLink? pending;

  /// The screen for a token; defaults to [MemberListScreen].
  final Widget Function(String token)? buildScreen;

  @override
  State<MemberListLinkGate> createState() => _MemberListLinkGateState();
}

class _MemberListLinkGateState extends State<MemberListLinkGate> {
  late final PendingListLink _store =
      widget.pending ?? PendingListLink.instance;
  bool _showing = false;

  @override
  void initState() {
    super.initState();
    _store.token.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _store.token.removeListener(_check);
    super.dispose();
  }

  Future<void> _check() async {
    final token = _store.token.value;
    if (token == null || _showing || !mounted) return;
    _showing = true;
    _store.clear();
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            widget.buildScreen?.call(token) ?? MemberListScreen(token: token),
      ),
    );
    _showing = false;
    if (_store.token.value != null) unawaited(_check());
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
