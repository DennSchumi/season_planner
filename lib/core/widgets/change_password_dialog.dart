import 'dart:async';
import 'package:flutter/material.dart';
import 'package:season_planner/core/services/auth_service.dart';
import 'package:season_planner/core/theme.dart';

/// Öffnet das Popup zum Ändern des Passworts im Nutzerprofil:
/// - Standard: Altes Passwort + 2x neues Passwort (oder direkt 2x neues Passwort
///   bei reinen OAuth-Konten ohne bisheriges Passwort).
/// - Fallback „Passwort vergessen“: Sendet einen einmaligen, kryptografisch
///   signierten Appwrite-Recovery-Link an die hinterlegte Konto-E-Mail.
Future<void> showChangePasswordDialog({
  required BuildContext context,
  required String userEmail,
}) async {
  final changed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ChangePasswordDialog(userEmail: userEmail.trim()),
  );

  if (changed == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Dein Passwort wurde erfolgreich geändert.'),
      ),
    );
  }
}

enum _PasswordDialogTab { change, forgot }

class _ChangePasswordDialog extends StatefulWidget {
  final String userEmail;

  const _ChangePasswordDialog({required this.userEmail});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _oldCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  _PasswordDialogTab _tab = _PasswordDialogTab.change;
  bool _checkingAccount = true;
  bool _hasPassword = true;

  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  bool _submitting = false;
  bool _sendingRecovery = false;
  bool _recoverySent = false;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;

  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadAccountPasswordState();
  }

  Future<void> _loadAccountPasswordState() async {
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
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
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

  Future<void> _submitPasswordChange() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      await AuthService().changePassword(
        newPassword: _newCtrl.text,
        oldPassword: _hasPassword ? _oldCtrl.text : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = AuthService.formatAuthError(e);
      });
    }
  }

  Future<void> _sendRecoveryMail() async {
    if (_sendingRecovery || _resendCooldown > 0) return;
    if (widget.userEmail.isEmpty) {
      setState(() {
        _errorMessage =
            'Für dieses Konto ist keine E-Mail-Adresse hinterlegt.';
      });
      return;
    }

    setState(() {
      _sendingRecovery = true;
      _errorMessage = null;
    });

    try {
      await AuthService().resetPassword(widget.userEmail);
      if (!mounted) return;
      setState(() {
        _sendingRecovery = false;
        _recoverySent = true;
      });
      _startCooldown();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sendingRecovery = false;
        _errorMessage = AuthService.formatAuthError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final busy = _submitting || _sendingRecovery;

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppTheme.primaryTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.lock_reset_rounded,
              color: AppTheme.primaryColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _hasPassword ? 'Passwort ändern' : 'Passwort festlegen',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            tooltip: 'Schließen',
            onPressed: busy ? null : () => Navigator.of(context).pop(false),
            icon: const Icon(Icons.close, size: 20),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: _checkingAccount
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_hasPassword) ...[
                      SegmentedButton<_PasswordDialogTab>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: _PasswordDialogTab.change,
                            label: Text(
                              'Altes Passwort',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment(
                            value: _PasswordDialogTab.forgot,
                            label: Text(
                              'Vergessen?',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: {_tab},
                        onSelectionChanged: busy
                            ? null
                            : (sel) {
                                setState(() {
                                  _tab = sel.first;
                                  _errorMessage = null;
                                });
                              },
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_tab == _PasswordDialogTab.change || !_hasPassword)
                      _buildChangeForm(cs, busy)
                    else
                      _buildRecoveryView(cs),
                  ],
                ),
              ),
      ),
      actions: _checkingAccount
          ? null
          : [
              TextButton(
                onPressed: busy ? null : () => Navigator.of(context).pop(false),
                child: Text(
                  _tab == _PasswordDialogTab.forgot && _recoverySent
                      ? 'Schließen'
                      : 'Abbrechen',
                ),
              ),
              if (_tab == _PasswordDialogTab.change || !_hasPassword)
                FilledButton(
                  onPressed: busy ? null : _submitPasswordChange,
                  child: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _hasPassword
                              ? 'Passwort speichern'
                              : 'Passwort festlegen',
                        ),
                )
              else
                FilledButton.icon(
                  onPressed: (busy || _resendCooldown > 0)
                      ? null
                      : _sendRecoveryMail,
                  icon: _sendingRecovery
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.mail_outline_rounded, size: 18),
                  label: Text(
                    _resendCooldown > 0
                        ? 'Erneut senden (${_resendCooldown}s)'
                        : (_recoverySent
                            ? 'Link erneut senden'
                            : 'Reset-Link senden'),
                  ),
                ),
            ],
    );
  }

  Widget _buildChangeForm(ColorScheme cs, bool busy) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_hasPassword) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: cs.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Für dein Konto ist bisher noch kein Passwort hinterlegt (z. B. Anmeldung über Google/Apple). Hier kannst du zusätzlich ein Passwort festlegen.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (_hasPassword) ...[
            TextFormField(
              controller: _oldCtrl,
              obscureText: _obscureOld,
              enabled: !busy,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Aktuelles Passwort',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _obscureOld ? 'Anzeigen' : 'Verbergen',
                  onPressed: () => setState(() => _obscureOld = !_obscureOld),
                  icon: Icon(
                    _obscureOld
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
            const SizedBox(height: 12),
          ],
          TextFormField(
            controller: _newCtrl,
            obscureText: _obscureNew,
            enabled: !busy,
            autofillHints: const [AutofillHints.newPassword],
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Neues Passwort',
              helperText: 'Mindestens 8 Zeichen, keine Leerzeichen',
              prefixIcon: const Icon(Icons.vpn_key_outlined),
              suffixIcon: IconButton(
                tooltip: _obscureNew ? 'Anzeigen' : 'Verbergen',
                onPressed: () => setState(() => _obscureNew = !_obscureNew),
                icon: Icon(
                  _obscureNew
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (value) {
              final v = value ?? '';
              if (v.isEmpty) return 'Bitte neues Passwort eingeben.';
              if (v.contains(' ')) {
                return 'Das Passwort darf keine Leerzeichen enthalten.';
              }
              if (v.length < 8) {
                return 'Mindestens 8 Zeichen erforderlich.';
              }
              if (_hasPassword && v == _oldCtrl.text) {
                return 'Das neue Passwort muss sich vom aktuellen unterscheiden.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _confirmCtrl,
            obscureText: _obscureConfirm,
            enabled: !busy,
            autofillHints: const [AutofillHints.newPassword],
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submitPasswordChange(),
            decoration: InputDecoration(
              labelText: 'Neues Passwort wiederholen',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                tooltip: _obscureConfirm ? 'Anzeigen' : 'Verbergen',
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (value) {
              if ((value ?? '') != _newCtrl.text) {
                return 'Die Passwörter stimmen nicht überein.';
              }
              return null;
            },
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            _buildErrorBanner(cs, _errorMessage!),
          ],
          if (_hasPassword) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                          _tab = _PasswordDialogTab.forgot;
                          _errorMessage = null;
                        }),
                child: const Text('Aktuelles Passwort vergessen?'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecoveryView(ColorScheme cs) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Wenn du dein aktuelles Passwort nicht mehr weißt, senden wir dir aus Sicherheitsgründen einen zeitlich begrenzten Einmal-Link an deine hinterlegte E-Mail-Adresse. Über den Link kannst du direkt ein neues Passwort vergeben.',
          style: TextStyle(
            fontSize: 13,
            height: 1.4,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cs.outlineVariant),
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
                      'Konto-E-Mail',
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      widget.userEmail.isEmpty ? '–' : widget.userEmail,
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
        if (_recoverySent) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.successColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppTheme.successColor.withValues(alpha: 0.35),
              ),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.mark_email_read_outlined,
                  color: AppTheme.successColor,
                  size: 20,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Zurücksetzen-E-Mail wurde gesendet! Bitte prüfe dein Postfach (auch den Spam-Ordner) und öffne den Link, um ein neues Passwort zu vergeben.',
                    style: TextStyle(fontSize: 12.5, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          _buildErrorBanner(cs, _errorMessage!),
        ],
      ],
    );
  }

  Widget _buildErrorBanner(ColorScheme cs, String text) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: cs.errorContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, size: 18, color: cs.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: cs.error,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
