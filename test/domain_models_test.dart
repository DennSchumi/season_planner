import 'package:flutter_test/flutter_test.dart';
import 'package:season_planner/core/data/enums/event_status_enum.dart';
import 'package:season_planner/core/data/models/planning_period_model.dart';

void main() {
  group('EventStatusEnum', () {
    test('parses known values including draft and falls back to scheduled', () {
      expect(EventStatusEnum.parse('draft'), EventStatusEnum.draft);
      expect(EventStatusEnum.draft.isDraft, isTrue);
      expect(EventStatusEnum.parse('scheduled'), EventStatusEnum.scheduled);
      expect(EventStatusEnum.parse('provisional'), EventStatusEnum.provisional);
      expect(EventStatusEnum.parse('canceled'), EventStatusEnum.canceled);
      expect(EventStatusEnum.parse('done'), EventStatusEnum.done);
      expect(EventStatusEnum.parse('unknown_value'), EventStatusEnum.scheduled);
      expect(EventStatusEnum.parse(null), EventStatusEnum.scheduled);
    });
  });

  group('PlanningStage & PlanningPeriod', () {
    test('maps integers 0..3 to PlanningStage values', () {
      expect(PlanningStage.fromInt(0), PlanningStage.draft);
      expect(PlanningStage.draft.isDraft, isTrue);
      expect(PlanningStage.fromInt(1), PlanningStage.availability);
      expect(PlanningStage.fromInt(2), PlanningStage.application);
      expect(PlanningStage.fromInt(3), PlanningStage.production);
      expect(PlanningStage.fromInt(null), PlanningStage.production);
    });

    test('containsDate checks inclusive calendar date boundaries', () {
      final period = PlanningPeriod(
        id: 'p1',
        flightSchoolId: 'fs1',
        seasonLabel: 'Saison 2027',
        stage: PlanningStage.draft,
        startDate: DateTime(2027, 3, 1),
        endDate: DateTime(2027, 10, 31),
      );

      expect(period.hasDateRange, isTrue);
      expect(period.containsDate(DateTime(2027, 2, 28, 23, 59)), isFalse);
      expect(period.containsDate(DateTime(2027, 3, 1, 0, 0)), isTrue);
      expect(period.containsDate(DateTime(2027, 6, 15, 14, 30)), isTrue);
      expect(period.containsDate(DateTime(2027, 10, 31, 22, 0)), isTrue);
      expect(period.containsDate(DateTime(2027, 11, 1, 0, 0)), isFalse);
    });
  });
}
