import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:season_planner/core/data/enums/event_role_enum.dart';
import 'package:season_planner/core/data/enums/event_status_enum.dart';
import 'package:season_planner/core/data/enums/event_user_status_enum.dart';
import 'package:season_planner/core/data/models/event_model.dart';
import 'package:season_planner/core/data/models/planning_period_model.dart';
import 'package:season_planner/core/data/models/tandem_model.dart';
import 'package:season_planner/core/services/holiday_calendar_service.dart';
import 'package:season_planner/core/services/tandem_service.dart';
import 'package:season_planner/core/theme.dart';
import 'package:season_planner/core/widgets/user_avatar.dart';
import 'package:season_planner/core/widgets/ux_components.dart';
import 'package:season_planner/fsAdmin/data/models/flight_school_model_flight_school_view.dart';
import 'package:season_planner/fsAdmin/data/models/user_summary_flight_school_view.dart';
import 'package:season_planner/fsAdmin/services/flight_school_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Öffnet die Admin-Jahrestabelle im Browser-Vollbildmodus (ohne Sidebar/AppBar).
Future<int?> openAdminYearTableFullscreen(
  BuildContext context, {
  required FlightSchoolModelFlightSchoolView Function(BuildContext)
  watchFlightSchool,
  required List<AvailabilitySubmission> availabilityEntries,
  required Future<void> Function(int year) onEnsureYearLoaded,
  required void Function(BuildContext ctx, Event event) onEventTap,
  required void Function(BuildContext ctx, DateTime date) onCreateEventForDay,
  required Future<void> Function(Event updatedEvent) onSaveEvent,
  void Function(BuildContext ctx, DateTime date)? onAdminAssignTandem,
  void Function(BuildContext ctx, DateTime date)? onManageTandemDemand,
  Future<void> Function(TandemDuty duty, bool approve)? onDecideTandemDuty,
  Future<void> Function(TandemDuty duty)? onDeleteTandemDuty,
  required int initialYear,
  required int initialMonth,
}) {
  return Navigator.of(context, rootNavigator: true).push<int>(
    PageRouteBuilder<int>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 180),
      reverseTransitionDuration: const Duration(milliseconds: 140),
      pageBuilder: (ctx, _, __) {
        final liveFs = watchFlightSchool(ctx);
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () {
              Navigator.of(ctx).maybePop();
            },
          },
          child: Focus(
            autofocus: true,
            child: Scaffold(
              body: SafeArea(
                child: AdminYearTableView(
                  flightSchool: liveFs,
                  availabilityEntries: availabilityEntries,
                  onEnsureYearLoaded: onEnsureYearLoaded,
                  onEventTap: (ev) => onEventTap(ctx, ev),
                  onCreateEventForDay: (d) => onCreateEventForDay(ctx, d),
                  onSaveEvent: onSaveEvent,
                  onAdminAssignTandem: onAdminAssignTandem == null
                      ? null
                      : (d) => onAdminAssignTandem(ctx, d),
                  onManageTandemDemand: onManageTandemDemand == null
                      ? null
                      : (d) => onManageTandemDemand(ctx, d),
                  onDecideTandemDuty: onDecideTandemDuty,
                  onDeleteTandemDuty: onDeleteTandemDuty,
                  initialYear: initialYear,
                  initialMonth: initialMonth,
                  isFullscreen: true,
                  onToggleFullscreen: () => Navigator.of(ctx).maybePop(),
                ),
              ),
            ),
          ),
        );
      },
      transitionsBuilder: (_, anim, __, child) =>
          FadeTransition(opacity: anim, child: child),
    ),
  );
}

class AdminYearTableView extends StatefulWidget {
  final FlightSchoolModelFlightSchoolView flightSchool;
  final List<AvailabilitySubmission> availabilityEntries;
  final Future<void> Function(int year) onEnsureYearLoaded;
  final void Function(Event event) onEventTap;
  final void Function(DateTime date) onCreateEventForDay;
  final Future<void> Function(Event updatedEvent) onSaveEvent;
  final void Function(DateTime date)? onAdminAssignTandem;
  final void Function(DateTime date)? onManageTandemDemand;
  final Future<void> Function(TandemDuty duty, bool approve)?
  onDecideTandemDuty;
  final Future<void> Function(TandemDuty duty)? onDeleteTandemDuty;

  final int initialYear;
  final int initialMonth;
  final bool isFullscreen;
  final VoidCallback? onToggleFullscreen;
  final ValueChanged<int>? onYearChanged;

  const AdminYearTableView({
    super.key,
    required this.flightSchool,
    required this.availabilityEntries,
    required this.onEnsureYearLoaded,
    required this.onEventTap,
    required this.onCreateEventForDay,
    required this.onSaveEvent,
    this.onAdminAssignTandem,
    this.onManageTandemDemand,
    this.onDecideTandemDuty,
    this.onDeleteTandemDuty,
    required this.initialYear,
    required this.initialMonth,
    this.isFullscreen = false,
    this.onToggleFullscreen,
    this.onYearChanged,
  });

  @override
  State<AdminYearTableView> createState() => _AdminYearTableViewState();
}

class _AdminYearTableViewState extends State<AdminYearTableView> {
  static const _kPrefHolAt = 'sp_admin_table_hol_at';
  static const _kPrefHolDeBy = 'sp_admin_table_hol_deby';
  static const _kPrefSchoolAt = 'sp_admin_table_school_at';
  static const _kPrefZoom = 'sp_admin_table_zoom';

  static const _monthShort = [
    'Jan',
    'Feb',
    'Mär',
    'Apr',
    'Mai',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Okt',
    'Nov',
    'Dez',
  ];
  static const _monthFull = [
    'Januar',
    'Februar',
    'März',
    'April',
    'Mai',
    'Juni',
    'Juli',
    'August',
    'September',
    'Oktober',
    'November',
    'Dezember',
  ];
  static const _weekdayShort = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

  static const List<double> _zoomWidths = [52.0, 74.0, 100.0];
  static const double _eventRowH = 30.0;
  static const double _roleRowH = 26.0;
  static const double _sectionRowH = 29.0;
  static const double _tandemRowH = 26.0;
  static const double _memberRowH = 26.0;
  static const double _gapRowH = 8.0;

  late int _year;
  late int _activeMonth;
  int _zoomIdx = 1;

  bool _showHolidaysAT = true;
  bool _showHolidaysDEBY = true;
  bool _showSchoolHolidaysAT = true;

  bool _matrixExpanded = true;
  bool _tandemExpanded = true;
  bool _onlyHighlightOpen = false;
  bool _dismissedPortraitHint = false;
  String? _highlightedUserId;
  String? _matrixRoleFilter;

  final ScrollController _headerHScroll = ScrollController();
  final ScrollController _bodyHScroll = ScrollController();
  final ScrollController _vScroll = ScrollController();
  bool _syncingHScroll = false;

  late List<DateTime> _days;
  late Map<int, DayHolidayInfo> _holidayMap;

  double get _colW => _zoomWidths[_zoomIdx];
  bool get _hasHolidayRow =>
      _showHolidaysAT || _showHolidaysDEBY || _showSchoolHolidaysAT;

  @override
  void initState() {
    super.initState();
    _year = widget.initialYear;
    _activeMonth = widget.initialMonth.clamp(1, 12);
    _rebuildYearDates();
    _loadPrefs();

    _headerHScroll.addListener(() {
      if (_syncingHScroll || !_bodyHScroll.hasClients) return;
      _syncingHScroll = true;
      _bodyHScroll.jumpTo(
        _headerHScroll.offset.clamp(0.0, _bodyHScroll.position.maxScrollExtent),
      );
      _syncingHScroll = false;
      _updateActiveMonthFromScroll();
    });
    _bodyHScroll.addListener(() {
      if (_syncingHScroll || !_headerHScroll.hasClients) return;
      _syncingHScroll = true;
      _headerHScroll.jumpTo(
        _bodyHScroll.offset.clamp(0.0, _headerHScroll.position.maxScrollExtent),
      );
      _syncingHScroll = false;
      _updateActiveMonthFromScroll();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onEnsureYearLoaded(_year);
      _jumpToMonth(_activeMonth, animate: false);
    });
  }

  @override
  void dispose() {
    _headerHScroll.dispose();
    _bodyHScroll.dispose();
    _vScroll.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    try {
      final sp = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _showHolidaysAT = sp.getBool(_kPrefHolAt) ?? true;
        _showHolidaysDEBY = sp.getBool(_kPrefHolDeBy) ?? true;
        _showSchoolHolidaysAT = sp.getBool(_kPrefSchoolAt) ?? true;
        _zoomIdx = (sp.getInt(_kPrefZoom) ?? 1).clamp(0, 2);
      });
    } catch (_) {}
  }

  Future<void> _savePrefBool(String key, bool val) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(key, val);
    } catch (_) {}
  }

  Future<void> _savePrefInt(String key, int val) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setInt(key, val);
    } catch (_) {}
  }

  void _rebuildYearDates() {
    final totalDays = DateTime.utc(
      _year + 1,
      1,
      1,
    ).difference(DateTime.utc(_year, 1, 1)).inDays;
    _days = List<DateTime>.generate(
      totalDays,
      (i) => DateTime(_year, 1, 1 + i),
      growable: false,
    );
    _holidayMap = HolidayCalendarService.buildYearMap(_year);
  }

  int _dayIndexOf(DateTime d) {
    return DateTime.utc(
      d.year,
      d.month,
      d.day,
    ).difference(DateTime.utc(_year, 1, 1)).inDays;
  }

  void _updateActiveMonthFromScroll() {
    if (!_bodyHScroll.hasClients || _days.isEmpty) return;
    final idx = ((_bodyHScroll.offset + _colW * 1.5) / _colW).floor().clamp(
      0,
      _days.length - 1,
    );
    final m = _days[idx].month;
    if (m != _activeMonth && mounted) {
      setState(() => _activeMonth = m);
    }
  }

  void _jumpToDayIndex(int idx, {bool animate = true}) {
    if (!_bodyHScroll.hasClients) return;
    final rawOffset = (idx * _colW).clamp(
      0.0,
      _bodyHScroll.position.maxScrollExtent,
    );
    if (animate) {
      _bodyHScroll.animateTo(
        rawOffset,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _bodyHScroll.jumpTo(rawOffset);
    }
  }

  void _jumpToMonth(int month, {bool animate = true}) {
    final idx = _dayIndexOf(
      DateTime(_year, month, 1),
    ).clamp(0, _days.length - 1);
    setState(() => _activeMonth = month);
    _jumpToDayIndex(idx, animate: animate);
  }

  void _jumpToToday() {
    final now = DateTime.now();
    if (now.year != _year) {
      _changeYear(now.year, targetMonth: now.month, jumpToTodayDay: true);
      return;
    }
    final idx = (_dayIndexOf(now) - 2).clamp(0, _days.length - 1);
    _jumpToDayIndex(idx);
  }

  void _changeYear(
    int nextYear, {
    int? targetMonth,
    bool jumpToTodayDay = false,
  }) {
    setState(() {
      _year = nextYear;
      _activeMonth = targetMonth ?? 1;
      _rebuildYearDates();
    });
    widget.onYearChanged?.call(nextYear);
    widget.onEnsureYearLoaded(nextYear);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (jumpToTodayDay) {
        final idx = (_dayIndexOf(DateTime.now()) - 2).clamp(
          0,
          _days.length - 1,
        );
        _jumpToDayIndex(idx, animate: false);
      } else {
        _jumpToMonth(_activeMonth, animate: false);
      }
    });
  }

  void _setZoom(int idx) {
    if (idx == _zoomIdx) return;
    final currentDay = _bodyHScroll.hasClients
        ? (_bodyHScroll.offset / _colW).round().clamp(0, _days.length - 1)
        : 0;
    setState(() => _zoomIdx = idx);
    _savePrefInt(_kPrefZoom, idx);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _jumpToDayIndex(currentDay, animate: false);
    });
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_bodyHScroll.hasClients) return;
    final keys = HardwareKeyboard.instance.logicalKeysPressed;
    final shiftHeld =
        keys.contains(LogicalKeyboardKey.shiftLeft) ||
        keys.contains(LogicalKeyboardKey.shiftRight);
    final dx = event.scrollDelta.dx;
    final dy = event.scrollDelta.dy;
    final horizontalDelta = dx.abs() > 0.1 ? dx : (shiftHeld ? dy : 0.0);
    if (horizontalDelta.abs() < 0.1) return;
    final target = (_bodyHScroll.offset + horizontalDelta).clamp(
      0.0,
      _bodyHScroll.position.maxScrollExtent,
    );
    _bodyHScroll.jumpTo(target);
  }

  // ==================== DATEN-AUFBEREITUNG ====================

  _YearPlanData _buildPlanData() {
    final fs = widget.flightSchool;
    final dayCount = _days.length;
    final yearStart = DateTime(_year, 1, 1);
    final yearEnd = DateTime(_year, 12, 31, 23, 59, 59);

    // 1) Events im gewählten Jahr filtern & sortieren
    final yearEvents =
        fs.events
            .where(
              (e) =>
                  !e.endTime.isBefore(yearStart) &&
                  !e.startTime.isAfter(yearEnd),
            )
            .toList()
          ..sort((a, b) {
            final cmp = a.startTime.compareTo(b.startTime);
            if (cmp != 0) return cmp;
            return b.endTime
                .difference(b.startTime)
                .compareTo(a.endTime.difference(a.startTime));
          });

    // 2) Greedy Interval Packing in Event-Spuren (Spur 1, Spur 2, …)
    final laneEvents = <List<Event>>[];
    final laneLastEnd = <int>[];
    for (final ev in yearEvents) {
      final sIdx = _dayIndexOf(ev.startTime).clamp(0, dayCount - 1);
      final eIdx = _dayIndexOf(ev.endTime).clamp(0, dayCount - 1);
      int chosen = -1;
      for (var i = 0; i < laneLastEnd.length; i++) {
        if (sIdx > laneLastEnd[i]) {
          chosen = i;
          break;
        }
      }
      if (chosen == -1) {
        laneEvents.add([ev]);
        laneLastEnd.add(eIdx);
      } else {
        laneEvents[chosen].add(ev);
        laneLastEnd[chosen] = eIdx;
      }
    }

    // Rollen-Reihenfolge aus Flugschule
    final schoolRoleOrder = <String, int>{};
    for (var i = 0; i < fs.teamRoles.length; i++) {
      schoolRoleOrder[fs.teamRoles[i].name.trim().toLowerCase()] = i;
    }

    // Belegung je Mitarbeiter & Tag für Doppelbuchungs-Erkennung & Matrix
    final userBindingsByDay = List<Map<String, List<_UserDayEntry>>>.generate(
      dayCount,
      (_) => <String, List<_UserDayEntry>>{},
      growable: false,
    );

    String canonicalMemberId(String rawId) {
      if (rawId.trim().isEmpty) return '';
      final m = fs.findMemberByAnyId(rawId);
      return m?.id ?? rawId.trim();
    }

    final lanes = <_EventLaneData>[];
    for (var lIdx = 0; lIdx < laneEvents.length; lIdx++) {
      final evs = laneEvents[lIdx];
      final eventByDay = List<Event?>.filled(dayCount, null);
      final eventStartIdxByDay = List<int>.filled(dayCount, -1);
      final eventEndIdxByDay = List<int>.filled(dayCount, -1);

      // Rollen-Spuren je Rolle in dieser Event-Spur non-overlapping packen:
      // Wenn Mitarbeiter X Mo–Mi und Mitarbeiter Y Do–So denselben „Startplatz“
      // übernehmen, stehen beide sauber nebeneinander auf derselben „Startplatz“-Zeile!
      final tracksByRole = <String, List<List<_RoleSlotCell?>>>{};
      final displayRoleByNorm = <String, String>{};

      for (final ev in evs) {
        final sIdx = _dayIndexOf(ev.startTime).clamp(0, dayCount - 1);
        final eIdx = _dayIndexOf(ev.endTime).clamp(0, dayCount - 1);
        for (var d = sIdx; d <= eIdx; d++) {
          eventByDay[d] = ev;
          eventStartIdxByDay[d] = sIdx;
          eventEndIdxByDay[d] = eIdx;
        }

        // Pro Event alle Slots nach Rolle gruppieren & nach Starttag sortieren
        final slotsByRole =
            <
              String,
              List<
                ({
                  int teamIndex,
                  TeamMember tm,
                  int tmStart,
                  int tmEnd,
                  String label,
                })
              >
            >{};
        for (var tIdx = 0; tIdx < ev.team.length; tIdx++) {
          final tm = ev.team[tIdx];
          final label = tm.roleLabel.trim().isNotEmpty
              ? tm.roleLabel.trim()
              : (tm.role.trim().isNotEmpty ? tm.role.trim() : 'Team');
          final norm = label.toLowerCase();
          displayRoleByNorm.putIfAbsent(norm, () => label);

          final tmStart = _dayIndexOf(
            tm.effectiveStart(ev.startTime),
          ).clamp(sIdx, eIdx);
          final tmEnd = _dayIndexOf(
            tm.effectiveEnd(ev.endTime),
          ).clamp(tmStart, eIdx);

          slotsByRole.putIfAbsent(norm, () => []).add((
            teamIndex: tIdx,
            tm: tm,
            tmStart: tmStart,
            tmEnd: tmEnd,
            label: label,
          ));

          // Für Matrix & Konfliktprüfung nur den tatsächlichen Teilzeitraum zählen
          if (ev.status != EventStatusEnum.canceled &&
              ev.status != EventStatusEnum.draft &&
              tm.hasAccount &&
              !EventRoleEnum.isTeamEventRole(tm.role)) {
            final st = tm.statusEnum;
            final active =
                st == EventUserStatusEnum.accepted_user ||
                st == EventUserStatusEnum.accepted_flight_school ||
                st == EventUserStatusEnum.user_requests_change ||
                st == EventUserStatusEnum.pending_user;
            if (active) {
              final cid = canonicalMemberId(tm.userId);
              if (cid.isNotEmpty) {
                for (var d = tmStart; d <= tmEnd; d++) {
                  userBindingsByDay[d]
                      .putIfAbsent(cid, () => [])
                      .add(
                        _UserDayEntry(
                          label: ev.displayName,
                          role: label,
                          isTandem: false,
                          isPending: st == EventUserStatusEnum.pending_user,
                        ),
                      );
                }
              }
            }
          }
        }

        for (final entry in slotsByRole.entries) {
          final norm = entry.key;
          final items = entry.value
            ..sort((a, b) {
              final c = a.tmStart.compareTo(b.tmStart);
              return c != 0 ? c : a.tmEnd.compareTo(b.tmEnd);
            });
          final tracks = tracksByRole.putIfAbsent(norm, () => []);

          // Teamevent-Einladungen in einer kompakten Summenzeile pro Event bündeln
          if (EventRoleEnum.isTeamEventRole(norm) && items.isNotEmpty) {
            final summaryCell = _RoleSlotCell(
              event: ev,
              member: items.first.tm,
              teamIndex: items.first.teamIndex,
              canonicalUserId: '',
              startIdx: sIdx,
              endIdx: eIdx,
              teamEventSummaryMembers: items.map((x) => x.tm).toList(),
            );
            List<_RoleSlotCell?>? targetTrack;
            for (final tr in tracks) {
              bool free = true;
              for (var d = sIdx; d <= eIdx; d++) {
                if (tr[d] != null) {
                  free = false;
                  break;
                }
              }
              if (free) {
                targetTrack = tr;
                break;
              }
            }
            if (targetTrack == null) {
              targetTrack = List<_RoleSlotCell?>.filled(dayCount, null);
              tracks.add(targetTrack);
            }
            for (var d = sIdx; d <= eIdx; d++) {
              targetTrack[d] = summaryCell;
            }
            continue;
          }

          for (final item in items) {
            final cell = _RoleSlotCell(
              event: ev,
              member: item.tm,
              teamIndex: item.teamIndex,
              canonicalUserId: item.tm.hasAccount
                  ? canonicalMemberId(item.tm.userId)
                  : '',
              startIdx: item.tmStart,
              endIdx: item.tmEnd,
            );
            // Erste Spur dieser Rolle suchen, in der Tage [tmStart..tmEnd] frei sind
            List<_RoleSlotCell?>? targetTrack;
            for (final tr in tracks) {
              bool free = true;
              for (var d = item.tmStart; d <= item.tmEnd; d++) {
                if (tr[d] != null) {
                  free = false;
                  break;
                }
              }
              if (free) {
                targetTrack = tr;
                break;
              }
            }
            if (targetTrack == null) {
              targetTrack = List<_RoleSlotCell?>.filled(dayCount, null);
              tracks.add(targetTrack);
            }
            for (var d = item.tmStart; d <= item.tmEnd; d++) {
              targetTrack[d] = cell;
            }
          }
        }
      }

      // Rollen sortieren: erst gemäß fs.teamRoles, dann alphabetisch
      final sortedNorms = tracksByRole.keys.toList()
        ..sort((a, b) {
          final oa = schoolRoleOrder[a] ?? 9999;
          final ob = schoolRoleOrder[b] ?? 9999;
          if (oa != ob) return oa.compareTo(ob);
          return a.compareTo(b);
        });

      final roleRows = <_LaneRoleRowData>[];
      for (final norm in sortedNorms) {
        final tracks = tracksByRole[norm] ?? const [];
        final baseLabel = displayRoleByNorm[norm] ?? norm;
        for (var tIdx = 0; tIdx < tracks.length; tIdx++) {
          final rowLabel = tracks.length > 1
              ? '$baseLabel ${tIdx + 1}'
              : baseLabel;
          roleRows.add(
            _LaneRoleRowData(
              label: rowLabel,
              roleNorm: norm,
              slotByDay: tracks[tIdx],
            ),
          );
        }
      }

      lanes.add(
        _EventLaneData(
          index: lIdx,
          title: 'Event-Spur ${lIdx + 1}',
          eventByDay: eventByDay,
          eventStartIdxByDay: eventStartIdxByDay,
          eventEndIdxByDay: eventEndIdxByDay,
          roleRows: roleRows,
        ),
      );
    }

    // 3) Tandem-Einsätze packen (falls aktiv)
    final tandemLanes = <List<TandemDuty?>>[];
    final tandemDutyStartByLane = <List<int>>[];
    final tandemDutyEndByLane = <List<int>>[];
    final tandemDemandByDay = List<int>.filled(dayCount, 0);
    final tandemConfirmedByDay = List<int>.filled(dayCount, 0);

    if (fs.tandemEnabled) {
      for (final dem in fs.tandemDemands) {
        if (dem.endDay.isBefore(yearStart) || dem.startDay.isAfter(yearEnd)) {
          continue;
        }
        final sIdx = _dayIndexOf(dem.startDay).clamp(0, dayCount - 1);
        final eIdx = _dayIndexOf(dem.endDay).clamp(0, dayCount - 1);
        for (var d = sIdx; d <= eIdx; d++) {
          if (dem.weekdays.isNotEmpty &&
              !dem.weekdays.contains(_days[d].weekday)) {
            continue;
          }
          if (dem.targetPilots > tandemDemandByDay[d]) {
            tandemDemandByDay[d] = dem.targetPilots;
          }
        }
      }

      final activeDuties =
          fs.tandemDuties
              .where(
                (d) =>
                    d.status != TandemDutyStatus.declined &&
                    !d.endDay.isBefore(yearStart) &&
                    !d.startDay.isAfter(yearEnd),
              )
              .toList()
            ..sort((a, b) => a.startDay.compareTo(b.startDay));

      final tandemLastEnd = <int>[];
      for (final duty in activeDuties) {
        final sIdx = _dayIndexOf(duty.startDay).clamp(0, dayCount - 1);
        final eIdx = _dayIndexOf(duty.endDay).clamp(0, dayCount - 1);
        final cid = canonicalMemberId(duty.userId);
        for (var d = sIdx; d <= eIdx; d++) {
          if (duty.status == TandemDutyStatus.confirmed ||
              duty.status == TandemDutyStatus.cancellationRequested) {
            tandemConfirmedByDay[d]++;
          }
          if (cid.isNotEmpty) {
            userBindingsByDay[d]
                .putIfAbsent(cid, () => [])
                .add(
                  _UserDayEntry(
                    label: 'Tandem',
                    role: duty.isFullDay ? 'Tandem' : duty.timeWindowLabel,
                    isTandem: true,
                    isPending:
                        duty.status == TandemDutyStatus.requestedByAdmin ||
                        duty.status == TandemDutyStatus.requestedByPilot,
                  ),
                );
          }
        }

        int chosen = -1;
        for (var i = 0; i < tandemLastEnd.length; i++) {
          if (sIdx > tandemLastEnd[i]) {
            chosen = i;
            break;
          }
        }
        if (chosen == -1) {
          chosen = tandemLanes.length;
          tandemLanes.add(List<TandemDuty?>.filled(dayCount, null));
          tandemDutyStartByLane.add(List<int>.filled(dayCount, -1));
          tandemDutyEndByLane.add(List<int>.filled(dayCount, -1));
          tandemLastEnd.add(eIdx);
        } else {
          tandemLastEnd[chosen] = eIdx;
        }
        for (var d = sIdx; d <= eIdx; d++) {
          tandemLanes[chosen][d] = duty;
          tandemDutyStartByLane[chosen][d] = sIdx;
          tandemDutyEndByLane[chosen][d] = eIdx;
        }
      }
    }

    // 4) Verfügbarkeiten & Abwesenheiten (Blackouts) je Mitarbeiter & Tag
    final availByUserDay = <String, List<AvailabilityKind?>>{};
    for (final sub in widget.availabilityEntries) {
      if (sub.flightSchoolId != fs.id) continue;
      if (sub.endDate.isBefore(yearStart) || sub.startDate.isAfter(yearEnd)) {
        continue;
      }
      final cid = canonicalMemberId(sub.userId);
      if (cid.isEmpty) continue;
      final arr = availByUserDay.putIfAbsent(
        cid,
        () => List<AvailabilityKind?>.filled(dayCount, null),
      );
      final sIdx = _dayIndexOf(sub.startDate).clamp(0, dayCount - 1);
      final eIdx = _dayIndexOf(sub.endDate).clamp(0, dayCount - 1);
      for (var d = sIdx; d <= eIdx; d++) {
        // Blackout (Abwesend/Urlaub) hat Vorrang vor Verfügbar
        if (sub.kind == AvailabilityKind.blackout || arr[d] == null) {
          arr[d] = sub.kind;
        }
      }
    }

    // Aktive Teammitglieder (alphabetisch, optional nach Rolle gefiltert)
    final members =
        fs.members.where((m) {
          if (_matrixRoleFilter == null || _matrixRoleFilter!.isEmpty)
            return true;
          final target = _matrixRoleFilter!.toLowerCase();
          return m.roles.any(
            (r) =>
                r.toLowerCase() == target ||
                EventRoleEnum.displayLabel(r).toLowerCase() == target,
          );
        }).toList()..sort(
          (a, b) => a.displayName.toLowerCase().compareTo(
            b.displayName.toLowerCase(),
          ),
        );

    // 5) Flache Zeilenliste (garantiert 100 % identische Pixel-Höhe links & rechts)
    final rows = <_TableRowSpec>[];
    if (lanes.isEmpty) {
      rows.add(const _TableRowSpec.emptyEvents());
    } else {
      for (var i = 0; i < lanes.length; i++) {
        final lane = lanes[i];
        rows.add(_TableRowSpec.eventHeader(lane));
        for (final r in lane.roleRows) {
          rows.add(_TableRowSpec.roleSlot(lane, r));
        }
        if (i != lanes.length - 1) {
          rows.add(const _TableRowSpec.gap());
        }
      }
    }

    if (fs.tandemEnabled) {
      rows.add(const _TableRowSpec.gap());
      rows.add(const _TableRowSpec.tandemSection());
      if (_tandemExpanded) {
        final rowCount = tandemLanes.isEmpty ? 1 : tandemLanes.length;
        for (var i = 0; i < rowCount; i++) {
          rows.add(_TableRowSpec.tandemLane(i));
        }
      }
    }

    rows.add(const _TableRowSpec.gap());
    rows.add(_TableRowSpec.matrixSection(members.length));
    if (_matrixExpanded) {
      for (final m in members) {
        rows.add(_TableRowSpec.memberRow(m));
      }
    }

    return _YearPlanData(
      lanes: lanes,
      tandemLanes: tandemLanes,
      tandemDutyStartByLane: tandemDutyStartByLane,
      tandemDutyEndByLane: tandemDutyEndByLane,
      tandemDemandByDay: tandemDemandByDay,
      tandemConfirmedByDay: tandemConfirmedByDay,
      userBindingsByDay: userBindingsByDay,
      availByUserDay: availByUserDay,
      members: members,
      rows: rows,
    );
  }

  // ==================== SCHNELL-ZUTEILEN POPOVER ====================

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  String _fmtShortDay(DateTime d) =>
      '${_weekdayShort[d.weekday - 1]} ${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.';

  ({DateTime? start, DateTime? end}) _subPeriodTimestamps({
    required Event ev,
    required DateTime selStartDay,
    required DateTime selEndDay,
  }) {
    final evStartDay = _dateOnly(ev.startTime);
    final evEndDay = _dateOnly(ev.endTime);
    if (selStartDay == evStartDay && selEndDay == evEndDay) {
      return (start: null, end: null);
    }
    final start = selStartDay == evStartDay
        ? ev.startTime
        : DateTime(
            selStartDay.year,
            selStartDay.month,
            selStartDay.day,
            ev.startTime.hour,
            ev.startTime.minute,
          );
    var end = selEndDay == evEndDay
        ? ev.endTime
        : DateTime(
            selEndDay.year,
            selEndDay.month,
            selEndDay.day,
            ev.endTime.hour,
            ev.endTime.minute,
          );
    if (!end.isAfter(start)) {
      end = DateTime(selEndDay.year, selEndDay.month, selEndDay.day, 23, 59);
    }
    return (start: start, end: end);
  }

  Future<void> _openQuickAssignDialog(_RoleSlotCell cell) async {
    final fs = widget.flightSchool;
    final ev = cell.event;
    final currentTm = cell.member;
    final roleName = currentTm.role.trim().isNotEmpty
        ? currentTm.role.trim()
        : currentTm.roleLabel;

    final evStartDay = _dateOnly(ev.startTime);
    final evEndDay = _dateOnly(ev.endTime);
    final evDayCount =
        DateTime.utc(evEndDay.year, evEndDay.month, evEndDay.day)
            .difference(
              DateTime.utc(evStartDay.year, evStartDay.month, evStartDay.day),
            )
            .inDays +
        1;
    final evDays = List<DateTime>.generate(
      evDayCount.clamp(1, 366),
      (i) => DateTime(evStartDay.year, evStartDay.month, evStartDay.day + i),
    );
    final isMultiDay = evDays.length > 1;

    DateTime clampToEv(DateTime d) {
      final x = _dateOnly(d);
      if (x.isBefore(evStartDay)) return evStartDay;
      if (x.isAfter(evEndDay)) return evEndDay;
      return x;
    }

    final origSlotStartDay = clampToEv(currentTm.effectiveStart(ev.startTime));
    final origSlotEndDay = clampToEv(currentTm.effectiveEnd(ev.endTime));

    DateTime selStartDay = origSlotStartDay;
    DateTime selEndDay = origSlotEndDay.isBefore(origSlotStartDay)
        ? origSlotStartDay
        : origSlotEndDay;
    bool editingPeriod = false;
    bool keepRemainder = true;

    final otherEvents = fs.events.where((e) => e.id != ev.id).toList();

    List<_AssignCandidate> computeCandidates(
      DateTime rangeStartDay,
      DateTime rangeEndDay,
    ) {
      final ts = _subPeriodTimestamps(
        ev: ev,
        selStartDay: rangeStartDay,
        selEndDay: rangeEndDay,
      );
      final effStart = ts.start ?? ev.startTime;
      final effEnd = ts.end ?? ev.endTime;

      final list = <_AssignCandidate>[];
      for (final m in fs.members) {
        final hasRole = m.roles.any(
          (r) =>
              r.toLowerCase() == roleName.toLowerCase() ||
              EventRoleEnum.displayLabel(r).toLowerCase() ==
                  EventRoleEnum.displayLabel(roleName).toLowerCase(),
        );

        bool hasAvail = false;
        bool hasBlackout = false;
        for (final sub in widget.availabilityEntries) {
          if (sub.flightSchoolId != fs.id) continue;
          final matchesUser =
              sub.userId == m.id ||
              (m.userRowId.isNotEmpty && sub.userId == m.userRowId);
          if (!matchesUser) continue;
          if (sub.overlaps(rangeStartDay, rangeEndDay)) {
            if (sub.kind == AvailabilityKind.blackout) {
              hasBlackout = true;
            } else {
              hasAvail = true;
            }
          }
        }

        final conflict = TandemService.findScheduleConflict(
          userId: m.id,
          userRowId: m.userRowId,
          startDate: effStart,
          endDate: effEnd,
          isFullDay: false,
          events: otherEvents,
          tandemDuties: fs.tandemDuties,
        );

        // Nur dann als Doppelbesetzung im selben Event werten, wenn sich die Zeiträume überschneiden
        final alreadyInSameEvent = ev.team.asMap().entries.any((e) {
          if (e.key == cell.teamIndex || !e.value.hasAccount) return false;
          final samePerson =
              e.value.userId == m.id ||
              (m.userRowId.isNotEmpty && e.value.userId == m.userRowId);
          if (!samePerson) return false;
          final otherStart = e.value.effectiveStart(ev.startTime);
          final otherEnd = e.value.effectiveEnd(ev.endTime);
          return effStart.isBefore(otherEnd) && otherStart.isBefore(effEnd);
        });

        list.add(
          _AssignCandidate(
            member: m,
            hasRole: hasRole,
            isAvailable: hasAvail && !hasBlackout,
            isBlackout: hasBlackout,
            conflictText: alreadyInSameEvent
                ? 'Im selben Event zeitgleich eingeteilt'
                : conflict,
          ),
        );
      }

      int score(_AssignCandidate c) {
        var s = c.hasRole ? 0 : 100;
        if (c.isBlackout) {
          s += 40;
        } else if (c.conflictText != null) {
          s += 30;
        } else if (c.isAvailable) {
          s += 0;
        } else {
          s += 10;
        }
        return s;
      }

      list.sort((a, b) {
        final cmp = score(a).compareTo(score(b));
        if (cmp != 0) return cmp;
        return a.member.displayName.toLowerCase().compareTo(
          b.member.displayName.toLowerCase(),
        );
      });
      return list;
    }

    String assignTab = currentTm.isGuest ? 'guest' : 'direct';
    final guestNameCtrl = TextEditingController(
      text: currentTm.isGuest ? currentTm.name.trim() : '',
    );
    final usedGuestNames = FlightSchoolService.collectUsedGuestNames(fs.events);
    bool showAllRoles = computeCandidates(
      selStartDay,
      selEndDay,
    ).every((c) => !c.hasRole);
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            final cs = Theme.of(ctx).colorScheme;
            final candidates = computeCandidates(selStartDay, selEndDay);
            final filtered = showAllRoles
                ? candidates
                : candidates.where((c) => c.hasRole).toList();
            final dateLabel =
                '${ev.startTime.day.toString().padLeft(2, '0')}.${ev.startTime.month.toString().padLeft(2, '0')}. – ${ev.endTime.day.toString().padLeft(2, '0')}.${ev.endTime.month.toString().padLeft(2, '0')}.${ev.endTime.year}';
            final isFullEventRange =
                selStartDay == evStartDay && selEndDay == evEndDay;
            final isSubSplitOfSlot =
                selStartDay.isAfter(origSlotStartDay) ||
                selEndDay.isBefore(origSlotEndDay);
            final rangeChanged =
                selStartDay != origSlotStartDay || selEndDay != origSlotEndDay;

            Future<void> applyTeamMember(TeamMember nextTm) async {
              setLocal(() => saving = true);
              try {
                final ts = _subPeriodTimestamps(
                  ev: ev,
                  selStartDay: selStartDay,
                  selEndDay: selEndDay,
                );
                final updatedPrimary = ts.start == null
                    ? nextTm.copyWith(clearPeriod: true)
                    : nextTm.copyWith(
                        assignmentStart: ts.start,
                        assignmentEnd: ts.end,
                      );

                final nextTeam = List<TeamMember>.from(ev.team);
                if (cell.teamIndex >= 0 && cell.teamIndex < nextTeam.length) {
                  nextTeam[cell.teamIndex] = updatedPrimary;
                }

                // Beim Aufteilen eines Slots die übrigen Tage sauber als eigene
                // Position behalten (bisherige Person, falls andere gewählt, sonst offen)
                if (isMultiDay && isSubSplitOfSlot && keepRemainder) {
                  TeamMember buildRemainder(
                    DateTime remStart,
                    DateTime remEnd,
                  ) {
                    final remTs = _subPeriodTimestamps(
                      ev: ev,
                      selStartDay: remStart,
                      selEndDay: remEnd,
                    );
                    final isSameAssignee =
                        (currentTm.hasAccount &&
                            nextTm.hasAccount &&
                            currentTm.userId == nextTm.userId) ||
                        (currentTm.isGuest &&
                            nextTm.isGuest &&
                            currentTm.name.trim().toLowerCase() ==
                                nextTm.name.trim().toLowerCase());
                    final keepPreviousPerson =
                        !currentTm.isSlot && !nextTm.isSlot && !isSameAssignee;
                    if (keepPreviousPerson) {
                      return currentTm.copyWith(
                        clearAssignmentId: true,
                        clearSwap: true,
                        assignmentStart: remTs.start,
                        assignmentEnd: remTs.end,
                        clearPeriod: remTs.start == null,
                      );
                    }
                    return TeamMember(
                      userId: '',
                      name: '',
                      role: currentTm.role,
                      status: EventUserStatusEnum.open.name,
                      assignmentStart: remTs.start,
                      assignmentEnd: remTs.end,
                    );
                  }

                  if (selStartDay.isAfter(origSlotStartDay)) {
                    final beforeEnd = DateTime(
                      selStartDay.year,
                      selStartDay.month,
                      selStartDay.day - 1,
                    );
                    nextTeam.add(buildRemainder(origSlotStartDay, beforeEnd));
                  }
                  if (selEndDay.isBefore(origSlotEndDay)) {
                    final afterStart = DateTime(
                      selEndDay.year,
                      selEndDay.month,
                      selEndDay.day + 1,
                    );
                    nextTeam.add(buildRemainder(afterStart, origSlotEndDay));
                  }
                }

                final updated = ev.copyWith(team: nextTeam);
                await widget.onSaveEvent(updated);
                if (ctx.mounted) Navigator.of(ctx).pop();
              } finally {
                if (ctx.mounted) setLocal(() => saving = false);
              }
            }

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 480,
                  maxHeight: 640,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 10, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${ev.displayName} · ${currentTm.roleLabel}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  dateLabel,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Event vollständig bearbeiten',
                            onPressed: saving
                                ? null
                                : () {
                                    Navigator.of(ctx).pop();
                                    widget.onEventTap(ev);
                                  },
                            icon: const Icon(Icons.edit_outlined, size: 19),
                          ),
                          IconButton(
                            tooltip: 'Schließen',
                            onPressed: saving
                                ? null
                                : () => Navigator.of(ctx).pop(),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                        ],
                      ),
                    ),
                    if (saving) const LinearProgressIndicator(minHeight: 2),
                    const Divider(height: 1),

                    // Teilzeitraum-Steuerung (nur für Admins bei mehrtägigen Events)
                    if (isMultiDay)
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                        color: cs.surfaceContainerHighest.withValues(
                          alpha: 0.35,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.date_range_outlined,
                                  size: 16,
                                  color: isFullEventRange
                                      ? cs.onSurfaceVariant
                                      : AppTheme.primaryColor,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    isFullEventRange
                                        ? 'Zeitraum: Gesamtes Event'
                                        : 'Teilzeitraum: ${_fmtShortDay(selStartDay)} – ${_fmtShortDay(selEndDay)}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: isFullEventRange
                                          ? cs.onSurface
                                          : AppTheme.primaryColor,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                  ),
                                  onPressed: saving
                                      ? null
                                      : () => setLocal(
                                          () => editingPeriod = !editingPeriod,
                                        ),
                                  icon: Icon(
                                    editingPeriod
                                        ? Icons.expand_less_rounded
                                        : Icons.tune_rounded,
                                    size: 16,
                                  ),
                                  label: Text(
                                    editingPeriod
                                        ? 'Fertig'
                                        : 'Zeitraum anpassen',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                            if (editingPeriod) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: InputDecorator(
                                      decoration: const InputDecoration(
                                        labelText: 'Von',
                                        isDense: true,
                                        contentPadding: EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<DateTime>(
                                          value: selStartDay,
                                          isDense: true,
                                          isExpanded: true,
                                          items: evDays
                                              .map(
                                                (d) => DropdownMenuItem(
                                                  value: d,
                                                  child: Text(
                                                    _fmtShortDay(d),
                                                    style: const TextStyle(
                                                      fontSize: 12.5,
                                                    ),
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                          onChanged: (d) {
                                            if (d == null) return;
                                            setLocal(() {
                                              selStartDay = d;
                                              if (selEndDay.isBefore(
                                                selStartDay,
                                              )) {
                                                selEndDay = selStartDay;
                                              }
                                            });
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: InputDecorator(
                                      decoration: const InputDecoration(
                                        labelText: 'Bis',
                                        isDense: true,
                                        contentPadding: EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<DateTime>(
                                          value: selEndDay,
                                          isDense: true,
                                          isExpanded: true,
                                          items: evDays
                                              .where(
                                                (d) => !d.isBefore(selStartDay),
                                              )
                                              .map(
                                                (d) => DropdownMenuItem(
                                                  value: d,
                                                  child: Text(
                                                    _fmtShortDay(d),
                                                    style: const TextStyle(
                                                      fontSize: 12.5,
                                                    ),
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                          onChanged: (d) {
                                            if (d == null) return;
                                            setLocal(() => selEndDay = d);
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (!isFullEventRange) ...[
                                    const SizedBox(width: 4),
                                    IconButton(
                                      tooltip:
                                          'Auf gesamtes Event zurücksetzen',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => setLocal(() {
                                        selStartDay = evStartDay;
                                        selEndDay = evEndDay;
                                      }),
                                      icon: const Icon(
                                        Icons.restart_alt_rounded,
                                        size: 19,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (isSubSplitOfSlot)
                                CheckboxListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  value: keepRemainder,
                                  onChanged: (v) =>
                                      setLocal(() => keepRemainder = v ?? true),
                                  title: const Text(
                                    'Übrige Tage als eigene Position behalten',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),

                    // Aktueller Status + Schnellaktionen (wenn besetzt)
                    if (!currentTm.isSlot)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Aktuell: ${currentTm.name.isNotEmpty ? currentTm.name : fs.resolveMemberName(currentTm.userId)}${currentTm.isGuest ? ' (ohne Account)' : ''}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            if (rangeChanged)
                              FilledButton.tonalIcon(
                                onPressed: saving
                                    ? null
                                    : () => applyTeamMember(currentTm),
                                icon: const Icon(
                                  Icons.date_range_outlined,
                                  size: 16,
                                ),
                                label: const Text('Zeitraum speichern'),
                              ),
                            if (currentTm.statusEnum ==
                                EventUserStatusEnum.pending_flight_school)
                              FilledButton.tonalIcon(
                                onPressed: saving
                                    ? null
                                    : () => applyTeamMember(
                                        currentTm.copyWith(
                                          status: EventUserStatusEnum
                                              .accepted_flight_school
                                              .name,
                                          clearSwap: true,
                                        ),
                                      ),
                                icon: const Icon(Icons.check, size: 16),
                                label: const Text('Bewerbung bestätigen'),
                              ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.dangerColor,
                              ),
                              onPressed: saving
                                  ? null
                                  : () => applyTeamMember(
                                      currentTm.copyWith(
                                        userId: '',
                                        name: '',
                                        avatarUrl: '',
                                        status: EventUserStatusEnum.open.name,
                                        clearSwap: true,
                                      ),
                                    ),
                              icon: const Icon(
                                Icons.person_remove_outlined,
                                size: 16,
                              ),
                              label: const Text('Stelle freigeben'),
                            ),
                          ],
                        ),
                      ),

                    // Zuteilungsmodus (Direkt einteilen vs. Anfragen vs. Name ohne Account)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: SegmentedButton<String>(
                              showSelectedIcon: false,
                              style: const ButtonStyle(
                                visualDensity: VisualDensity.compact,
                              ),
                              segments: const [
                                ButtonSegment(
                                  value: 'direct',
                                  label: Text(
                                    'Direkt',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                ButtonSegment(
                                  value: 'request',
                                  label: Text(
                                    'Anfragen',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                ButtonSegment(
                                  value: 'guest',
                                  label: Text(
                                    'Ohne Account',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                              selected: {assignTab},
                              onSelectionChanged: (s) =>
                                  setLocal(() => assignTab = s.first),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (assignTab == 'guest')
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextField(
                                controller: guestNameCtrl,
                                enabled: !saving,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'Vor- oder Vor- & Nachname',
                                  hintText: 'z. B. Max oder Max Mustermann',
                                  prefixIcon: Icon(Icons.badge_outlined),
                                ),
                                onChanged: (_) => setLocal(() {}),
                                onSubmitted: (_) {
                                  final gName = guestNameCtrl.text.trim();
                                  if (gName.isEmpty || saving) return;
                                  applyTeamMember(
                                    currentTm.copyWith(
                                      userId: '',
                                      name: gName,
                                      avatarUrl: '',
                                      status: EventUserStatusEnum
                                          .accepted_flight_school
                                          .name,
                                      clearSwap: true,
                                    ),
                                  );
                                },
                              ),
                              if (usedGuestNames.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  'Bereits verwendete Namen:',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: usedGuestNames.map((n) {
                                    final isSel =
                                        guestNameCtrl.text
                                            .trim()
                                            .toLowerCase() ==
                                        n.toLowerCase();
                                    return ChoiceChip(
                                      label: Text(
                                        n,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      selected: isSel,
                                      visualDensity: VisualDensity.compact,
                                      onSelected: saving
                                          ? null
                                          : (_) => setLocal(() {
                                              guestNameCtrl.text = n;
                                              guestNameCtrl.selection =
                                                  TextSelection.collapsed(
                                                    offset: n.length,
                                                  );
                                            }),
                                    );
                                  }).toList(),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Text(
                                'Die Stelle gilt als besetzt und wird beim späteren Beitritt automatisch zur Verknüpfung vorgeschlagen.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed:
                                    (saving ||
                                        guestNameCtrl.text.trim().isEmpty)
                                    ? null
                                    : () => applyTeamMember(
                                        currentTm.copyWith(
                                          userId: '',
                                          name: guestNameCtrl.text.trim(),
                                          avatarUrl: '',
                                          status: EventUserStatusEnum
                                              .accepted_flight_school
                                              .name,
                                          clearSwap: true,
                                        ),
                                      ),
                                icon: const Icon(
                                  Icons.person_add_alt_1_outlined,
                                  size: 18,
                                ),
                                label: const Text('Ohne Account einteilen'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      // Kandidatenliste
                      Flexible(
                        child: filtered.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(24),
                                child: Center(
                                  child: Text(
                                    'Keine Teammitglieder mit der Rolle „${currentTm.roleLabel}“ gefunden.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  4,
                                  12,
                                  10,
                                ),
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 4),
                                itemBuilder: (_, idx) {
                                  final c = filtered[idx];
                                  final m = c.member;
                                  final isCurrent =
                                      currentTm.hasAccount &&
                                      currentTm.userId == m.id;
                                  final (
                                    String pillText,
                                    Color pillFg,
                                    Color pillBg,
                                  ) = c.isBlackout
                                      ? (
                                          'Abwesend',
                                          AppTheme.dangerColor,
                                          AppTheme.dangerBg,
                                        )
                                      : c.conflictText != null
                                      ? (
                                          'Verplant',
                                          AppTheme.warningColor,
                                          AppTheme.warningBg,
                                        )
                                      : c.isAvailable
                                      ? (
                                          'Verfügbar',
                                          AppTheme.successColor,
                                          AppTheme.successBg,
                                        )
                                      : (
                                          'Offen',
                                          cs.onSurfaceVariant,
                                          cs.surfaceContainerHighest,
                                        );

                                  final nextStatus = assignTab == 'request'
                                      ? EventUserStatusEnum.pending_user
                                      : EventUserStatusEnum
                                            .accepted_flight_school;

                                  return ListTile(
                                    dense: true,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: isCurrent
                                          ? const BorderSide(
                                              color: AppTheme.primaryColor,
                                              width: 1.5,
                                            )
                                          : BorderSide(
                                              color: cs.outlineVariant
                                                  .withValues(alpha: 0.5),
                                            ),
                                    ),
                                    leading: UserAvatar(
                                      avatarUrl: m.avatarUrl,
                                      name: m.displayName,
                                      radius: 15,
                                    ),
                                    title: Text(
                                      m.displayName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    subtitle: c.conflictText != null
                                        ? Text(
                                            c.conflictText!,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppTheme.warningColor,
                                            ),
                                          )
                                        : (!c.hasRole
                                              ? Text(
                                                  'Andere Rolle',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: cs.onSurfaceVariant,
                                                  ),
                                                )
                                              : null),
                                    trailing: StatusPill(
                                      label: pillText,
                                      foreground: pillFg,
                                      background: pillBg,
                                      fontSize: 10.5,
                                    ),
                                    onTap: saving
                                        ? null
                                        : () => applyTeamMember(
                                            currentTm.copyWith(
                                              userId: m.id,
                                              name: m.displayName,
                                              avatarUrl: m.avatarUrl,
                                              status: nextStatus.name,
                                              clearSwap: true,
                                            ),
                                          ),
                                  );
                                },
                              ),
                      ),

                      if (candidates.any((c) => !c.hasRole)) ...[
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: TextButton(
                            onPressed: () =>
                                setLocal(() => showAllRoles = !showAllRoles),
                            child: Text(
                              showAllRoles
                                  ? 'Nur passende Rolle (${currentTm.roleLabel}) anzeigen'
                                  : 'Alle Teammitglieder anzeigen (${candidates.length})',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    guestNameCtrl.dispose();
  }

  Future<void> _openTandemDutyAction(TandemDuty duty) async {
    final fs = widget.flightSchool;
    final pilotName = fs.resolveMemberName(duty.userId);
    final isReq =
        duty.status == TandemDutyStatus.requestedByPilot ||
        duty.status == TandemDutyStatus.cancellationRequested;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Tandem · $pilotName'),
        content: Text(
          '${duty.dateRangeLabel} · ${duty.timeWindowLabel}\nStatus: ${duty.status.label}',
        ),
        actions: [
          if (isReq && widget.onDecideTandemDuty != null) ...[
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                widget.onDecideTandemDuty!(duty, false);
              },
              child: const Text('Ablehnen'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                widget.onDecideTandemDuty!(duty, true);
              },
              child: const Text('Bestätigen'),
            ),
          ],
          if (widget.onDeleteTandemDuty != null)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.dangerColor,
              ),
              onPressed: () {
                Navigator.pop(ctx);
                widget.onDeleteTandemDuty!(duty);
              },
              child: const Text('Entfernen'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Schließen'),
          ),
        ],
      ),
    );
  }

  // ==================== HILFSFUNKTIONEN DARSTELLUNG ====================

  String _shortFirstName(String fullName) {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    return parts.first;
  }

  (Color bg, Color fg, Color border) _eventColors(Event ev, bool isDark) {
    if (widget.flightSchool.effectiveStageFor(ev) == 0 &&
        ev.status != EventStatusEnum.canceled &&
        ev.status != EventStatusEnum.done) {
      return (
        isDark ? const Color(0xFF252A32) : const Color(0xFFF1F5F9),
        isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
        const Color(0xFF94A3B8).withValues(alpha: 0.65),
      );
    }
    switch (ev.status) {
      case EventStatusEnum.draft:
        return (
          isDark ? const Color(0xFF252A32) : const Color(0xFFF1F5F9),
          isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
          const Color(0xFF94A3B8).withValues(alpha: 0.65),
        );
      case EventStatusEnum.provisional:
        return (
          isDark ? const Color(0xFF143525) : AppTheme.successBg,
          isDark ? const Color(0xFF6EE7B7) : AppTheme.successColor,
          AppTheme.successColor.withValues(alpha: 0.45),
        );
      case EventStatusEnum.canceled:
        return (
          isDark ? const Color(0xFF3A1B1E) : AppTheme.dangerBg,
          isDark ? const Color(0xFFFCA5A5) : AppTheme.dangerColor,
          AppTheme.dangerColor.withValues(alpha: 0.45),
        );
      case EventStatusEnum.done:
        return (
          isDark ? const Color(0xFF2B223C) : AppTheme.swapBg,
          isDark ? const Color(0xFFD8B4FE) : AppTheme.swapColor,
          AppTheme.swapColor.withValues(alpha: 0.45),
        );
      case EventStatusEnum.scheduled:
        return (
          isDark ? const Color(0xFF172C49) : AppTheme.infoBg,
          isDark ? const Color(0xFF93C5FD) : AppTheme.infoColor,
          AppTheme.infoColor.withValues(alpha: 0.45),
        );
    }
  }

  (Color bg, Color fg, String label) _roleCellStyle(
    TeamMember tm,
    bool isDark,
  ) {
    if (tm.isSlot || tm.statusEnum == EventUserStatusEnum.open) {
      return (
        isDark ? const Color(0xFF3A1C1F) : const Color(0xFFFFF1F2),
        AppTheme.dangerColor,
        '?',
      );
    }
    final rawName = tm.name.trim().isNotEmpty
        ? tm.name.trim()
        : widget.flightSchool.resolveMemberName(tm.userId);
    final shortName = _shortFirstName(rawName);

    if (tm.isGuest) {
      return (
        isDark ? const Color(0xFF1F2D3A) : const Color(0xFFF1F5F9),
        isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
        shortName,
      );
    }

    if (tm.swapOffered) {
      return (
        isDark ? const Color(0xFF2D2140) : AppTheme.swapBg,
        isDark ? const Color(0xFFD8B4FE) : AppTheme.swapColor,
        shortName,
      );
    }

    switch (tm.statusEnum ?? EventUserStatusEnum.open) {
      case EventUserStatusEnum.accepted_user:
      case EventUserStatusEnum.accepted_flight_school:
        return (
          isDark ? const Color(0xFF153022) : const Color(0xFFECFDF3),
          isDark ? const Color(0xFF86EFAC) : const Color(0xFF067647),
          shortName,
        );
      case EventUserStatusEnum.pending_user:
        return (
          isDark ? const Color(0xFF3A2C12) : AppTheme.warningBg,
          isDark ? const Color(0xFFFCD34D) : AppTheme.warningColor,
          '$shortName?',
        );
      case EventUserStatusEnum.pending_flight_school:
        return (
          isDark ? const Color(0xFF172B47) : AppTheme.infoBg,
          isDark ? const Color(0xFF93C5FD) : AppTheme.infoColor,
          shortName,
        );
      case EventUserStatusEnum.user_requests_change:
        return (
          isDark ? const Color(0xFF3B2414) : const Color(0xFFFFF4ED),
          AppTheme.warningColor,
          '$shortName!',
        );
      case EventUserStatusEnum.denied_user:
      case EventUserStatusEnum.denied_flight_school:
        return (
          isDark ? const Color(0xFF3A1B1E) : AppTheme.dangerBg,
          AppTheme.dangerColor,
          shortName,
        );
      case EventUserStatusEnum.open:
        return (
          isDark ? const Color(0xFF3A1C1F) : const Color(0xFFFFF1F2),
          AppTheme.dangerColor,
          '?',
        );
    }
  }

  String _holidayCellText(DayHolidayInfo info) {
    final labels = <String>[];
    if (_showHolidaysAT) {
      labels.addAll(info.publicHolidaysAT);
    }
    if (_showHolidaysDEBY) {
      for (final h in info.publicHolidaysDEBY) {
        if (!labels.contains(h)) labels.add(h);
      }
    }
    if (labels.isNotEmpty) return labels.first;
    if (_showSchoolHolidaysAT && info.schoolHolidayAT != null) {
      return info.schoolHolidayAT!.replaceAll(' AT', '');
    }
    return '';
  }

  String _holidayTooltip(DayHolidayInfo info) {
    final lines = <String>[];
    if (_showHolidaysAT && info.publicHolidaysAT.isNotEmpty) {
      lines.add('Feiertag AT: ${info.publicHolidaysAT.join(", ")}');
    }
    if (_showHolidaysDEBY && info.publicHolidaysDEBY.isNotEmpty) {
      lines.add('Feiertag DE (BY): ${info.publicHolidaysDEBY.join(", ")}');
    }
    if (_showSchoolHolidaysAT && info.schoolHolidayAT != null) {
      lines.add('Schulferien: ${info.schoolHolidayAT}');
    }
    return lines.join('\n');
  }

  // ==================== BUILD ====================

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final isCompactScreen = size.width < 600;
    final showPortraitHint =
        !_dismissedPortraitHint && size.width < 560 && size.height > size.width;
    final leftColW = isCompactScreen ? 114.0 : 156.0;

    final plan = _buildPlanData();
    final totalBodyHeight = plan.rows.fold<double>(
      0.0,
      (sum, r) => sum + r.height,
    );
    final headerHeight = _hasHolidayRow ? 82.0 : 60.0;
    final gridLineColor = cs.outlineVariant.withValues(
      alpha: isDark ? 0.4 : 0.65,
    );
    final today = DateTime.now();
    final todayIdx = today.year == _year ? _dayIndexOf(today) : -1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1) Kompakte Toolbar (Jahr, Monate, Feiertage, Filter, Zoom, Vollbild)
        _buildToolbar(
          context: context,
          cs: cs,
          isDark: isDark,
          isCompactScreen: isCompactScreen,
          members: widget.flightSchool.members,
        ),

        // 2) Dezenter Querformat-Tipp auf schmalen Hochformat-Handys
        if (showPortraitHint)
          Container(
            margin: const EdgeInsets.fromLTRB(8, 2, 8, 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.infoBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.screen_rotation_outlined,
                  size: 16,
                  color: AppTheme.infoColor,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Tipp: Im Querformat hast du deutlich mehr Übersicht in der Jahrestabelle.',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.infoColor,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => setState(() => _dismissedPortraitHint = true),
                  child: const Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(
                      Icons.close,
                      size: 16,
                      color: AppTheme.infoColor,
                    ),
                  ),
                ),
              ],
            ),
          ),

        const Divider(height: 1),

        // 3) Fixierte Datums-Kopfzeile (links Ecke, rechts horizontal virtualisierte Tage)
        SizedBox(
          height: headerHeight,
          child: Row(
            children: [
              Container(
                width: leftColW,
                height: headerHeight,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isDark ? AppTheme.darkCard : const Color(0xFFF7F7F5),
                  border: Border(
                    right: BorderSide(color: gridLineColor, width: 1.2),
                    bottom: BorderSide(color: gridLineColor, width: 1.2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$_year',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: cs.onSurface,
                      ),
                    ),
                    Text(
                      '${plan.lanes.length} Spur${plan.lanes.length == 1 ? '' : 'en'} · ${plan.members.length} Team',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    if (_hasHolidayRow)
                      Text(
                        'Feiertage / Ferien',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurfaceVariant.withValues(alpha: 0.8),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ScrollConfiguration(
                  behavior: const _TableDragScrollBehavior(),
                  child: ListView.builder(
                    controller: _headerHScroll,
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    itemCount: _days.length,
                    itemExtent: _colW,
                    itemBuilder: (_, dayIdx) => _buildHeaderDayCell(
                      dayIdx: dayIdx,
                      todayIdx: todayIdx,
                      cs: cs,
                      isDark: isDark,
                      gridLineColor: gridLineColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // 4) Vertikal synchronisierter Body (fixierte linke Beschriftungsspalte + horizontal virtualisierte Tagesspalten)
        Expanded(
          child: SingleChildScrollView(
            controller: _vScroll,
            child: SizedBox(
              height: totalBodyHeight + 24,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sticky linke Spalte
                  SizedBox(
                    width: leftColW,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final row in plan.rows)
                          _buildLeftLabelCell(
                            row: row,
                            cs: cs,
                            isDark: isDark,
                            gridLineColor: gridLineColor,
                          ),
                      ],
                    ),
                  ),
                  // Horizontal virtualisierte Tagesspalten (nur sichtbare Tage werden gebaut!)
                  Expanded(
                    child: Listener(
                      onPointerSignal: _handlePointerSignal,
                      child: ScrollConfiguration(
                        behavior: const _TableDragScrollBehavior(),
                        child: Stack(
                          children: [
                            ListView.builder(
                              controller: _bodyHScroll,
                              scrollDirection: Axis.horizontal,
                              physics: const ClampingScrollPhysics(),
                              itemCount: _days.length,
                              itemExtent: _colW,
                              itemBuilder: (_, dayIdx) => _buildDayColumn(
                                dayIdx: dayIdx,
                                todayIdx: todayIdx,
                                plan: plan,
                                cs: cs,
                                isDark: isDark,
                                gridLineColor: gridLineColor,
                              ),
                            ),
                            Positioned.fill(
                              child: IgnorePointer(
                                child: ClipRect(
                                  child: LayoutBuilder(
                                    builder: (ctx, constraints) =>
                                        AnimatedBuilder(
                                          animation: _bodyHScroll,
                                          builder: (_, __) =>
                                              _buildEventTitleOverlay(
                                                plan: plan,
                                                viewportWidth:
                                                    constraints.maxWidth,
                                                isDark: isDark,
                                              ),
                                        ),
                                  ),
                                ),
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
          ),
        ),
      ],
    );
  }

  Widget _buildToolbar({
    required BuildContext context,
    required ColorScheme cs,
    required bool isDark,
    required bool isCompactScreen,
    required List<UserSummary> members,
  }) {
    final activeHolidayCount = [
      _showHolidaysAT,
      _showHolidaysDEBY,
      _showSchoolHolidaysAT,
    ].where((v) => v).length;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompactScreen ? 8 : 12,
        vertical: 6,
      ),
      color: isDark ? AppTheme.darkCard : cs.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Jahr-Wähler
              Container(
                decoration: BoxDecoration(
                  color: isDark
                      ? AppTheme.darkCardElevated
                      : const Color(0xFFF2F2EE),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints.tightFor(
                        width: 30,
                        height: 30,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: 'Vorheriges Jahr',
                      onPressed: () => _changeYear(_year - 1),
                      icon: const Icon(Icons.chevron_left_rounded, size: 19),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '$_year',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints.tightFor(
                        width: 30,
                        height: 30,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: 'Nächstes Jahr',
                      onPressed: () => _changeYear(_year + 1),
                      icon: const Icon(Icons.chevron_right_rounded, size: 19),
                    ),
                  ],
                ),
              ),

              // Heute
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: _jumpToToday,
                icon: const Icon(Icons.today_rounded, size: 15),
                label: const Text('Heute'),
              ),

              // Feiertage & Ferien Popup
              PopupMenuButton<String>(
                tooltip: 'Feiertage & Schulferien ein-/ausblenden',
                onSelected: (value) {
                  setState(() {
                    if (value == 'at') {
                      _showHolidaysAT = !_showHolidaysAT;
                      _savePrefBool(_kPrefHolAt, _showHolidaysAT);
                    } else if (value == 'deby') {
                      _showHolidaysDEBY = !_showHolidaysDEBY;
                      _savePrefBool(_kPrefHolDeBy, _showHolidaysDEBY);
                    } else if (value == 'school_at') {
                      _showSchoolHolidaysAT = !_showSchoolHolidaysAT;
                      _savePrefBool(_kPrefSchoolAt, _showSchoolHolidaysAT);
                    }
                  });
                },
                itemBuilder: (_) => [
                  CheckedPopupMenuItem<String>(
                    value: 'at',
                    checked: _showHolidaysAT,
                    child: const Text('Feiertage AT'),
                  ),
                  CheckedPopupMenuItem<String>(
                    value: 'deby',
                    checked: _showHolidaysDEBY,
                    child: const Text('Feiertage DE (Bayern)'),
                  ),
                  CheckedPopupMenuItem<String>(
                    value: 'school_at',
                    checked: _showSchoolHolidaysAT,
                    child: const Text('Schulferien AT (Tirol)'),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: activeHolidayCount > 0
                          ? AppTheme.primaryColor.withValues(alpha: 0.45)
                          : cs.outlineVariant,
                    ),
                    color: activeHolidayCount > 0
                        ? AppTheme.primaryTint.withValues(
                            alpha: isDark ? 0.16 : 0.6,
                          )
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.beach_access_outlined,
                        size: 15,
                        color: activeHolidayCount > 0
                            ? AppTheme.primaryColor
                            : cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        activeHolidayCount > 0
                            ? 'Ferien/Feiertage ($activeHolidayCount)'
                            : 'Ferien/Feiertage',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: activeHolidayCount > 0
                              ? AppTheme.primaryColor
                              : cs.onSurface,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.arrow_drop_down, size: 17),
                    ],
                  ),
                ),
              ),

              // Mitarbeiter hervorheben
              PopupMenuButton<String?>(
                tooltip: 'Mitarbeiter in der gesamten Tabelle hervorheben',
                onSelected: (uid) => setState(
                  () => _highlightedUserId = uid == '__clear__' ? null : uid,
                ),
                itemBuilder: (_) => [
                  const PopupMenuItem<String?>(
                    value: '__clear__',
                    child: Text('Alle normal anzeigen'),
                  ),
                  const PopupMenuDivider(),
                  for (final m in [
                    ...members,
                  ]..sort((a, b) => a.displayName.compareTo(b.displayName)))
                    CheckedPopupMenuItem<String?>(
                      value: m.id,
                      checked: _highlightedUserId == m.id,
                      child: Text(m.displayName),
                    ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _highlightedUserId != null
                          ? AppTheme.primaryColor
                          : cs.outlineVariant,
                    ),
                    color: _highlightedUserId != null
                        ? AppTheme.primaryTint.withValues(
                            alpha: isDark ? 0.2 : 0.75,
                          )
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.person_search_outlined,
                        size: 15,
                        color: _highlightedUserId != null
                            ? AppTheme.primaryColor
                            : cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _highlightedUserId != null
                            ? _shortFirstName(
                                widget.flightSchool.resolveMemberName(
                                  _highlightedUserId!,
                                ),
                              )
                            : 'Person',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _highlightedUserId != null
                              ? AppTheme.primaryColor
                              : cs.onSurface,
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down, size: 17),
                    ],
                  ),
                ),
              ),

              // Nur offene Stellen betonen
              FilterChip(
                label: const Text('Offene ?', style: TextStyle(fontSize: 11.5)),
                selected: _onlyHighlightOpen,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onSelected: (v) => setState(() => _onlyHighlightOpen = v),
              ),

              // Zoom S / M / L
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppTheme.darkCardElevated
                      : const Color(0xFFEAEAE5),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final entry in const [(0, 'S'), (1, 'M'), (2, 'L')])
                      InkWell(
                        borderRadius: BorderRadius.circular(7),
                        onTap: () => _setZoom(entry.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _zoomIdx == entry.$1
                                ? cs.surface
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            entry.$2,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: _zoomIdx == entry.$1
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: _zoomIdx == entry.$1
                                  ? AppTheme.primaryColor
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Im Vollbild direkt "+ Event" anbieten
              if (widget.isFullscreen)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => widget.onCreateEventForDay(
                    DateTime(_year, _activeMonth, 1),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Event'),
                ),

              // Vollbild an/aus (Desktop/Tablet)
              if (widget.onToggleFullscreen != null &&
                  (widget.isFullscreen || !isCompactScreen))
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: widget.onToggleFullscreen,
                  icon: Icon(
                    widget.isFullscreen
                        ? Icons.fullscreen_exit_rounded
                        : Icons.fullscreen_rounded,
                    size: 17,
                  ),
                  label: Text(
                    widget.isFullscreen ? 'Beenden (Esc)' : 'Vollbild',
                  ),
                ),
            ],
          ),

          const SizedBox(height: 6),

          // Monats-Schnellsprungleiste
          SizedBox(
            height: 28,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 12,
              separatorBuilder: (_, __) => const SizedBox(width: 4),
              itemBuilder: (_, idx) {
                final m = idx + 1;
                final active = m == _activeMonth;
                return InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _jumpToMonth(m),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active
                          ? AppTheme.primaryColor
                          : (isDark
                                ? AppTheme.darkCardElevated
                                : const Color(0xFFF0F0EC)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _monthShort[idx],
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        color: active ? Colors.white : cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderDayCell({
    required int dayIdx,
    required int todayIdx,
    required ColorScheme cs,
    required bool isDark,
    required Color gridLineColor,
  }) {
    final day = _days[dayIdx];
    final isToday = dayIdx == todayIdx;
    final isWeekend =
        day.weekday == DateTime.saturday || day.weekday == DateTime.sunday;
    final isFirstOfMonth = day.day == 1;
    final holInfo = HolidayCalendarService.infoForDate(_holidayMap, day);
    final hasPubAt = _showHolidaysAT && holInfo.publicHolidaysAT.isNotEmpty;
    final hasPubDe = _showHolidaysDEBY && holInfo.publicHolidaysDEBY.isNotEmpty;
    final hasSchool = _showSchoolHolidaysAT && holInfo.schoolHolidayAT != null;
    final holText = _holidayCellText(holInfo);
    final holTooltip = _holidayTooltip(holInfo);

    final bg = isToday
        ? AppTheme.primaryColor.withValues(alpha: isDark ? 0.25 : 0.14)
        : (isWeekend
              ? (isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : const Color(0xFFF3F4F6))
              : (isDark ? AppTheme.darkCard : Colors.white));

    return InkWell(
      onTap: () => widget.onCreateEventForDay(day),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            right: BorderSide(color: gridLineColor, width: 0.7),
            bottom: BorderSide(color: gridLineColor, width: 1.2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Monat-Band (zeigt Monatsname am 1., 10. und 20. des Monats für ständige Orientierung)
            Container(
              height: 19,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.centerLeft,
              color: day.month.isOdd
                  ? (isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : const Color(0xFFECEEE9))
                  : (isDark
                        ? Colors.white.withValues(alpha: 0.02)
                        : const Color(0xFFF6F6F3)),
              child: Text(
                (day.day == 1 || day.day == 10 || day.day == 20)
                    ? (_colW >= 70
                          ? _monthFull[day.month - 1]
                          : _monthShort[day.month - 1])
                    : '',
                maxLines: 1,
                overflow: TextOverflow.visible,
                softWrap: false,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: isFirstOfMonth
                      ? AppTheme.primaryColor
                      : cs.onSurfaceVariant,
                ),
              ),
            ),

            // Tag + Wochentag
            Expanded(
              child: Tooltip(
                message:
                    '${_weekdayShort[day.weekday - 1]}, ${day.day.toString().padLeft(2, '0')}.${day.month.toString().padLeft(2, '0')}.$_year\nKlicken für neues Event',
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${day.day.toString().padLeft(2, '0')}.${day.month.toString().padLeft(2, '0')}.',
                      style: TextStyle(
                        fontSize: _colW < 60 ? 10 : 11,
                        fontWeight: isToday ? FontWeight.w900 : FontWeight.w700,
                        color: isToday ? AppTheme.primaryColor : cs.onSurface,
                      ),
                    ),
                    Text(
                      _weekdayShort[day.weekday - 1],
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: isWeekend
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isToday
                            ? AppTheme.primaryColor
                            : (isWeekend
                                  ? AppTheme.dangerColor.withValues(alpha: 0.8)
                                  : cs.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Optionale Feiertage/Ferien-Zeile
            if (_hasHolidayRow)
              Tooltip(
                message: holTooltip.isNotEmpty ? holTooltip : 'Kein Feiertag',
                child: Container(
                  height: 21,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: (hasPubAt || hasPubDe)
                        ? (isDark
                              ? const Color(0xFF42280F)
                              : const Color(0xFFFEF3C7))
                        : hasSchool
                        ? (isDark
                              ? const Color(0xFF1A2F3D)
                              : const Color(0xFFE0F2FE))
                        : Colors.transparent,
                    border: Border(
                      top: BorderSide(
                        color: gridLineColor.withValues(alpha: 0.5),
                        width: 0.6,
                      ),
                    ),
                  ),
                  child: Text(
                    holText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: (hasPubAt || hasPubDe)
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: (hasPubAt || hasPubDe)
                          ? (isDark
                                ? const Color(0xFFFCD34D)
                                : const Color(0xFFB45309))
                          : hasSchool
                          ? (isDark
                                ? const Color(0xFF7DD3FC)
                                : const Color(0xFF0369A1))
                          : Colors.transparent,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLeftLabelCell({
    required _TableRowSpec row,
    required ColorScheme cs,
    required bool isDark,
    required Color gridLineColor,
  }) {
    final border = Border(
      right: BorderSide(color: gridLineColor, width: 1.2),
      bottom: BorderSide(
        color: gridLineColor.withValues(alpha: 0.7),
        width: 0.7,
      ),
    );

    switch (row.kind) {
      case _TableRowKind.gap:
        return Container(
          height: row.height,
          decoration: BoxDecoration(
            color: isDark
                ? Colors.black.withValues(alpha: 0.25)
                : const Color(0xFFEDEDE8),
            border: Border(
              right: BorderSide(color: gridLineColor, width: 1.2),
              bottom: BorderSide(color: gridLineColor, width: 0.7),
            ),
          ),
        );

      case _TableRowKind.emptyEvents:
        return Container(
          height: row.height,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: isDark ? AppTheme.darkCard : Colors.white,
            border: border,
          ),
          child: Text(
            'Keine Events $_year',
            style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
          ),
        );

      case _TableRowKind.eventHeader:
        return Container(
          height: row.height,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: isDark ? AppTheme.darkCardElevated : const Color(0xFFF3F4F1),
            border: border,
          ),
          child: Row(
            children: [
              Icon(
                Icons.event_note_outlined,
                size: 14,
                color: AppTheme.primaryColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  row.lane!.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                  ),
                ),
              ),
            ],
          ),
        );

      case _TableRowKind.roleSlot:
        return Container(
          height: row.height,
          padding: const EdgeInsets.only(left: 20, right: 8),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: isDark ? AppTheme.darkCard : Colors.white,
            border: border,
          ),
          child: Text(
            row.roleRow!.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: cs.onSurfaceVariant,
            ),
          ),
        );

      case _TableRowKind.tandemSection:
        return InkWell(
          onTap: () => setState(() => _tandemExpanded = !_tandemExpanded),
          child: Container(
            height: row.height,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF162C2D) : const Color(0xFFE6F4F1),
              border: border,
            ),
            child: Row(
              children: [
                Icon(
                  _tandemExpanded
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_right_rounded,
                  size: 16,
                  color: const Color(0xFF0E7490),
                ),
                const SizedBox(width: 3),
                const Expanded(
                  child: Text(
                    'Tandem',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0E7490),
                    ),
                  ),
                ),
                if (widget.onManageTandemDemand != null)
                  Tooltip(
                    message: 'Tandem-Bedarf verwalten',
                    child: InkWell(
                      onTap: () => widget.onManageTandemDemand!(
                        DateTime(_year, _activeMonth, 1),
                      ),
                      child: const Icon(
                        Icons.tune_rounded,
                        size: 14,
                        color: Color(0xFF0E7490),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

      case _TableRowKind.tandemLane:
        return Container(
          height: row.height,
          padding: const EdgeInsets.only(left: 20, right: 8),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: isDark ? AppTheme.darkCard : Colors.white,
            border: border,
          ),
          child: Text(
            'Pilot ${row.tandemLaneIndex! + 1}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: cs.onSurfaceVariant,
            ),
          ),
        );

      case _TableRowKind.matrixSection:
        return InkWell(
          onTap: () => setState(() => _matrixExpanded = !_matrixExpanded),
          child: Container(
            height: row.height,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1B2B1F) : const Color(0xFFEAF7EE),
              border: border,
            ),
            child: Row(
              children: [
                Icon(
                  _matrixExpanded
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_right_rounded,
                  size: 16,
                  color: AppTheme.successColor,
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    'Team (${row.memberCount})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.successColor,
                    ),
                  ),
                ),
                // Rollenfilter für die Mitarbeiter-Matrix
                PopupMenuButton<String?>(
                  tooltip: 'Mitarbeiter nach Rolle filtern',
                  padding: EdgeInsets.zero,
                  onSelected: (r) => setState(
                    () => _matrixRoleFilter = r == '__all__' ? null : r,
                  ),
                  itemBuilder: (_) => [
                    const PopupMenuItem<String?>(
                      value: '__all__',
                      child: Text('Alle Rollen'),
                    ),
                    const PopupMenuDivider(),
                    for (final r in widget.flightSchool.teamRoles)
                      CheckedPopupMenuItem<String?>(
                        value: r.name,
                        checked: _matrixRoleFilter == r.name,
                        child: Text(r.name),
                      ),
                  ],
                  child: Icon(
                    _matrixRoleFilter != null
                        ? Icons.filter_alt_rounded
                        : Icons.filter_alt_outlined,
                    size: 15,
                    color: AppTheme.successColor,
                  ),
                ),
              ],
            ),
          ),
        );

      case _TableRowKind.memberRow:
        final m = row.member!;
        final isHighlighted = _highlightedUserId == m.id;
        return InkWell(
          onTap: () =>
              setState(() => _highlightedUserId = isHighlighted ? null : m.id),
          child: Container(
            height: row.height,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: isHighlighted
                  ? AppTheme.primaryTint.withValues(alpha: isDark ? 0.25 : 0.85)
                  : (isDark ? AppTheme.darkCard : Colors.white),
              border: border,
            ),
            child: Row(
              children: [
                UserAvatar(
                  avatarUrl: m.avatarUrl,
                  name: m.displayName,
                  radius: 9,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    m.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: isHighlighted
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: isHighlighted
                          ? AppTheme.primaryColor
                          : cs.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
    }
  }

  Widget _buildDayColumn({
    required int dayIdx,
    required int todayIdx,
    required _YearPlanData plan,
    required ColorScheme cs,
    required bool isDark,
    required Color gridLineColor,
  }) {
    final day = _days[dayIdx];
    final isToday = dayIdx == todayIdx;
    final isWeekend =
        day.weekday == DateTime.saturday || day.weekday == DateTime.sunday;
    final holInfo = HolidayCalendarService.infoForDate(_holidayMap, day);
    final isHolidayDay =
        (_showHolidaysAT && holInfo.publicHolidaysAT.isNotEmpty) ||
        (_showHolidaysDEBY && holInfo.publicHolidaysDEBY.isNotEmpty);

    final colBg = isToday
        ? AppTheme.primaryColor.withValues(alpha: isDark ? 0.08 : 0.05)
        : isHolidayDay
        ? (isDark
              ? const Color(0xFF2B2110).withValues(alpha: 0.45)
              : const Color(0xFFFFFBEB))
        : isWeekend
        ? (isDark
              ? Colors.white.withValues(alpha: 0.025)
              : const Color(0xFFF7F8FA))
        : Colors.transparent;

    return Container(
      decoration: BoxDecoration(
        color: colBg,
        border: Border(
          right: BorderSide(
            color: gridLineColor.withValues(alpha: 0.55),
            width: 0.6,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final row in plan.rows)
            _buildBodyCell(
              row: row,
              dayIdx: dayIdx,
              day: day,
              plan: plan,
              cs: cs,
              isDark: isDark,
              gridLineColor: gridLineColor,
            ),
        ],
      ),
    );
  }

  /// Rendert die Event-Namen über die volle Breite des jeweiligen blauen
  /// Event-Balkens (nicht pro Einzeltag abgeschnitten). Bei Events bis 14 Tage
  /// erscheint der Name genau einmal; bei längeren Events alle 14 Tage erneut.
  Widget _buildEventTitleOverlay({
    required _YearPlanData plan,
    required double viewportWidth,
    required bool isDark,
  }) {
    final scrollOffset = _bodyHScroll.hasClients ? _bodyHScroll.offset : 0.0;
    final dayCount = _days.length;
    if (dayCount == 0 || viewportWidth <= 0) return const SizedBox.shrink();

    final firstVis = (scrollOffset / _colW).floor().clamp(0, dayCount - 1);
    final lastVis = ((scrollOffset + viewportWidth) / _colW).ceil().clamp(
      0,
      dayCount - 1,
    );

    final children = <Widget>[];
    double y = 0;

    for (final row in plan.rows) {
      if (row.kind == _TableRowKind.eventHeader && row.lane != null) {
        final lane = row.lane!;
        final seenSpans = <int>{};

        for (var d = firstVis; d <= lastVis; d++) {
          final ev = lane.eventByDay[d];
          if (ev == null) continue;
          final sIdx = lane.eventStartIdxByDay[d];
          if (sIdx < 0 || !seenSpans.add(sIdx)) continue;
          final eIdx = lane.eventEndIdxByDay[d];
          final spanDays = eIdx - sIdx + 1;
          final (_, fg, _) = _eventColors(ev, isDark);
          final isCanceled = ev.status == EventStatusEnum.canceled;
          final isDraft = ev.status == EventStatusEnum.draft;
          final isStage0 = widget.flightSchool.effectiveStageFor(ev) == 0;
          final titleText = isDraft
              ? 'Entwurf · ${ev.displayName}'
              : ev.displayName;
          final dimForOpen =
              _onlyHighlightOpen &&
              (isDraft ||
                  isStage0 ||
                  !ev.team.any(
                    (t) => t.isSlot || t.statusEnum == EventUserStatusEnum.open,
                  ));

          // Bis 14 Tage genau 1 Label über die volle Breite des Events;
          // ab 15 Tagen alle 14 Tage ein weiteres Label im jeweiligen Abschnitt.
          final step = spanDays <= 14 ? spanDays : 14;
          for (var segStart = sIdx; segStart <= eIdx; segStart += step) {
            final segEnd = (segStart + step - 1) > eIdx
                ? eIdx
                : (segStart + step - 1);
            final segDays = segEnd - segStart + 1;
            final leftPx = segStart * _colW - scrollOffset;
            final widthPx = segDays * _colW;
            if (leftPx + widthPx < 0 || leftPx > viewportWidth) continue;

            final padLeft = segStart == sIdx ? 2.0 : 0.0;
            final padRight = segEnd == eIdx ? 2.0 : 0.0;
            final innerWidth = (widthPx - padLeft - padRight).clamp(
              0.0,
              double.infinity,
            );
            if (innerWidth < 12) continue;

            children.add(
              Positioned(
                left: leftPx + padLeft,
                top: y + 2,
                width: innerWidth,
                height: (row.height - 4).clamp(0.0, double.infinity),
                child: Opacity(
                  opacity: dimForOpen ? 0.38 : 1.0,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        titleText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: _colW < 60 ? 10 : 11,
                          fontWeight: FontWeight.w800,
                          color: fg,
                          decoration: isCanceled
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }
        }
      }
      y += row.height;
    }

    return Stack(children: children);
  }

  Widget _buildBodyCell({
    required _TableRowSpec row,
    required int dayIdx,
    required DateTime day,
    required _YearPlanData plan,
    required ColorScheme cs,
    required bool isDark,
    required Color gridLineColor,
  }) {
    final bottomBorder = Border(
      bottom: BorderSide(
        color: gridLineColor.withValues(alpha: 0.55),
        width: 0.6,
      ),
    );

    switch (row.kind) {
      case _TableRowKind.gap:
        return Container(
          height: row.height,
          decoration: BoxDecoration(
            color: isDark
                ? Colors.black.withValues(alpha: 0.22)
                : const Color(0xFFEDEDE8),
            border: bottomBorder,
          ),
        );

      case _TableRowKind.emptyEvents:
        return Container(
          height: row.height,
          decoration: BoxDecoration(border: bottomBorder),
        );

      case _TableRowKind.eventHeader:
        final lane = row.lane!;
        final ev = lane.eventByDay[dayIdx];
        if (ev == null) {
          return InkWell(
            onTap: () => widget.onCreateEventForDay(day),
            child: Container(
              height: row.height,
              decoration: BoxDecoration(border: bottomBorder),
            ),
          );
        }
        final sIdx = lane.eventStartIdxByDay[dayIdx];
        final eIdx = lane.eventEndIdxByDay[dayIdx];
        final isStart = dayIdx == sIdx;
        final isEnd = dayIdx == eIdx;
        final (bg, _, borderCol) = _eventColors(ev, isDark);
        final dimForOpen =
            _onlyHighlightOpen &&
            (ev.status == EventStatusEnum.draft ||
                widget.flightSchool.effectiveStageFor(ev) == 0 ||
                !ev.team.any(
                  (t) => t.isSlot || t.statusEnum == EventUserStatusEnum.open,
                ));

        return Opacity(
          opacity: dimForOpen ? 0.38 : 1.0,
          child: Tooltip(
            message:
                '${ev.displayName}\n${ev.status.label}${ev.location.trim().isNotEmpty ? ' · ${ev.location.trim()}' : ''}${ev.notes.trim().isNotEmpty ? '\n${ev.notes.trim()}' : ''}',
            child: InkWell(
              onTap: () => widget.onEventTap(ev),
              child: Container(
                height: row.height,
                padding: EdgeInsets.fromLTRB(
                  isStart ? 2 : 0,
                  2,
                  isEnd ? 2 : 0,
                  2,
                ),
                decoration: BoxDecoration(border: bottomBorder),
                child: Container(
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(isStart ? 7 : 0),
                      right: Radius.circular(isEnd ? 7 : 0),
                    ),
                    border: Border(
                      top: BorderSide(color: borderCol, width: 1),
                      bottom: BorderSide(color: borderCol, width: 1),
                      left: isStart
                          ? BorderSide(color: borderCol, width: 1.2)
                          : BorderSide.none,
                      right: isEnd
                          ? BorderSide(color: borderCol, width: 1.2)
                          : BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

      case _TableRowKind.roleSlot:
        final slotCell = row.roleRow!.slotByDay[dayIdx];
        if (slotCell == null) {
          return Container(
            height: row.height,
            decoration: BoxDecoration(border: bottomBorder),
          );
        }
        final isStart = dayIdx == slotCell.startIdx;
        final isEnd = dayIdx == slotCell.endIdx;

        // 1) Kompakte Summenzelle für Teamevent-Einladungen
        if (slotCell.isTeamEventSummary) {
          final members = slotCell.teamEventSummaryMembers!;
          final total = members.length;
          final accepted = members
              .where(
                (m) =>
                    m.statusEnum == EventUserStatusEnum.accepted_user ||
                    m.statusEnum == EventUserStatusEnum.accepted_flight_school,
              )
              .length;
          final declined = members
              .where(
                (m) =>
                    m.statusEnum == EventUserStatusEnum.denied_user ||
                    m.statusEnum == EventUserStatusEnum.denied_flight_school,
              )
              .length;
          final pending = (total - accepted - declined).clamp(0, total);
          final allAccepted = total > 0 && accepted == total;
          final sumBg = allAccepted
              ? (isDark ? const Color(0xFF153022) : const Color(0xFFECFDF3))
              : (isDark ? const Color(0xFF1F2340) : AppTheme.primaryTint);
          final sumFg = allAccepted
              ? (isDark ? const Color(0xFF86EFAC) : const Color(0xFF067647))
              : (isDark ? const Color(0xFFC4B5FD) : AppTheme.primaryColor);
          final isMemberHighlighted =
              _highlightedUserId != null &&
              members.any(
                (m) =>
                    m.hasAccount &&
                    (m.userId == _highlightedUserId ||
                        widget.flightSchool.findMemberByAnyId(m.userId)?.id ==
                            _highlightedUserId),
              );
          final dimmed =
              (_highlightedUserId != null && !isMemberHighlighted) ||
              _onlyHighlightOpen;

          return Opacity(
            opacity: dimmed ? 0.28 : 1.0,
            child: Tooltip(
              message:
                  '${slotCell.event.displayName} · Teamevent\n$accepted von $total zugesagt · $pending offen · $declined abgesagt\nKlicken zum Bearbeiten',
              child: InkWell(
                onTap: () => widget.onEventTap(slotCell.event),
                child: Container(
                  height: row.height,
                  padding: EdgeInsets.fromLTRB(
                    isStart ? 2 : 0,
                    1.5,
                    isEnd ? 2 : 0,
                    1.5,
                  ),
                  decoration: BoxDecoration(border: bottomBorder),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: sumBg,
                      borderRadius: BorderRadius.horizontal(
                        left: Radius.circular(isStart ? 6 : 0),
                        right: Radius.circular(isEnd ? 6 : 0),
                      ),
                      border: isMemberHighlighted
                          ? Border.all(color: AppTheme.primaryColor, width: 1.4)
                          : Border.all(
                              color: sumFg.withValues(alpha: 0.35),
                              width: 0.8,
                            ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.groups_outlined, size: 11, color: sumFg),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(
                            '$accepted/$total',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: _colW < 60 ? 9.5 : 10.5,
                              fontWeight: FontWeight.w800,
                              color: sumFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        final tm = slotCell.member;
        final isDraftEvent = slotCell.event.status == EventStatusEnum.draft;
        final isOpen =
            isDraftEvent ||
            tm.isSlot ||
            tm.statusEnum == EventUserStatusEnum.open;
        final (bg, fg, label) = isDraftEvent
            ? (
                isDark ? const Color(0xFF252A32) : const Color(0xFFF1F5F9),
                isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                '–',
              )
            : _roleCellStyle(tm, isDark);
        final cid = slotCell.canonicalUserId;
        final hasConflict =
            !isDraftEvent &&
            cid.isNotEmpty &&
            (plan.userBindingsByDay[dayIdx][cid]?.length ?? 0) >= 2;
        final isHighlighted =
            _highlightedUserId != null && cid == _highlightedUserId;
        final dimmed =
            (_highlightedUserId != null && !isHighlighted) ||
            (_onlyHighlightOpen && (isDraftEvent || !isOpen));

        final fullName = isDraftEvent
            ? 'Entwurf – zuerst auf „Geplant“ umstellen, um Personal einzuteilen'
            : isOpen
            ? 'Offene Stelle (klicken zum Zuteilen)'
            : (tm.name.trim().isNotEmpty
                  ? tm.name.trim()
                  : widget.flightSchool.resolveMemberName(tm.userId));

        final periodLabel = tm.shortPeriodLabel(
          slotCell.event.startTime,
          slotCell.event.endTime,
        );
        return Opacity(
          opacity: dimmed ? 0.28 : 1.0,
          child: Tooltip(
            message:
                '${slotCell.event.displayName} · ${tm.roleLabel}${periodLabel != null ? ' ($periodLabel)' : ''}\n$fullName${tm.isGuest ? ' (ohne Account)' : ''}${hasConflict ? '\n⚠ Doppelbuchung an diesem Tag!' : ''}',
            child: InkWell(
              onTap: isDraftEvent
                  ? () => widget.onEventTap(slotCell.event)
                  : () => _openQuickAssignDialog(slotCell),
              child: Container(
                height: row.height,
                padding: EdgeInsets.fromLTRB(
                  isStart ? 2 : 0,
                  1.5,
                  isEnd ? 2 : 0,
                  1.5,
                ),
                decoration: BoxDecoration(border: bottomBorder),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(isStart ? 6 : 0),
                      right: Radius.circular(isEnd ? 6 : 0),
                    ),
                    border: hasConflict
                        ? Border.all(color: AppTheme.dangerColor, width: 1.3)
                        : isHighlighted
                        ? Border.all(color: AppTheme.primaryColor, width: 1.4)
                        : isDraftEvent
                        ? Border.all(
                            color: fg.withValues(alpha: 0.3),
                            width: 0.8,
                          )
                        : isOpen
                        ? Border.all(
                            color: AppTheme.dangerColor.withValues(alpha: 0.4),
                            width: 0.8,
                          )
                        : tm.isGuest
                        ? Border.all(
                            color: fg.withValues(alpha: 0.35),
                            width: 0.8,
                          )
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (hasConflict) ...[
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 11,
                          color: AppTheme.dangerColor,
                        ),
                        const SizedBox(width: 2),
                      ] else if (tm.isGuest) ...[
                        Icon(
                          Icons.badge_outlined,
                          size: 10,
                          color: fg.withValues(alpha: 0.8),
                        ),
                        const SizedBox(width: 2),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: _colW < 60 ? 10 : 11,
                            fontWeight: isOpen || isHighlighted
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: fg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

      case _TableRowKind.tandemSection:
        final demand = plan.tandemDemandByDay[dayIdx];
        final confirmed = plan.tandemConfirmedByDay[dayIdx];
        final hasInfo = demand > 0 || confirmed > 0;
        final covered = demand == 0 || confirmed >= demand;
        return InkWell(
          onTap: widget.onAdminAssignTandem != null
              ? () => widget.onAdminAssignTandem!(day)
              : null,
          child: Container(
            height: row.height,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF162C2D).withValues(alpha: 0.65)
                  : const Color(0xFFE6F4F1).withValues(alpha: 0.75),
              border: bottomBorder,
            ),
            child: hasInfo
                ? Text(
                    demand > 0 ? '$confirmed/$demand' : '$confirmed',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: covered
                          ? AppTheme.successColor
                          : AppTheme.warningColor,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        );

      case _TableRowKind.tandemLane:
        final laneIdx = row.tandemLaneIndex!;
        final duty = laneIdx < plan.tandemLanes.length
            ? plan.tandemLanes[laneIdx][dayIdx]
            : null;
        if (duty == null) {
          return InkWell(
            onTap: widget.onAdminAssignTandem != null
                ? () => widget.onAdminAssignTandem!(day)
                : null,
            child: Container(
              height: row.height,
              decoration: BoxDecoration(border: bottomBorder),
            ),
          );
        }
        final sIdx = plan.tandemDutyStartByLane[laneIdx][dayIdx];
        final eIdx = plan.tandemDutyEndByLane[laneIdx][dayIdx];
        final isStart = dayIdx == sIdx;
        final isEnd = dayIdx == eIdx;
        final pilotName = widget.flightSchool.resolveMemberName(duty.userId);
        final shortName = _shortFirstName(pilotName);
        final member = widget.flightSchool.findMemberByAnyId(duty.userId);
        final cid = member?.id ?? duty.userId;
        final isHighlighted =
            _highlightedUserId != null && cid == _highlightedUserId;
        final dimmed = _highlightedUserId != null && !isHighlighted;
        final isPending =
            duty.status == TandemDutyStatus.requestedByAdmin ||
            duty.status == TandemDutyStatus.requestedByPilot;
        final isCancelReq =
            duty.status == TandemDutyStatus.cancellationRequested;
        final bg = isCancelReq
            ? AppTheme.dangerBg
            : isPending
            ? AppTheme.warningBg
            : (isDark ? const Color(0xFF133339) : const Color(0xFFE0F2FE));
        final fg = isCancelReq
            ? AppTheme.dangerColor
            : isPending
            ? AppTheme.warningColor
            : (isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1));
        final timeHint = !duty.isFullDay && _colW >= 90
            ? ' ${duty.timeWindowLabel.replaceAll(' Uhr', '')}'
            : '';

        return Opacity(
          opacity: dimmed ? 0.28 : 1.0,
          child: Tooltip(
            message:
                'Tandem: $pilotName\n${duty.timeWindowLabel} · ${duty.status.label}',
            child: InkWell(
              onTap: () => _openTandemDutyAction(duty),
              child: Container(
                height: row.height,
                padding: EdgeInsets.fromLTRB(
                  isStart ? 2 : 0,
                  1.5,
                  isEnd ? 2 : 0,
                  1.5,
                ),
                decoration: BoxDecoration(border: bottomBorder),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(isStart ? 6 : 0),
                      right: Radius.circular(isEnd ? 6 : 0),
                    ),
                    border: isHighlighted
                        ? Border.all(color: AppTheme.primaryColor, width: 1.4)
                        : null,
                  ),
                  child: Text(
                    '$shortName$timeHint',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: _colW < 60 ? 10 : 10.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

      case _TableRowKind.matrixSection:
        // Zeigt Anzahl an diesem Tag verfügbarer & noch freier Teammitglieder
        int freeAvailCount = 0;
        for (final m in plan.members) {
          final kind = plan.availByUserDay[m.id]?[dayIdx];
          final busy =
              (plan.userBindingsByDay[dayIdx][m.id]?.isNotEmpty ?? false);
          if (kind == AvailabilityKind.available && !busy) {
            freeAvailCount++;
          }
        }
        return Container(
          height: row.height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF1B2B1F).withValues(alpha: 0.65)
                : const Color(0xFFEAF7EE).withValues(alpha: 0.75),
            border: bottomBorder,
          ),
          child: freeAvailCount > 0
              ? Text(
                  '$freeAvailCount frei',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.successColor,
                  ),
                )
              : const SizedBox.shrink(),
        );

      case _TableRowKind.memberRow:
        final m = row.member!;
        final bindings = plan.userBindingsByDay[dayIdx][m.id] ?? const [];
        final availKind = plan.availByUserDay[m.id]?[dayIdx];
        final isConflict =
            bindings.length >= 2 ||
            (bindings.isNotEmpty && availKind == AvailabilityKind.blackout);
        final isHighlighted = _highlightedUserId == m.id;
        final dimmed = _highlightedUserId != null && !isHighlighted;

        Color cellBg = Colors.transparent;
        Color cellFg = cs.onSurfaceVariant;
        String text = '';
        String tooltip = '${m.displayName} · ${day.day}.${day.month}.$_year';

        if (isConflict) {
          cellBg = isDark ? const Color(0xFF451A1D) : AppTheme.dangerBg;
          cellFg = AppTheme.dangerColor;
          text = bindings.length >= 2 ? '${bindings.length}× !' : 'Konflikt';
          tooltip +=
              '\n⚠ ${bindings.map((b) => '${b.label} (${b.role})').join(', ')}'
              '${availKind == AvailabilityKind.blackout ? '\n+ Abwesend/Urlaub gemeldet!' : ''}';
        } else if (bindings.isNotEmpty) {
          final b = bindings.first;
          cellBg = b.isTandem
              ? (isDark ? const Color(0xFF133339) : const Color(0xFFE0F2FE))
              : (isDark ? const Color(0xFF1A2C4A) : AppTheme.infoBg);
          cellFg = b.isTandem
              ? (isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1))
              : (isDark ? const Color(0xFF93C5FD) : AppTheme.infoColor);
          text = b.isTandem ? 'Tandem' : b.label;
          tooltip += '\nEingeteilt: ${b.label} (${b.role})';
        } else if (availKind == AvailabilityKind.blackout) {
          cellBg = isDark ? const Color(0xFF3A1C1F) : const Color(0xFFFEE4E2);
          cellFg = isDark ? const Color(0xFFFCA5A5) : AppTheme.dangerColor;
          text = _colW >= 65 ? 'Abwesend' : 'Abw.';
          tooltip += '\nAbwesend / Urlaub';
        } else if (availKind == AvailabilityKind.available) {
          cellBg = isDark ? const Color(0xFF153022) : const Color(0xFFDCFCE7);
          cellFg = isDark ? const Color(0xFF86EFAC) : AppTheme.successColor;
          text = _colW >= 65 ? 'Verfügbar' : '✓';
          tooltip += '\nVerfügbar & frei';
        }

        return Opacity(
          opacity: dimmed ? 0.28 : 1.0,
          child: Tooltip(
            message: tooltip,
            child: Container(
              height: row.height,
              padding: const EdgeInsets.all(1.5),
              decoration: BoxDecoration(border: bottomBorder),
              child: cellBg == Colors.transparent
                  ? const SizedBox.shrink()
                  : Container(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cellBg,
                        borderRadius: BorderRadius.circular(5),
                        border: isConflict
                            ? Border.all(color: AppTheme.dangerColor, width: 1)
                            : null,
                      ),
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: _colW < 60 ? 9.5 : 10,
                          fontWeight: FontWeight.w700,
                          color: cellFg,
                        ),
                      ),
                    ),
            ),
          ),
        );
    }
  }
}

// ==================== INTERNE DATENSTRUKTUREN ====================

class _TableDragScrollBehavior extends MaterialScrollBehavior {
  const _TableDragScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

class _YearPlanData {
  final List<_EventLaneData> lanes;
  final List<List<TandemDuty?>> tandemLanes;
  final List<List<int>> tandemDutyStartByLane;
  final List<List<int>> tandemDutyEndByLane;
  final List<int> tandemDemandByDay;
  final List<int> tandemConfirmedByDay;
  final List<Map<String, List<_UserDayEntry>>> userBindingsByDay;
  final Map<String, List<AvailabilityKind?>> availByUserDay;
  final List<UserSummary> members;
  final List<_TableRowSpec> rows;

  const _YearPlanData({
    required this.lanes,
    required this.tandemLanes,
    required this.tandemDutyStartByLane,
    required this.tandemDutyEndByLane,
    required this.tandemDemandByDay,
    required this.tandemConfirmedByDay,
    required this.userBindingsByDay,
    required this.availByUserDay,
    required this.members,
    required this.rows,
  });
}

class _EventLaneData {
  final int index;
  final String title;
  final List<Event?> eventByDay;
  final List<int> eventStartIdxByDay;
  final List<int> eventEndIdxByDay;
  final List<_LaneRoleRowData> roleRows;

  const _EventLaneData({
    required this.index,
    required this.title,
    required this.eventByDay,
    required this.eventStartIdxByDay,
    required this.eventEndIdxByDay,
    required this.roleRows,
  });
}

class _LaneRoleRowData {
  final String label;
  final String roleNorm;
  final List<_RoleSlotCell?> slotByDay;

  const _LaneRoleRowData({
    required this.label,
    required this.roleNorm,
    required this.slotByDay,
  });
}

class _RoleSlotCell {
  final Event event;
  final TeamMember member;
  final int teamIndex;
  final String canonicalUserId;
  final int startIdx;
  final int endIdx;
  final List<TeamMember>? teamEventSummaryMembers;

  const _RoleSlotCell({
    required this.event,
    required this.member,
    required this.teamIndex,
    required this.canonicalUserId,
    required this.startIdx,
    required this.endIdx,
    this.teamEventSummaryMembers,
  });

  bool get isTeamEventSummary => teamEventSummaryMembers != null;
}

class _UserDayEntry {
  final String label;
  final String role;
  final bool isTandem;
  final bool isPending;

  const _UserDayEntry({
    required this.label,
    required this.role,
    required this.isTandem,
    required this.isPending,
  });
}

class _AssignCandidate {
  final UserSummary member;
  final bool hasRole;
  final bool isAvailable;
  final bool isBlackout;
  final String? conflictText;

  const _AssignCandidate({
    required this.member,
    required this.hasRole,
    required this.isAvailable,
    required this.isBlackout,
    this.conflictText,
  });
}

enum _TableRowKind {
  gap,
  emptyEvents,
  eventHeader,
  roleSlot,
  tandemSection,
  tandemLane,
  matrixSection,
  memberRow,
}

class _TableRowSpec {
  final _TableRowKind kind;
  final double height;
  final _EventLaneData? lane;
  final _LaneRoleRowData? roleRow;
  final int? tandemLaneIndex;
  final int? memberCount;
  final UserSummary? member;

  const _TableRowSpec._({
    required this.kind,
    required this.height,
    this.lane,
    this.roleRow,
    this.tandemLaneIndex,
    this.memberCount,
    this.member,
  });

  const _TableRowSpec.gap()
    : this._(
        kind: _TableRowKind.gap,
        height: _AdminYearTableViewState._gapRowH,
      );

  const _TableRowSpec.emptyEvents()
    : this._(
        kind: _TableRowKind.emptyEvents,
        height: _AdminYearTableViewState._eventRowH,
      );

  const _TableRowSpec.eventHeader(_EventLaneData lane)
    : this._(
        kind: _TableRowKind.eventHeader,
        height: _AdminYearTableViewState._eventRowH,
        lane: lane,
      );

  const _TableRowSpec.roleSlot(_EventLaneData lane, _LaneRoleRowData roleRow)
    : this._(
        kind: _TableRowKind.roleSlot,
        height: _AdminYearTableViewState._roleRowH,
        lane: lane,
        roleRow: roleRow,
      );

  const _TableRowSpec.tandemSection()
    : this._(
        kind: _TableRowKind.tandemSection,
        height: _AdminYearTableViewState._sectionRowH,
      );

  const _TableRowSpec.tandemLane(int idx)
    : this._(
        kind: _TableRowKind.tandemLane,
        height: _AdminYearTableViewState._tandemRowH,
        tandemLaneIndex: idx,
      );

  const _TableRowSpec.matrixSection(int count)
    : this._(
        kind: _TableRowKind.matrixSection,
        height: _AdminYearTableViewState._sectionRowH,
        memberCount: count,
      );

  const _TableRowSpec.memberRow(UserSummary member)
    : this._(
        kind: _TableRowKind.memberRow,
        height: _AdminYearTableViewState._memberRowH,
        member: member,
      );
}
