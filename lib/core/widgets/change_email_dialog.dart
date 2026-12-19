import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:season_planner/core/services/auth_service.dart';
import 'package:season_planner/core/services/security_privacy_service.dart';
import 'package:season_planner/core/theme.dart';
import 'package:season_planner/user/services/database_service.dart';
import 'package:season_planner/user/user_provider.dart';

/// Öffnet das 2-stufige Popup zum sicheren Ändern der E-Mail-Adresse:
/// 1. Neue E-Mail-Adresse (+ aktuelles Passwort, falls Passwort im Konto gesetzt)
///    → sendet 6-stelligen Bestätigungscode an die NEUE Adresse.
/// 2. Eingabe des 6-stelligen Codes → erst dann werden Login-Mail, Verifizierung
///    und `core_db.users` umgestellt (+ Sicherheits-Info an die alte Adresse).
///
/// Gibt bei Erfolg die neue, verifizierte E-Mail-Adresse zurück, sonst `null`.
Future<String?> showChangeEmailDialog({
  required BuildContext context,
  required String currentEmail,
}) async {
  final newEmail = await showDialog<String?>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ChangeEmailDialog(currentEmail: currentEmail.trim()),
  );

  if (newEmail != null && newEmail.isNotEmpty && context.mounted) {
    // UserProvider & lokalen Cache direkt mit neuer E-Mail synchronisieren
    try {
      final refreshed = await DatabaseService().getUserInformation();
      if (refreshed != null && context.mounted) {
        context.read<UserProvider>().setUser(refreshed);
        unawaited(AuthService().saveCachedUser(refreshed));
      } else if (context.mounted) {
        final cur = context.read<UserProvider>().user;
        if (cur != null) {
          final updated = cur.copyWith(mail: newEmail);
          context.read<UserProvider>().setUser(updated);
          unawaited(AuthService().saveCachedUser(updated));
        }
      }
    } catch (_) {
      if (context.mounted) {
        final cur = context.read<UserProvider>().user;
        if (cur != null) {
          context.read<UserProvider>().setUser(cur.copyWith(mail: newEmail));
        }
      }
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Deine E-Mail-Adresse wurde erfolgreich auf $newEmail geändert.',
          ),
        ),
      );
    }
  }

  return newEmail;
}

class _ChangeEmailDialog extends StatefulWidget {
  final String currentEmail;

  const _ChangeEmailDialog({required this.currentEmail});

  @override
  State<_ChangeEmailDialog> createState() => _ChangeEmailDialogState();
}

class _ChangeEmailDialogState extends State<_ChangeEmailDialog> {
  final _step1FormKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();

  bool _checkingAccount = true;
  bool _hasPassword = true;
  bool _obscurePassword = true;

  int _step = 0; // 0 = Neue E-Mail (+ Passwort), 1 = 6-stelliger Code
  String _pendingNewEmail = '';
  bool _busy = false;
  String? _errorMessage;

  int _resendCooldown = 0;
  Timer? _cooldownTimer;

  static final _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  @override
  void initState() {
    super.initState();
    _loadPasswordState();
  }

  Future<void> _loadPasswordState() async {
    final hasPw = await AuthService().hasPasswordSet();
    if (!mounted) return;
    setState(() {
      _hasPassword = hasPw;
      _checkingAccount = false;
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        t.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown -= 1);
      }
    });
  }

  String _cleanError(Object e) {
    return e.toString().replaceFirst('Exception: ', '').trim();
  }

  Future<void> _sendCode({bool isResend = false}) async {
    FocusScope.of(context).unfocus();
    if (!isResend && !(_step1FormKey.currentState?.validate() ?? false)) {
      return;
    }

    final targetEmail = isResend
        ? _pendingNewEmail
        : _emailCtrl.text.trim().toLowerCase();

    setState(() {
      _busy = true;
      _errorMessage = null;
    });

    try {
      final res = await SecurityPrivacyService().requestEmailChange(
        newEmail: targetEmail,
        currentPassword: _hasPassword ? _passwordCtrl.text : null,
      );
      if (!mounted) return;
      setState(() {
        _pendingNewEmail = res.newEmail;
        _step = 1;
        _busy = false;
        if (!isResend) _codeCtrl.clear();
      });
      _startCooldown();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorMessage = _cleanError(e);
      });
    }
  }

  Future<void> _confirmCode() async {
    FocusScope.of(context).unfocus();
    final code = _codeCtrl.text.replaceAll(RegExp(r'\s+'), '');
    if (code.length != 6) {
      setState(() {
        _errorMessage = 'Bitte gib den vollständigen 6-stelligen Code ein.';
      });
      return;
    }

    setState(() {
      _busy = true;
      _errorMessage = null;
    });

    try {
      final confirmedEmail = await SecurityPrivacyService().confirmEmailChange(
        code: code,
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        confirmedEmail.isNotEmpty ? confirmedEmail : _pendingNewEmail,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorMessage = _cleanError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isDark ? cs.primaryContainer : AppTheme.primaryTint,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              _step == 0 ? Icons.alternate_email_rounded : Icons.mark_email_read_outlined,
              color: isDark ? cs.onPrimaryContainer : AppTheme.primaryColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'E-Mail-Adresse ändern',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                Text(
                  _step == 0 ? 'Schritt 1 von 2 · Neue Adresse' : 'Schritt 2 von 2 · Code bestätigen',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: _checkingAccount
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator()),
                )
              : _step == 0
                  ? _buildStep1(cs, isDark)
                  : _buildStep2(cs, isDark),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(null),
          child: const Text('Abbrechen'),
        ),
        if (!_checkingAccount && _step == 0)
          FilledButton.icon(
            onPressed: _busy ? null : () => _sendCode(),
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_outlined, size: 17),
            label: const Text('Bestätigungscode senden'),
          ),
        if (!_checkingAccount && _step == 1)
          FilledButton.icon(
            onPressed: _busy ? null : _confirmCode,
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_circle_outline, size: 18),
            label: const Text('E-Mail bestätigen & ändern'),
          ),
      ],
    );
  }

  Widget _buildStep1(ColorScheme cs, bool isDark) {
    return Form(
      key: _step1FormKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.email_outlined, size: 18, color: cs.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Aktuelle E-Mail-Adresse',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        widget.currentEmail.isEmpty ? '—' : widget.currentEmail,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            enabled: !_busy,
            decoration: const InputDecoration(
              labelText: 'Neue E-Mail-Adresse',
              hintText: 'neu@beispiel.de',
              prefixIcon: Icon(Icons.alternate_email_rounded),
            ),
            validator: (v) {
              final s = (v ?? '').trim().toLowerCase();
              if (s.isEmpty || !_emailRegex.hasMatch(s)) {
                return 'Bitte gib eine gültige E-Mail-Adresse ein.';
              }
              if (s == widget.currentEmail.trim().toLowerCase()) {
                return 'Die neue Adresse muss sich von deiner aktuellen unterscheiden.';
              }
              return null;
            },
          ),
          if (_hasPassword) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _passwordCtrl,
              obscureText: _obscurePassword,
              autofillHints: const [AutofillHints.password],
              enabled: !_busy,
              onFieldSubmitted: (_) => _sendCode(),
              decoration: InputDecoration(
                labelText: 'Aktuelles Passwort',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: (v) {
                if ((v ?? '').isEmpty) {
                  return 'Bitte gib dein aktuelles Passwort ein.';
                }
                return null;
              },
            ),
          ] else ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: isDark
                    ? AppTheme.infoColor.withValues(alpha: 0.16)
                    : AppTheme.infoBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.infoColor.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: AppTheme.infoColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Du bist über Google oder Apple angemeldet (ohne separates Passwort). Dein Anbieter-Login bleibt weiter nutzbar – die neue Adresse gilt als Konto- & Kontakt-E-Mail.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: isDark ? 0.25 : 0.45),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.verified_user_outlined, size: 18, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Wir senden zuerst einen 6-stelligen Bestätigungscode an deine neue Adresse. Deine bisherige Login-Mail ändert sich erst nach Eingabe des Codes.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: cs.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            _buildErrorBox(cs, _errorMessage!),
          ],
        ],
      ),
    );
  }

  Widget _buildStep2(ColorScheme cs, bool isDark) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark
                ? AppTheme.successColor.withValues(alpha: 0.16)
                : AppTheme.successBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.successColor.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.mark_email_read_outlined,
                size: 20,
                color: AppTheme.successColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bestätigungscode gesendet an:',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _pendingNewEmail,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bitte prüfe auch deinen Spam-Ordner. Der Code ist 15 Minuten gültig.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _codeCtrl,
          autofocus: true,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: 8,
          ),
          onSubmitted: (_) => _confirmCode(),
          decoration: const InputDecoration(
            labelText: '6-stelliger Bestätigungscode',
            hintText: '000000',
            counterText: '',
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: _busy
                  ? null
                  : () {
                      setState(() {
                        _step = 0;
                        _errorMessage = null;
                      });
                    },
              child: const Text('Adresse korrigieren'),
            ),
            TextButton(
              onPressed: (_busy || _resendCooldown > 0)
                  ? null
                  : () => _sendCode(isResend: true),
              child: Text(
                _resendCooldown > 0
                    ? 'Erneut senden (${_resendCooldown}s)'
                    : 'Code erneut senden',
              ),
            ),
          ],
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 8),
          _buildErrorBox(cs, _errorMessage!),
        ],
      ],
    );
  }

  Widget _buildErrorBox(ColorScheme cs, String message) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cs.errorContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.error.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, size: 18, color: cs.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cs.error,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
