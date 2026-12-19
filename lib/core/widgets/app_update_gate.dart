import 'dart:async';
import 'package:flutter/material.dart';
import 'package:season_planner/core/services/app_update_service.dart';
import 'package:season_planner/core/theme.dart';

/// Zentrales Update- & Wartungs-Gate oberhalb aller App-Routen:
/// - Prüft beim App-Start und beim Zurückkehren aus dem Hintergrund gegen
///   `core_db.app_config/season_planner`.
/// - Sperrt die App bei `maintenance_mode` oder `currentBuild < minBuild`
///   mit einem nicht-schließbaren Vollbild-Overlay.
/// - Zeigt bei `minBuild <= currentBuild < latestBuild` einmalig pro Version
///   einen freundlichen Hinweis-Dialog.
class AppUpdateGate extends StatefulWidget {
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  const AppUpdateGate({
    super.key,
    required this.child,
    required this.navigatorKey,
  });

  @override
  State<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends State<AppUpdateGate>
    with WidgetsBindingObserver {
  final _service = AppUpdateService();

  AppUpdateCheckResult? _result;
  bool _checking = false;
  bool _updating = false;
  bool _optionalDialogOpen = false;
  String? _actionHint;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_runCheck(forceRefresh: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        _runCheck(forceRefresh: _result?.isBlocking == true),
      );
    }
  }

  Future<void> _runCheck({bool forceRefresh = false}) async {
    if (_checking) return;
    if (mounted) {
      setState(() {
        _checking = true;
        _actionHint = null;
      });
    }
    try {
      final res = await _service.checkForUpdates(forceRefresh: forceRefresh);
      if (!mounted || res == null) return;
      setState(() => _result = res);

      if (res.status == AppUpdateStatus.optionalUpdate) {
        await _maybeShowOptionalDialog(res);
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _maybeShowOptionalDialog(AppUpdateCheckResult res) async {
    if (_optionalDialogOpen) return;
    final dismissed = await _service.isOptionalUpdateDismissed(res.latestBuild);
    if (dismissed || !mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final navCtx = widget.navigatorKey.currentContext;
      if (navCtx == null || !mounted || _optionalDialogOpen) return;
      if (_result?.isBlocking == true) return;

      _optionalDialogOpen = true;
      try {
        final isWeb = res.platform == AppPlatformKind.web;
        final wantsUpdate = await showDialog<bool>(
          context: navCtx,
          barrierDismissible: true,
          builder: (ctx) {
            final cs = Theme.of(ctx).colorScheme;
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.system_update_outlined,
                      color: AppTheme.primaryColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Neue Version verfügbar',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    res.message.isNotEmpty
                        ? res.message
                        : (isWeb
                            ? 'Eine neuere Version des Season Planners ist verfügbar. Lade die Seite kurz neu, um direkt auf dem aktuellsten Stand zu arbeiten.'
                            : 'Es liegt eine neue Version des Season Planners bereit. Wir empfehlen dir das Update, damit alle Funktionen reibungslos zusammenspielen.'),
                    style: const TextStyle(fontSize: 14, height: 1.45),
                  ),
                  if (res.currentVersion.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Aktuell installiert: v${res.currentVersion} (Build ${res.currentBuild})',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Später'),
                ),
                FilledButton.icon(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  icon: Icon(
                    isWeb ? Icons.refresh_rounded : Icons.download_rounded,
                    size: 18,
                  ),
                  label: Text(
                    isWeb ? 'Jetzt neu laden' : 'Jetzt aktualisieren',
                  ),
                ),
              ],
            );
          },
        );

        await _service.dismissOptionalUpdate(res.latestBuild);
        if (wantsUpdate == true && mounted) {
          final ok = await _service.triggerUpdate(res);
          if (!ok && mounted) {
            final messengerCtx = widget.navigatorKey.currentContext;
            if (messengerCtx != null && messengerCtx.mounted) {
              ScaffoldMessenger.maybeOf(messengerCtx)?.showSnackBar(
                SnackBar(
                  content: Text(
                    res.platform == AppPlatformKind.ios
                        ? 'Bitte öffne den App Store bzw. TestFlight, um das Update zu installieren.'
                        : 'Bitte öffne den Store, um das Update zu installieren.',
                  ),
                ),
              );
            }
          }
        }
      } finally {
        _optionalDialogOpen = false;
      }
    });
  }

  Future<void> _handleBlockingUpdate(AppUpdateCheckResult res) async {
    if (_updating) return;
    setState(() {
      _updating = true;
      _actionHint = null;
    });
    try {
      final ok = await _service.triggerUpdate(res);
      if (!ok && mounted) {
        setState(() {
          _actionHint = res.platform == AppPlatformKind.ios
              ? 'Bitte öffne den App Store bzw. TestFlight und installiere die neueste Version von „Season Planner“.'
              : 'Der Store konnte nicht direkt geöffnet werden. Bitte öffne Google Play manuell und aktualisiere „Season Planner“.';
        });
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final res = _result;
    if (res == null || !res.isBlocking) {
      return widget.child;
    }

    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: PopScope(
            canPop: false,
            child: _BlockingOverlay(
              result: res,
              checking: _checking,
              updating: _updating,
              actionHint: _actionHint,
              onUpdate: () => _handleBlockingUpdate(res),
              onRetry: () => _runCheck(forceRefresh: true),
            ),
          ),
        ),
      ],
    );
  }
}

class _BlockingOverlay extends StatelessWidget {
  final AppUpdateCheckResult result;
  final bool checking;
  final bool updating;
  final String? actionHint;
  final VoidCallback onUpdate;
  final VoidCallback onRetry;

  const _BlockingOverlay({
    required this.result,
    required this.checking,
    required this.updating,
    required this.actionHint,
    required this.onUpdate,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMaintenance = result.status == AppUpdateStatus.maintenance;
    final isWeb = result.platform == AppPlatformKind.web;

    final accent = isMaintenance ? AppTheme.warningColor : cs.primary;
    final accentBg = isMaintenance
        ? (isDark
            ? AppTheme.warningColor.withValues(alpha: 0.18)
            : AppTheme.warningBg)
        : (isDark ? cs.primaryContainer : AppTheme.primaryTint);

    final defaultBody = isMaintenance
        ? 'Der Season Planner wird gerade gewartet. Bitte versuche es in wenigen Minuten erneut.'
        : (isWeb
            ? 'Es wurde eine neue Version des Season Planners veröffentlicht. Bitte lade die Seite neu, damit alle Daten konsistent bleiben.'
            : 'Es liegt ein wichtiges Update für den Season Planner vor. Bitte aktualisiere die App, um weiterarbeiten zu können.');

    return Material(
      color: isDark ? AppTheme.darkBackground : AppTheme.backgroundColor,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                elevation: 0,
                color: cs.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: cs.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: accentBg,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(
                            isMaintenance
                                ? Icons.build_circle_outlined
                                : (isWeb
                                    ? Icons.refresh_rounded
                                    : Icons.system_update_outlined),
                            size: 34,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        isMaintenance
                            ? 'Wartungsarbeiten'
                            : 'Update erforderlich',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        result.message.isNotEmpty
                            ? result.message
                            : defaultBody,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.48,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      if (!isMaintenance && result.currentVersion.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest
                                .withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Installiert: v${result.currentVersion} (Build ${result.currentBuild}) · Erforderlich: ab Build ${result.minBuild}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                      if (actionHint != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.infoBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppTheme.infoColor.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            actionHint!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.35,
                              color: AppTheme.infoColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      if (!isMaintenance)
                        FilledButton.icon(
                          onPressed: updating ? null : onUpdate,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          icon: updating
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  isWeb
                                      ? Icons.refresh_rounded
                                      : Icons.download_rounded,
                                ),
                          label: Text(
                            isWeb ? 'Jetzt neu laden' : 'Jetzt aktualisieren',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      if (!isMaintenance) const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: checking ? null : onRetry,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: checking
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.sync_rounded, size: 18),
                        label: const Text('Erneut prüfen'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
