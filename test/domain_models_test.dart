import 'package:flutter_test/flutter_test.dart';
import 'package:season_planner/core/data/enums/event_status_enum.dart';
import 'package:season_planner/core/data/models/planning_period_model.dart';
import 'package:season_planner/core/data/models/role_document_model.dart';
import 'package:season_planner/core/services/app_update_service.dart';
import 'package:season_planner/core/services/role_document_service.dart';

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

  group('RoleDocument references & sub-checklists', () {
    test('extracts inline & header doc:// refs and formats plain text cleanly', () {
      const md = '''# Startplatz-Checkliste

Siehe auch [Notfallplan](doc://doc_emergency) vor Beginn.

## Verknüpfte Dokumente
- [Funk-Einweisung](doc://doc_radio)

## Vorbereitung
- [ ] Funkgeräte prüfen ([Funk-Einweisung](doc://doc_radio)) & [Akku-Check](doc://doc_battery)
- [ ] Wetter-Briefing durchführen
''';

      final items = parseChecklistMarkdown(md);
      expect(items.length, 2);
      expect(items[0].documentRefs.map((r) => r.documentId).toList(), [
        'doc_radio',
        'doc_battery',
      ]);
      expect(
        items[0].displayText,
        'Funkgeräte prüfen (Funk-Einweisung) & Akku-Check',
      );
      expect(items[1].documentRefs, isEmpty);

      final headerRefs = parseChecklistHeaderDocumentRefs(md);
      expect(headerRefs.map((r) => r.documentId).toList(), [
        'doc_emergency',
        'doc_radio',
      ]);

      expect(extractAllReferencedDocumentIds(md), {
        'doc_emergency',
        'doc_radio',
        'doc_battery',
      });
    });

    test('resolves Obsidian [[wiki]] and relative .md links on import', () {
      const docs = [
        RoleDocument(
          id: 'id_radio',
          flightSchoolId: 'fs1',
          docType: RoleDocumentType.instruction,
          title: 'Funk-Einweisung',
          contentMd: '# Funk',
        ),
        RoleDocument(
          id: 'id_sub',
          flightSchoolId: 'fs1',
          docType: RoleDocumentType.checklist,
          title: 'Startplatz Check',
          contentMd: '- [ ] Windsack',
        ),
      ];

      const input = '''# Hauptcheckliste
![[foto.png]]
- [ ] Funk testen [[Funk-Einweisung]] und [[Startplatz Check|Sub-Check]]
- [ ] Ablauf gemäß [Anleitung](anweisungen/funk_einweisung.md)
- [ ] Extern [Website](https://tragegurt.com)
- [ ] Fehlend [[Unbekanntes Dokument]]
''';

      final res = RoleDocumentService.resolveMarkdownDocumentLinks(
        content: input,
        schoolDocs: docs,
      );

      expect(res.resolvedCount, 3);
      expect(res.unresolvedRefs, ['Unbekanntes Dokument']);
      expect(res.processedMd, contains('![[foto.png]]'));
      expect(res.processedMd, contains('[Funk-Einweisung](doc://id_radio)'));
      expect(res.processedMd, contains('[Sub-Check](doc://id_sub)'));
      expect(res.processedMd, contains('[Anleitung](doc://id_radio)'));
      expect(res.processedMd, contains('[Website](https://tragegurt.com)'));
    });

    test('sub-checklist assignment keys & delete guard work cleanly', () {
      final key = RoleDocumentService.subChecklistAssignmentKey('asgn_1', 'chk_2');
      expect(key, 'asgn_1__ref__chk_2');
      expect(RoleDocumentService.isSubChecklistAssignmentKey(key), isTrue);
      expect(RoleDocumentService.isSubChecklistAssignmentKey('asgn_1'), isFalse);
      expect(RoleDocumentService.extractSubChecklistId(key), 'chk_2');

      const target = RoleDocument(
        id: 'doc_a',
        flightSchoolId: 'fs1',
        docType: RoleDocumentType.instruction,
        title: 'Funk-Einweisung',
        contentMd: '# Funk',
      );
      const refDoc = RoleDocument(
        id: 'doc_b',
        flightSchoolId: 'fs1',
        docType: RoleDocumentType.checklist,
        title: 'Hauptcheckliste',
        contentMd: '- [ ] Prüfen [Funk](doc://doc_a)',
      );
      const unrelated = RoleDocument(
        id: 'doc_c',
        flightSchoolId: 'fs1',
        docType: RoleDocumentType.checklist,
        title: 'Andere',
        contentMd: '- [ ] Nichts',
      );

      final refs = RoleDocumentService.findReferencingDocuments(
        target,
        const [target, refDoc, unrelated],
      );
      expect(refs.map((d) => d.id).toList(), ['doc_b']);
    });
  });

  group('AppUpdateService.evaluate', () {
    const baseCfg = AppConfigModel(
      androidMinBuild: 10,
      androidLatestBuild: 12,
      androidStoreUrl:
          'https://play.google.com/store/apps/details?id=com.tragegurt.seasonplanner',
      iosMinBuild: 9,
      iosLatestBuild: 11,
      iosStoreUrl: 'https://apps.apple.com/app/id123456789',
      webMinBuild: 12,
      webLatestBuild: 12,
      updateMessage: 'Neue Version verfügbar.',
    );

    test('maintenance mode takes precedence over version checks', () {
      const maintCfg = AppConfigModel(
        androidMinBuild: 1,
        androidLatestBuild: 1,
        maintenanceMode: true,
        maintenanceMessage: 'Server-Wartung bis 14:00 Uhr.',
      );
      final res = AppUpdateService.evaluate(
        config: maintCfg,
        platform: AppPlatformKind.android,
        currentBuild: 99,
        currentVersion: '9.9.9',
      );
      expect(res.status, AppUpdateStatus.maintenance);
      expect(res.isBlocking, isTrue);
      expect(res.message, 'Server-Wartung bis 14:00 Uhr.');
    });

    test('distinguishes forceUpdate, optionalUpdate, and upToDate per platform', () {
      final forceAndroid = AppUpdateService.evaluate(
        config: baseCfg,
        platform: AppPlatformKind.android,
        currentBuild: 9,
        currentVersion: '1.0.8',
      );
      expect(forceAndroid.status, AppUpdateStatus.forceUpdate);
      expect(forceAndroid.isBlocking, isTrue);

      final optAndroid = AppUpdateService.evaluate(
        config: baseCfg,
        platform: AppPlatformKind.android,
        currentBuild: 10,
        currentVersion: '1.0.9',
      );
      expect(optAndroid.status, AppUpdateStatus.optionalUpdate);
      expect(optAndroid.isBlocking, isFalse);

      final okAndroid = AppUpdateService.evaluate(
        config: baseCfg,
        platform: AppPlatformKind.android,
        currentBuild: 12,
        currentVersion: '1.0.11',
      );
      expect(okAndroid.status, AppUpdateStatus.upToDate);

      // iOS is evaluated independently from Android
      final optIos = AppUpdateService.evaluate(
        config: baseCfg,
        platform: AppPlatformKind.ios,
        currentBuild: 9,
        currentVersion: '1.0.8',
      );
      expect(optIos.status, AppUpdateStatus.optionalUpdate);
      expect(optIos.storeUrl, 'https://apps.apple.com/app/id123456789');

      // Web forces reload when min == latest == 12
      final forceWeb = AppUpdateService.evaluate(
        config: baseCfg,
        platform: AppPlatformKind.web,
        currentBuild: 11,
        currentVersion: '1.0.10',
      );
      expect(forceWeb.status, AppUpdateStatus.forceUpdate);
    });
  });
}
