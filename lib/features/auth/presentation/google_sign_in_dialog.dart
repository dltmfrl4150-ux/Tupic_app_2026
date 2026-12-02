import 'package:flutter/material.dart';

import '../../../app/theme/tupic_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../../legal/presentation/consent_panel.dart';
import '../data/google_auth_service.dart';
import 'auth_controller.dart';

/// Returns `true` when the user is already signed in, or completes Google
/// sign-in via [showGoogleSignInDialog]. Does not migrate or clear local data.
Future<bool> ensureSignedIn(BuildContext context) async {
  final auth = AuthScope.of(context);
  if (auth.isSignedIn) return true;
  if (!context.mounted) return false;
  final ok = await showGoogleSignInDialog(context);
  if (!context.mounted) return false;
  return ok == true && auth.isSignedIn;
}

/// Modal with Google continue + cancel only (Premium dark violet).
///
/// Returns `true` on successful sign-in, `false`/`null` on cancel or failure
/// dismissal without a session.
Future<bool?> showGoogleSignInDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => const _GoogleSignInDialog(),
  );
}

class _GoogleSignInDialog extends StatefulWidget {
  const _GoogleSignInDialog();

  @override
  State<_GoogleSignInDialog> createState() => _GoogleSignInDialogState();
}

class _GoogleSignInDialogState extends State<_GoogleSignInDialog> {
  bool _submitting = false;

  String _localizeFailure(AppLocalizations l10n, String message) {
    if (message.contains('only available when Firebase') ||
        message.contains('only available on the Android')) {
      return l10n.accountSignInUnavailable;
    }
    if (message.contains('already in progress')) {
      return l10n.accountSignInBusy;
    }
    if (message.contains('popup was blocked') ||
        message.contains('Allow popups')) {
      return l10n.accountSignInPopupBlocked;
    }
    if (message.contains('not authorized') ||
        message.contains('unauthorized-domain')) {
      return l10n.accountSignInUnauthorizedDomain;
    }
    if (message.contains('Network')) {
      return l10n.accountSignInNetworkError;
    }
    return l10n.accountSignInFailed;
  }

  Future<void> _onGoogleContinue() async {
    if (_submitting) return;
    final l10n = AppLocalizations.of(context);
    final auth = AuthScope.of(context);

    if (!auth.firebaseReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.accountSignInUnavailable)),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final consented = await ConsentFlow().ensureTermsConsent(context);
      if (!mounted) return;
      if (!consented) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.accountConsentRequired)),
        );
        return;
      }

      final outcome = await auth.signInWithGoogle();
      if (!mounted) return;

      switch (outcome) {
        case GoogleSignInSuccess():
          Navigator.of(context).pop(true);
        case GoogleSignInCanceled():
          // Keep dialog open so the user can cancel explicitly or retry.
          break;
        case GoogleSignInFailure(:final message):
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_localizeFailure(l10n, message))),
          );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = AuthScope.of(context);
    final busy = _submitting || auth.busy;

    return AlertDialog(
      backgroundColor: TupicColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: TupicColors.borderSubtle),
      ),
      title: Text(
        l10n.signInRequiredTitle,
        style: const TextStyle(
          color: TupicColors.primaryText,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Text(
        l10n.signInRequiredBody,
        style: const TextStyle(
          color: TupicColors.mutedText,
          height: 1.45,
        ),
      ),
      actionsAlignment: MainAxisAlignment.end,
      actions: [
        TextButton(
          key: const Key('google_sign_in_dialog_cancel'),
          onPressed: busy ? null : () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        ElevatedButton.icon(
          key: const Key('google_sign_in_dialog_continue'),
          onPressed: busy ? null : _onGoogleContinue,
          icon: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.login_rounded),
          label: Text(l10n.accountContinueWithGoogle),
        ),
      ],
    );
  }
}
