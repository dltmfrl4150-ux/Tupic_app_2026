import 'package:flutter/material.dart';

import '../../app/theme/tupic_colors.dart';
import '../../l10n/app_localizations.dart';
import '../storage/storage_health.dart';

/// Inline notice for local storage recovery / write-blocked states.
/// Renders nothing when storage is healthy or no [StorageHealthScope] exists.
/// Intentionally offers no "reset data" action.
class StorageHealthBanner extends StatelessWidget {
  const StorageHealthBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final health = StorageHealthScope.maybeOf(context);
    if (health == null || (!health.hasBlocked && !health.hasRestored)) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);

    if (health.hasBlocked) {
      return _Notice(
        key: const Key('storage_blocked_banner'),
        icon: Icons.error_outline_rounded,
        message: l10n.storageWriteBlockedNotice,
      );
    }
    return _Notice(
      key: const Key('storage_restored_banner'),
      icon: Icons.restore_rounded,
      message: l10n.storageRestoredNotice,
      action: TextButton(
        key: const Key('storage_restored_dismiss'),
        onPressed: health.acknowledgeRestored,
        child: Text(l10n.storageNoticeDismiss),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    super.key,
    required this.icon,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          decoration: BoxDecoration(
            color: TupicColors.selected,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: TupicColors.accentViolet),
          ),
          child: Row(
            children: [
              Icon(icon, color: TupicColors.accentViolet, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(message, style: const TextStyle(fontSize: 13)),
              ),
              ?action,
            ],
          ),
        ),
      ),
    );
  }
}
