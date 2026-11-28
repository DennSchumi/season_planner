/// Berechnet gesetzliche Feiertage (AT & DE-Bayern) sowie österreichische
/// Schulferien (Tirol / Westösterreich) dynamisch für jedes beliebige Jahr.
/// Reine Dart-Logik ohne externe APIs oder Netzwerk-Abhängigkeiten.
class DayHolidayInfo {
  final List<String> publicHolidaysAT;
  final List<String> publicHolidaysDEBY;
  final String? schoolHolidayAT;

  const DayHolidayInfo({
    this.publicHolidaysAT = const [],
    this.publicHolidaysDEBY = const [],
    this.schoolHolidayAT,
  });

  bool get isEmpty =>
      publicHolidaysAT.isEmpty &&
      publicHolidaysDEBY.isEmpty &&
      schoolHolidayAT == null;
}

class HolidayCalendarService {
  const HolidayCalendarService._();

  /// Berechnet den Ostersonntag nach dem Meeus/Jones/Butcher-Algorithmus.
  static DateTime easterSunday(int year) {
    final a = year % 19;
    final b = year ~/ 100;
    final c = year % 100;
    final d = b ~/ 4;
    final e = b % 4;
    final f = (b + 8) ~/ 25;
    final g = (b - f + 1) ~/ 3;
    final h = (19 * a + b - d - g + 15) % 30;
    final i = c ~/ 4;
    final k = c % 4;
    final l = (32 + 2 * e + 2 * i - h - k) % 7;
    final m = (a + 11 * h + 22 * l) ~/ 451;
    final month = (h + l - 7 * m + 114) ~/ 31;
    final day = ((h + l - 7 * m + 114) % 31) + 1;
    return DateTime(year, month, day);
  }

  static int _dayKey(DateTime d) => d.month * 100 + d.day;

  /// Gesetzliche Feiertage Österreich.
  static Map<int, String> publicHolidaysAT(int year) {
    final easter = easterSunday(year);
    final map = <int, String>{
      _dayKey(DateTime(year, 1, 1)): 'Neujahr',
      _dayKey(DateTime(year, 1, 6)): 'Hl. Drei Könige',
      _dayKey(easter.add(const Duration(days: 1))): 'Ostermontag',
      _dayKey(DateTime(year, 5, 1)): 'Staatsfeiertag',
      _dayKey(easter.add(const Duration(days: 39))): 'Christi Himmelfahrt',
      _dayKey(easter.add(const Duration(days: 50))): 'Pfingstmontag',
      _dayKey(easter.add(const Duration(days: 60))): 'Fronleichnam',
      _dayKey(DateTime(year, 8, 15)): 'Mariä Himmelfahrt',
      _dayKey(DateTime(year, 10, 26)): 'Nationalfeiertag',
      _dayKey(DateTime(year, 11, 1)): 'Allerheiligen',
      _dayKey(DateTime(year, 12, 8)): 'Mariä Empfängnis',
      _dayKey(DateTime(year, 12, 25)): 'Christtag',
      _dayKey(DateTime(year, 12, 26)): 'Stefanitag',
    };
    return map;
  }

  /// Gesetzliche Feiertage Deutschland (Bayern).
  static Map<int, String> publicHolidaysDEBY(int year) {
    final easter = easterSunday(year);
    final map = <int, String>{
      _dayKey(DateTime(year, 1, 1)): 'Neujahr',
      _dayKey(DateTime(year, 1, 6)): 'Hl. Drei Könige',
      _dayKey(easter.subtract(const Duration(days: 2))): 'Karfreitag',
      _dayKey(easter.add(const Duration(days: 1))): 'Ostermontag',
      _dayKey(DateTime(year, 5, 1)): 'Tag der Arbeit',
      _dayKey(easter.add(const Duration(days: 39))): 'Christi Himmelfahrt',
      _dayKey(easter.add(const Duration(days: 50))): 'Pfingstmontag',
      _dayKey(easter.add(const Duration(days: 60))): 'Fronleichnam',
      _dayKey(DateTime(year, 8, 15)): 'Mariä Himmelfahrt',
      _dayKey(DateTime(year, 10, 3)): 'Tag d. Dt. Einheit',
      _dayKey(DateTime(year, 11, 1)): 'Allerheiligen',
      _dayKey(DateTime(year, 12, 25)): '1. Weihnachtstag',
      _dayKey(DateTime(year, 12, 26)): '2. Weihnachtstag',
    };
    return map;
  }

  /// Österreichische Schulferien (Tirol / Westösterreich: Tirol, Vorarlberg,
  /// Salzburg, Oberösterreich, Steiermark, Kärnten) nach offizieller
  /// Schulzeitgesetz-Regelung:
  /// - Weihnachtsferien: 24.12.–06.01.
  /// - Semesterferien (Tirol): 2. Montag im Februar (Mo–Sa, inkl. angrenzendem So)
  /// - Osterferien: Samstag vor Palmsonntag bis Ostermontag
  /// - Pfingstferien: Pfingstsamstag bis Pfingstmontag
  /// - Sommerferien (West/Tirol): 2. Samstag im Juli (erster Sa >= 8. Juli)
  ///   für 9 Wochen bis zum darauffolgenden Sonntag im September
  /// - Herbstferien (AT einheitlich): 27.10.–31.10.
  static Map<int, String> schoolHolidaysAT(int year) {
    final map = <int, String>{};
    final easter = easterSunday(year);

    void addRange(DateTime start, DateTime end, String label) {
      var cur = DateTime(start.year, start.month, start.day);
      final last = DateTime(end.year, end.month, end.day);
      while (!cur.isAfter(last)) {
        if (cur.year == year) {
          map[_dayKey(cur)] = label;
        }
        cur = cur.add(const Duration(days: 1));
      }
    }

    // Weihnachtsferien (Jahresanfang & Jahresende)
    addRange(DateTime(year, 1, 1), DateTime(year, 1, 6), 'Weihnachtsferien');
    addRange(DateTime(year, 12, 24), DateTime(year, 12, 31), 'Weihnachtsferien');

    // Semesterferien Tirol: 2. Montag im Februar (6 Tage Mo–Sa + So)
    var feb1 = DateTime(year, 2, 1);
    final daysToFirstMon = (DateTime.monday - feb1.weekday) % 7;
    final firstMonFeb = feb1.add(Duration(days: daysToFirstMon));
    final secondMonFeb = firstMonFeb.add(const Duration(days: 7));
    addRange(
      secondMonFeb,
      secondMonFeb.add(const Duration(days: 6)),
      'Semesterferien AT',
    );

    // Osterferien: Samstag vor Palmsonntag (Ostern - 8 Tage) bis Ostermontag (+1)
    addRange(
      easter.subtract(const Duration(days: 8)),
      easter.add(const Duration(days: 1)),
      'Osterferien AT',
    );

    // Pfingstferien: Pfingstsamstag (Ostern + 48) bis Pfingstmontag (Ostern + 50)
    addRange(
      easter.add(const Duration(days: 48)),
      easter.add(const Duration(days: 50)),
      'Pfingstferien AT',
    );

    // Sommerferien Tirol/West: erster Samstag zwischen 8. und 14. Juli (9 Wochen)
    var summerStart = DateTime(year, 7, 8);
    while (summerStart.weekday != DateTime.saturday) {
      summerStart = summerStart.add(const Duration(days: 1));
    }
    final summerEnd = summerStart.add(const Duration(days: 64)); // 9 Wochen + So
    addRange(summerStart, summerEnd, 'Sommerferien AT');

    // Herbstferien (österreichweit einheitlich 27.10.–31.10.)
    addRange(DateTime(year, 10, 27), DateTime(year, 10, 31), 'Herbstferien AT');

    return map;
  }

  /// Baut eine schnelle Lookup-Map (Tag des Jahres -> DayHolidayInfo) für das ganze Jahr.
  static Map<int, DayHolidayInfo> buildYearMap(int year) {
    final at = publicHolidaysAT(year);
    final de = publicHolidaysDEBY(year);
    final school = schoolHolidaysAT(year);

    final allKeys = <int>{...at.keys, ...de.keys, ...school.keys};
    final result = <int, DayHolidayInfo>{};
    for (final k in allKeys) {
      result[k] = DayHolidayInfo(
        publicHolidaysAT: at.containsKey(k) ? [at[k]!] : const [],
        publicHolidaysDEBY: de.containsKey(k) ? [de[k]!] : const [],
        schoolHolidayAT: school[k],
      );
    }
    return result;
  }

  static DayHolidayInfo infoForDate(
    Map<int, DayHolidayInfo> yearMap,
    DateTime date,
  ) {
    return yearMap[_dayKey(date)] ?? const DayHolidayInfo();
  }
}
