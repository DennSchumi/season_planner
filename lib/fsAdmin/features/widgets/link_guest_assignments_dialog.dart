import 'package:flutter/material.dart';
import 'package:season_planner/core/data/enums/event_user_status_enum.dart';
import 'package:season_planner/core/theme.dart';
import 'package:season_planner/fsAdmin/data/models/flight_school_model_flight_school_view.dart';
import 'package:season_planner/fsAdmin/data/models/user_summary_flight_school_view.dart';
import 'package:season_planner/fsAdmin/services/flight_school_service.dart';

/// Prüft nach dem Bestätigen einer Beitrittsanfrage alle Events der Flugschule
/// auf vorab eingetragene Platzhalter-Stellen (ohne Account) mit passendem Namen.
/// Falls Treffer gefunden werden, öffnet ein Auswahl-Popup zur Verknüpfung.
/// Gibt die Anzahl der tatsächlich verknüpften Stellen zurück.
Future<int> checkAndLinkGuestAssignmentsForMember({
  required BuildContext context,
  required FlightSchoolModelFlightSchoolView flightSchool,
  required UserSummary member,
}) async {
  final memberName = member.displayName.trim();
  if (memberName.isEmpty || member.id.trim().isEmpty) return 0;

  final matches = await FlightSchoolService().findMatchingGuestAssignments(
    flightSchool: flightSchool,
    memberName: memberName,
  );
  if (matches.isEmpty || !context.mounted) return 0;

  final linked = await showDialog<int>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _LinkGuestAssignmentsDialog(
      flightSchool: flightSchool,
      member: member,
      matches: matches,
    ),
  );
  return linked ?? 0;
}

class _LinkGuestAssignmentsDialog extends StatefulWidget {
  final FlightSchoolModelFlightSchoolView flightSchool;
  final UserSummary member;
  final List<GuestAssignmentMatch> matches;

  const _LinkGuestAssignmentsDialog({
    required this.flightSchool,
    required this.member,
    required this.matches,
  });

  @override
  State<_LinkGuestAssignmentsDialog> createState() =>
      _LinkGuestAssignmentsDialogState();
}

class _LinkGuestAssignmentsDialogState
    extends State<_LinkGuestAssignmentsDialog> {
  late final Set<String> _selectedIds;
  EventUserStatusEnum _targetStatus =
      EventUserStatusEnum.accepted_flight_school;
  bool _saving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    // Zukünftige/laufende Events vorauswählen, vergangene standardmäßig abgewählt
    _selectedIds = {
      for (final m in widget.matches)
        if (!m.isPast) m.assignmentId,
    };
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  String _fmtDateRange(GuestAssignmentMatch m) {
    final s = m.member.effectiveStart(m.event.startTime);
    final e = m.member.effectiveEnd(m.event.endTime);
    final sameDay = s.year == e.year && s.month == e.month && s.day == e.day;
    final range = sameDay
        ? _fmtDate(s)
        : '${s.day.toString().padLeft(2, '0')}.${s.month.toString().padLeft(2, '0')}. – ${_fmtDate(e)}';
    if (m.member.hasCustomPeriod) {
      return '$range (Teilzeitraum)';
    }
    return range;
  }

  Future<void> _submit() async {
    if (_saving || _selectedIds.isEmpty) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final chosen = widget.matches
          .where((m) => _selectedIds.contains(m.assignmentId))
          .toList();
      final count = await FlightSchoolService().linkGuestAssignmentsToMember(
        flightSchool: widget.flightSchool,
        matches: chosen,
        userId: widget.member.id,
        memberName: widget.member.displayName,
        targetStatus: _targetStatus,
        member: widget.member,
        autoAssignRolesAndQualifications: true,
      );
      if (!mounted) return;
      Navigator.of(context).pop(count);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = widget.matches.length;
    final selectedCount = _selectedIds.length;
    final pastCount = widget.matches.where((m) => m.isPast).length;
    final selectedMatches = widget.matches
        .where((m) => _selectedIds.contains(m.assignmentId))
        .toList();
    final derived = FlightSchoolService.collectRolesAndQualificationsForMatches(
      flightSchool: widget.flightSchool,
      matches: selectedMatches,
    );

    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 16, 8),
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
              Icons.link_rounded,
              color: AppTheme.primaryColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Stellen im Dienstplan gefunden',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.65,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Für „${widget.member.displayName}“ ${total == 1 ? 'wurde 1 vorab ohne Account eingetragene Stelle' : 'wurden $total vorab ohne Account eingetragene Stellen'} gefunden. Möchtest du diese direkt dem Account zuordnen?',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),

              // Status-Auswahl (Direkt fest einteilen vs. Zur Bestätigung anfragen)
              SegmentedButton<EventUserStatusEnum>(
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                ),
                segments: const [
                  ButtonSegment(
                    value: EventUserStatusEnum.accepted_flight_school,
                    label: Text(
                      'Direkt fest einteilen',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  ButtonSegment(
                    value: EventUserStatusEnum.pending_user,
                    label: Text(
                      'Zur Bestätigung anfragen',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
                selected: {_targetStatus},
                onSelectionChanged: _saving
                    ? null
                    : (sel) => setState(() => _targetStatus = sel.first),
              ),
              const SizedBox(height: 10),

              // Auswahl-Leiste
              Row(
                children: [
                  Text(
                    '$selectedCount von $total ausgewählt',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                              _selectedIds
                                ..clear()
                                ..addAll(
                                  widget.matches.map((m) => m.assignmentId),
                                );
                            }),
                    child: const Text('Alle', style: TextStyle(fontSize: 12)),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: _saving
                        ? null
                        : () => setState(() => _selectedIds.clear()),
                    child: const Text('Keine', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              if (pastCount > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'Hinweis: Vergangene Events sind standardmäßig abgewählt und können bei Bedarf mit angehakt werden.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),

              // Trefferliste
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: widget.matches.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (_, i) {
                    final m = widget.matches[i];
                    final checked = _selectedIds.contains(m.assignmentId);
                    return Container(
                      decoration: BoxDecoration(
                        color: m.isPast
                            ? cs.surfaceContainerHighest.withValues(alpha: 0.35)
                            : cs.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: checked
                              ? AppTheme.primaryColor.withValues(alpha: 0.55)
                              : cs.outlineVariant.withValues(alpha: 0.7),
                        ),
                      ),
                      child: CheckboxListTile(
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        value: checked,
                        onChanged: _saving
                            ? null
                            : (v) {
                                setState(() {
                                  if (v == true) {
                                    _selectedIds.add(m.assignmentId);
                                  } else {
                                    _selectedIds.remove(m.assignmentId);
                                  }
                                });
                              },
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                m.event.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            if (m.isPast)
                              Container(
                                margin: const EdgeInsets.only(left: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: cs.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'vergangen',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_fmtDateRange(m)} · ${m.member.roleLabel}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Eingetragen als „${m.member.name.trim()}“',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: cs.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              if (derived.roles.isNotEmpty ||
                  derived.qualificationNames.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryTint.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.primaryColor.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        size: 18,
                        color: AppTheme.primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Wird automatisch im Profil zugewiesen:',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (derived.roles.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Rollen: ${derived.roles.join(', ')}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                            if (derived.qualificationNames.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Verknüpfte Qualifikationen: ${derived.qualificationNames.join(', ')}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorText!,
                  style: TextStyle(
                    color: cs.error,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(0),
          child: const Text('Überspringen'),
        ),
        FilledButton.icon(
          onPressed: (_saving || selectedCount == 0) ? null : _submit,
          icon: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.link_rounded, size: 18),
          label: Text(
            selectedCount == 1
                ? '1 Stelle zuordnen'
                : '$selectedCount Stellen zuordnen',
          ),
        ),
      ],
    );
  }
}
