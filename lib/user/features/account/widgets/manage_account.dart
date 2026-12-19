import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:season_planner/core/theme.dart';
import 'package:season_planner/core/widgets/change_email_dialog.dart';
import 'package:season_planner/core/widgets/change_password_dialog.dart';
import 'package:season_planner/core/widgets/user_avatar.dart';
import 'package:season_planner/user/services/database_service.dart';
import 'package:season_planner/user/user_provider.dart';
import '../../../../user/data/models/user_model_userView.dart';

class ManageAccountView extends StatefulWidget {
  const ManageAccountView({super.key});

  @override
  State<ManageAccountView> createState() => _ManageAccountViewState();
}

class _ManageAccountViewState extends State<ManageAccountView> {
  final _service = DatabaseService();

  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emergencyNameCtrl = TextEditingController();
  final _emergencyRelationCtrl = TextEditingController();
  final _emergencyPhoneCtrl = TextEditingController();
  final _birthDateCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _licenseNumberCtrl = TextEditingController();
  final _licenseRatingsCtrl = TextEditingController();
  final _employmentTypeCtrl = TextEditingController();
  final _activeSinceCtrl = TextEditingController();

  final _firstNameFocus = FocusNode();
  final _emergencyNameFocus = FocusNode();
  final _birthDateFocus = FocusNode();

  bool _editAccountSection = false;
  bool _editEmergencySection = false;
  bool _editPersonalSection = false;
  bool _busy = false;
  bool _uploadingAvatar = false;

  String _initialFirstName = "";
  String _initialLastName = "";
  String _initialEmail = "";
  String _initialPhone = "";
  String _initialEmergencyName = "";
  String _initialEmergencyRelation = "";
  String _initialEmergencyPhone = "";
  String _initialBirthDate = "";
  String _initialAddress = "";
  String _initialLicenseNumber = "";
  String _initialLicenseRatings = "";
  String _initialEmploymentType = "";
  String _initialActiveSince = "";
  bool _initialized = false;

  static const List<String> _relationSuggestions = [
    'Partner/in',
    'Ehepartner/in',
    'Eltern',
    'Geschwister',
    'Freund/in',
  ];

  static const List<String> _employmentSuggestions = [
    'Freier Mitarbeiter',
    'Angestellt',
    'Geschäftsführer/in',
    'Selbstständig',
  ];

  bool get _isEditingAnySection =>
      _editAccountSection || _editEmergencySection || _editPersonalSection;

  bool get _isDirty =>
      _firstNameCtrl.text.trim() != _initialFirstName ||
      _lastNameCtrl.text.trim() != _initialLastName ||
      _phoneCtrl.text.trim() != _initialPhone ||
      _emergencyNameCtrl.text.trim() != _initialEmergencyName ||
      _emergencyRelationCtrl.text.trim() != _initialEmergencyRelation ||
      _emergencyPhoneCtrl.text.trim() != _initialEmergencyPhone ||
      _birthDateCtrl.text.trim() != _initialBirthDate ||
      _addressCtrl.text.trim() != _initialAddress ||
      _licenseNumberCtrl.text.trim() != _initialLicenseNumber ||
      _licenseRatingsCtrl.text.trim() != _initialLicenseRatings ||
      _employmentTypeCtrl.text.trim() != _initialEmploymentType ||
      _activeSinceCtrl.text.trim() != _initialActiveSince;

  bool get _showBottomActionBar => _isEditingAnySection || _isDirty;

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _emergencyNameCtrl.dispose();
    _emergencyRelationCtrl.dispose();
    _emergencyPhoneCtrl.dispose();
    _birthDateCtrl.dispose();
    _addressCtrl.dispose();
    _licenseNumberCtrl.dispose();
    _licenseRatingsCtrl.dispose();
    _employmentTypeCtrl.dispose();
    _activeSinceCtrl.dispose();
    _firstNameFocus.dispose();
    _emergencyNameFocus.dispose();
    _birthDateFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = context.read<UserProvider>().user;
    if (!_initialized && user != null) {
      _initialized = true;
      _loadControllersFromUser(user);
      _resetLocks();
    }
  }

  void _resetLocks() {
    _editAccountSection = false;
    _editEmergencySection = false;
    _editPersonalSection = false;
  }

  void _loadControllersFromUser(UserModelUserView user) {
    final parts = user.name.trim().split(RegExp(r"\s+"));
    final first = parts.isNotEmpty ? parts.first : "";
    final last = parts.length > 1 ? parts.sublist(1).join(" ") : "";

    _initialFirstName = first;
    _initialLastName = last;
    _initialEmail = user.mail;
    _initialPhone = user.phone;
    _initialEmergencyName = user.emergencyContactName;
    _initialEmergencyRelation = user.emergencyContactRelation;
    _initialEmergencyPhone = user.emergencyContactPhone;
    _initialBirthDate = user.birthDate;
    _initialAddress = user.address;
    _initialLicenseNumber = user.licenseNumber;
    _initialLicenseRatings = user.licenseRatings;
    _initialEmploymentType = user.employmentType;
    _initialActiveSince = user.activeSince;

    _firstNameCtrl.text = _initialFirstName;
    _lastNameCtrl.text = _initialLastName;
    _emailCtrl.text = _initialEmail;
    _phoneCtrl.text = _initialPhone;
    _emergencyNameCtrl.text = _initialEmergencyName;
    _emergencyRelationCtrl.text = _initialEmergencyRelation;
    _emergencyPhoneCtrl.text = _initialEmergencyPhone;
    _birthDateCtrl.text = _initialBirthDate;
    _addressCtrl.text = _initialAddress;
    _licenseNumberCtrl.text = _initialLicenseNumber;
    _licenseRatingsCtrl.text = _initialLicenseRatings;
    _employmentTypeCtrl.text = _initialEmploymentType;
    _activeSinceCtrl.text = _initialActiveSince;
  }

  void _discard(UserModelUserView user) {
    setState(() {
      _loadControllersFromUser(user);
      _resetLocks();
    });
    FocusScope.of(context).unfocus();
  }

  void _toggleSection({
    required bool currentlyEditing,
    required void Function(bool v) setEditing,
    FocusNode? focusNode,
  }) {
    if (_busy) return;
    final next = !currentlyEditing;
    setState(() => setEditing(next));
    if (next && focusNode != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        FocusScope.of(context).requestFocus(focusNode);
      });
    } else if (!next) {
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> _openChangeEmail(UserModelUserView user) async {
    final updatedEmail = await showChangeEmailDialog(
      context: context,
      currentEmail: user.mail,
    );
    if (updatedEmail != null && updatedEmail.isNotEmpty && mounted) {
      setState(() {
        _initialEmail = updatedEmail;
        _emailCtrl.text = updatedEmail;
      });
    }
  }

  Future<void> _pickAndUploadAvatar(UserModelUserView user) async {
    if (_busy || _uploadingAvatar) return;
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;
      final file = picked.files.first;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        _toast('Bilddatei konnte nicht gelesen werden.');
        return;
      }
      if (bytes.length > 25 * 1024 * 1024) {
        _toast('Das Bild darf maximal 25 MB groß sein.');
        return;
      }

      setState(() => _uploadingAvatar = true);
      final uploaded = await _service.uploadUserAvatar(
        bytes: bytes,
        filename: file.name,
        oldAvatarFileId: user.avatarFileId,
      );
      if (!mounted) return;
      if (uploaded == null) {
        _toast('Upload des Profilbilds fehlgeschlagen.');
        return;
      }
      final updated = user.copyWith(
        avatarUrl: uploaded.url,
        avatarFileId: uploaded.fileId,
      );
      context.read<UserProvider>().setUser(updated);
      _toast('Profilbild aktualisiert.');
    } catch (e) {
      _toast('Profilbild-Upload fehlgeschlagen: $e');
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _removeAvatar(UserModelUserView user) async {
    if (_busy || _uploadingAvatar || user.avatarUrl.isEmpty) return;
    setState(() => _uploadingAvatar = true);
    try {
      final ok = await _service.removeUserAvatar(
        oldAvatarFileId: user.avatarFileId,
      );
      if (!mounted) return;
      if (ok) {
        context.read<UserProvider>().setUser(
              user.copyWith(avatarUrl: '', avatarFileId: ''),
            );
        _toast('Profilbild entfernt.');
      } else {
        _toast('Profilbild konnte nicht entfernt werden.');
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _save(UserModelUserView user) async {
    final firstName = _firstNameCtrl.text.trim();
    final lastName = _lastNameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final emergencyName = _emergencyNameCtrl.text.trim();
    final emergencyRelation = _emergencyRelationCtrl.text.trim();
    final emergencyPhone = _emergencyPhoneCtrl.text.trim();
    final birthDate = _birthDateCtrl.text.trim();
    final address = _addressCtrl.text.trim();
    final licenseNumber = _licenseNumberCtrl.text.trim();
    final licenseRatings = _licenseRatingsCtrl.text.trim();
    final employmentType = _employmentTypeCtrl.text.trim();
    final activeSince = _activeSinceCtrl.text.trim();

    if (firstName.isEmpty) {
      _toast("Vorname ist erforderlich.");
      return;
    }
    if (lastName.isEmpty) {
      _toast("Nachname ist erforderlich.");
      return;
    }

    setState(() => _busy = true);
    try {
      final ok = await _service.updateAccount(
        firstName: firstName,
        lastName: lastName,
        phone: phone,
        emergencyContactName: emergencyName,
        emergencyContactRelation: emergencyRelation,
        emergencyContactPhone: emergencyPhone,
        birthDate: birthDate,
        address: address,
        licenseNumber: licenseNumber,
        licenseRatings: licenseRatings,
        employmentType: employmentType,
        activeSince: activeSince,
      );

      if (!ok) {
        _toast("Speichern fehlgeschlagen.");
        return;
      }

      if (!mounted) return;
      final refreshed = await _service.getUserInformation();
      if (refreshed != null && mounted) {
        context.read<UserProvider>().setUser(refreshed);
        setState(() {
          _loadControllersFromUser(refreshed);
          _resetLocks();
        });
      } else {
        setState(() => _resetLocks());
      }
      FocusScope.of(context).unfocus();
      _toast("Änderungen gespeichert.");
    } catch (e) {
      _toast("Speichern fehlgeschlagen: $e");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickBirthDate() async {
    if (_busy || !_editPersonalSection) return;
    DateTime initial = DateTime(1990, 1, 1);
    final raw = _birthDateCtrl.text.trim();
    final m = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$').firstMatch(raw);
    if (m != null) {
      final d = int.tryParse(m.group(1)!);
      final mo = int.tryParse(m.group(2)!);
      final y = int.tryParse(m.group(3)!);
      if (d != null && mo != null && y != null && y >= 1920 && y <= 2020) {
        initial = DateTime(y, mo, d);
      }
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1930, 1, 1),
      lastDate: DateTime.now(),
      helpText: 'Geburtsdatum auswählen',
    );
    if (picked == null || !mounted) return;
    final dd = picked.day.toString().padLeft(2, '0');
    final mm = picked.month.toString().padLeft(2, '0');
    setState(() {
      _birthDateCtrl.text = '$dd.$mm.${picked.year}';
    });
  }

  InputDecoration _dec(
    BuildContext context, {
    required String label,
    required bool isEditing,
    String? hint,
    IconData? prefixIcon,
  }) {
    final cs = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon != null ? Icon(prefixIcon) : null,
      filled: true,
      fillColor: !isEditing
          ? cs.surfaceContainerHighest.withValues(alpha: 0.45)
          : cs.surface,
    );
  }

  Widget _buildSectionHeader({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String title,
    required bool isEditing,
    required VoidCallback onToggle,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: cs.onSurface,
            ),
          ),
        ),
        IconButton(
          tooltip: isEditing ? 'Bereich sperren' : 'Bereich bearbeiten',
          visualDensity: VisualDensity.compact,
          onPressed: _busy ? null : onToggle,
          icon: Icon(
            isEditing ? Icons.lock_open_rounded : Icons.edit_outlined,
            size: 20,
            color: isEditing ? cs.primary : cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>().user;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_initialized && user.mail != _initialEmail) {
      _initialEmail = user.mail;
      _emailCtrl.text = user.mail;
    }

    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text("Persönliche Daten")),
      body: SafeArea(
        child: Column(
          children: [
            if (_busy || _uploadingAvatar)
              const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                children: [
                  // Profilbild-Karte
                  Card(
                    elevation: 0,
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: cs.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Stack(
                            children: [
                              UserAvatar(
                                avatarUrl: user.avatarUrl,
                                name: user.name,
                                radius: 36,
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Material(
                                  color: cs.primary,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: _uploadingAvatar || _busy
                                        ? null
                                        : () => _pickAndUploadAvatar(user),
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(
                                        Icons.camera_alt_outlined,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Profilbild',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Wird in Events neben deiner Position sowie in der Team-Übersicht angezeigt.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    FilledButton.tonalIcon(
                                      onPressed: _uploadingAvatar || _busy
                                          ? null
                                          : () => _pickAndUploadAvatar(user),
                                      icon: const Icon(
                                        Icons.upload_outlined,
                                        size: 17,
                                      ),
                                      label: Text(
                                        user.avatarUrl.isEmpty
                                            ? 'Bild hochladen'
                                            : 'Bild ändern',
                                      ),
                                    ),
                                    if (user.avatarUrl.isNotEmpty)
                                      TextButton.icon(
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppTheme.dangerColor,
                                        ),
                                        onPressed: _uploadingAvatar || _busy
                                            ? null
                                            : () => _removeAvatar(user),
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          size: 17,
                                        ),
                                        label: const Text('Entfernen'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Kontodaten-Sektion
                  Card(
                    elevation: 0,
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.22),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: _editAccountSection
                            ? cs.primary.withValues(alpha: 0.45)
                            : cs.outlineVariant,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSectionHeader(
                            context: context,
                            icon: Icons.person_outline_rounded,
                            iconColor: cs.primary,
                            title: 'Kontodaten',
                            isEditing: _editAccountSection,
                            onToggle: () => _toggleSection(
                              currentlyEditing: _editAccountSection,
                              setEditing: (v) => _editAccountSection = v,
                              focusNode: _firstNameFocus,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _firstNameCtrl,
                                  focusNode: _firstNameFocus,
                                  readOnly: _busy || !_editAccountSection,
                                  showCursor: !_busy && _editAccountSection,
                                  decoration: _dec(
                                    context,
                                    label: "Vorname",
                                    isEditing: _editAccountSection,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _lastNameCtrl,
                                  readOnly: _busy || !_editAccountSection,
                                  showCursor: !_busy && _editAccountSection,
                                  decoration: _dec(
                                    context,
                                    label: "Nachname",
                                    isEditing: _editAccountSection,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // E-Mail bleibt immer schreibgeschützt & grau hinterlegt –
                          // Änderung ausschließlich über den verifizierten Dialog.
                          TextField(
                            controller: _emailCtrl,
                            readOnly: true,
                            showCursor: false,
                            enableInteractiveSelection: true,
                            decoration: _dec(
                              context,
                              label: "E-Mail (Login-Adresse)",
                              prefixIcon: Icons.email_outlined,
                              isEditing: false,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            readOnly: _busy || !_editAccountSection,
                            showCursor: !_busy && _editAccountSection,
                            decoration: _dec(
                              context,
                              label: "Telefon (optional)",
                              prefixIcon: Icons.phone_outlined,
                              isEditing: _editAccountSection,
                              hint: "z. B. +49 123 456789",
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => _openChangeEmail(user),
                                icon: const Icon(
                                  Icons.alternate_email_rounded,
                                  size: 18,
                                ),
                                label: const Text('E-Mail ändern'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => showChangePasswordDialog(
                                          context: context,
                                          userEmail: user.mail,
                                        ),
                                icon: const Icon(
                                  Icons.lock_reset_outlined,
                                  size: 18,
                                ),
                                label: const Text('Passwort ändern'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Notfallkontakt-Sektion
                  Card(
                    elevation: 0,
                    color: AppTheme.dangerColor.withValues(alpha: 0.05),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: _editEmergencySection
                            ? AppTheme.dangerColor.withValues(alpha: 0.7)
                            : AppTheme.dangerColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSectionHeader(
                            context: context,
                            icon: Icons.emergency_outlined,
                            iconColor: AppTheme.dangerColor,
                            title: 'Notfallkontakt',
                            isEditing: _editEmergencySection,
                            onToggle: () => _toggleSection(
                              currentlyEditing: _editEmergencySection,
                              setEditing: (v) => _editEmergencySection = v,
                              focusNode: _emergencyNameFocus,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Wird für Flugschul-Admins hinterlegt, damit im Notfall schnell eine Vertrauensperson erreicht werden kann.',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _emergencyNameCtrl,
                            focusNode: _emergencyNameFocus,
                            readOnly: _busy || !_editEmergencySection,
                            showCursor: !_busy && _editEmergencySection,
                            decoration: _dec(
                              context,
                              label: 'Name des Notfallkontakts',
                              hint: 'z. B. Maria Muster',
                              prefixIcon: Icons.person_outline,
                              isEditing: _editEmergencySection,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _emergencyRelationCtrl,
                            readOnly: _busy || !_editEmergencySection,
                            showCursor: !_busy && _editEmergencySection,
                            decoration: _dec(
                              context,
                              label: 'Beziehung',
                              hint: 'z. B. Partner/in, Eltern, Freund/in',
                              prefixIcon: Icons.favorite_border,
                              isEditing: _editEmergencySection,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          if (_editEmergencySection) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: _relationSuggestions.map((label) {
                                final selected = _emergencyRelationCtrl.text
                                        .trim()
                                        .toLowerCase() ==
                                    label.toLowerCase();
                                return ChoiceChip(
                                  label: Text(
                                    label,
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  selected: selected,
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) {
                                    setState(() {
                                      _emergencyRelationCtrl.text = label;
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                          const SizedBox(height: 10),
                          TextField(
                            controller: _emergencyPhoneCtrl,
                            keyboardType: TextInputType.phone,
                            readOnly: _busy || !_editEmergencySection,
                            showCursor: !_busy && _editEmergencySection,
                            decoration: _dec(
                              context,
                              label: 'Telefonnummer (Notfallkontakt)',
                              hint: 'z. B. +49 170 1234567',
                              prefixIcon: Icons.phone_in_talk_outlined,
                              isEditing: _editEmergencySection,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                size: 15,
                                color: cs.onSurfaceVariant,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Datenschutz-Hinweis: Bitte informiere deinen Notfallkontakt darüber, dass seine Kontaktdaten hier für den Notfall hinterlegt und für Admins deiner Flugschulen einsehbar sind.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.35,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Personal- & Lizenzdaten (ÖAeC Audit / Stellenbesetzungsplan)
                  Card(
                    elevation: 0,
                    color: cs.primary.withValues(alpha: 0.04),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: _editPersonalSection
                            ? cs.primary.withValues(alpha: 0.55)
                            : cs.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSectionHeader(
                            context: context,
                            icon: Icons.badge_outlined,
                            iconColor: cs.primary,
                            title: 'Personal- & Lizenzdaten',
                            isEditing: _editPersonalSection,
                            onToggle: () => _toggleSection(
                              currentlyEditing: _editPersonalSection,
                              setEditing: (v) => _editPersonalSection = v,
                              focusNode: _birthDateFocus,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _birthDateCtrl,
                                  focusNode: _birthDateFocus,
                                  readOnly: _busy || !_editPersonalSection,
                                  showCursor: !_busy && _editPersonalSection,
                                  decoration: _dec(
                                    context,
                                    label: 'Geburtsdatum',
                                    hint: 'TT.MM.JJJJ',
                                    prefixIcon: Icons.cake_outlined,
                                    isEditing: _editPersonalSection,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              if (_editPersonalSection) ...[
                                const SizedBox(width: 8),
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: IconButton.filledTonal(
                                    tooltip: 'Datum auswählen',
                                    onPressed: _busy ? null : _pickBirthDate,
                                    icon: const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _addressCtrl,
                            maxLines: 2,
                            minLines: 1,
                            readOnly: _busy || !_editPersonalSection,
                            showCursor: !_busy && _editPersonalSection,
                            decoration: _dec(
                              context,
                              label: 'Anschrift',
                              hint: 'Straße Nr., PLZ Ort',
                              prefixIcon: Icons.home_outlined,
                              isEditing: _editPersonalSection,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _licenseNumberCtrl,
                            readOnly: _busy || !_editPersonalSection,
                            showCursor: !_busy && _editPersonalSection,
                            decoration: _dec(
                              context,
                              label: 'Scheinnummer / Lizenz-Nr.',
                              hint: 'z. B. AT.FCL.12345 oder ÖAeC-Scheinnummer',
                              prefixIcon: Icons.credit_card_outlined,
                              isEditing: _editPersonalSection,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _licenseRatingsCtrl,
                            maxLines: 2,
                            minLines: 1,
                            readOnly: _busy || !_editPersonalSection,
                            showCursor: !_busy && _editPersonalSection,
                            decoration: _dec(
                              context,
                              label: 'Berechtigungen',
                              hint:
                                  'z. B. Paragleiter SoPi, Tandempilot, Fluglehrer',
                              prefixIcon: Icons.verified_outlined,
                              isEditing: _editPersonalSection,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _employmentTypeCtrl,
                            readOnly: _busy || !_editPersonalSection,
                            showCursor: !_busy && _editPersonalSection,
                            decoration: _dec(
                              context,
                              label: 'Beschäftigungsart',
                              hint: 'z. B. Freier Mitarbeiter, Angestellt',
                              prefixIcon: Icons.work_outline,
                              isEditing: _editPersonalSection,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          if (_editPersonalSection) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: _employmentSuggestions.map((label) {
                                final selected = _employmentTypeCtrl.text
                                        .trim()
                                        .toLowerCase() ==
                                    label.toLowerCase();
                                return ChoiceChip(
                                  label: Text(
                                    label,
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  selected: selected,
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) {
                                    setState(() {
                                      _employmentTypeCtrl.text = label;
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                          const SizedBox(height: 10),
                          TextField(
                            controller: _activeSinceCtrl,
                            readOnly: _busy || !_editPersonalSection,
                            showCursor: !_busy && _editPersonalSection,
                            decoration: _dec(
                              context,
                              label: 'Tätig seit',
                              hint: 'z. B. 03/2021 oder 2021',
                              prefixIcon: Icons.event_available_outlined,
                              isEditing: _editPersonalSection,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_showBottomActionBar)
              Container(
                decoration: BoxDecoration(
                  color: cs.surface,
                  border: Border(
                    top: BorderSide(color: cs.outlineVariant),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busy ? null : () => _discard(user),
                            child: const Text("Verwerfen"),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: (!_isDirty || _busy)
                                ? null
                                : () => _save(user),
                            child: const Text("Speichern"),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
