import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/player_controller.dart';
import '../../services/guest_play_limiter.dart';
import '../screens/auth/auth_screen.dart';

bool _open = false;

/// Tells a guest that their plays are used up and offers to sign in.
Future<void> showGuestLimitDialog(BuildContext context) async {
  if (_open) return;
  _open = true;
  try {
    final signIn = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign in to keep listening'),
        content: const Text(
          "You've played ${GuestPlayLimiter.limit} songs as a guest. "
          'Sign in or create a free account to play more.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sign in or sign up'),
          ),
        ],
      ),
    );
    if (signIn != true || !context.mounted) return;
    context.read<PlayerController>().stop();
    context.read<AuthController>().logout(); // leaves guest mode
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (_) => false,
    );
  } finally {
    _open = false;
  }
}
