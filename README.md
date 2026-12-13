# Tragegurt – Season Planner

Mandantenfähige Saison-, Kurs-, Personal-, Tandem- und Compliance-Planungsplattform für Gleitschirm- und Flugschulen.

- **Web-App:** https://planner.tragegurt.com
- **Produktwebsite:** https://tragegurt.com
- **Backend:** Self-Hosted Appwrite 2.x (`https://appwrite.tragegurt.com/v1`, Projekt-ID: `tragegurt`)
- **Plattformen:** Flutter Web, Android (`com.tragegurt.seasonplanner`), iOS (`com.tragegurt.seasonplanner`)

---

## Dokumentation

| Dokument | Inhalt |
|---|---|
| [`docs/PROJEKTDOKUMENTATION.md`](docs/PROJEKTDOKUMENTATION.md) | Vollständige Architektur-, Server-, Datenbank- (Live-Schema), Storage-, Functions-, Sicherheits-, CI/CD- und Backup-/Restore-Dokumentation |
| [`docs/ios_release_setup.md`](docs/ios_release_setup.md) | Schritt-für-Schritt-Einrichtung für Apple Developer Account, Zertifikate, APNs/Firebase & automatischen TestFlight-Upload |
| [`play_store_assets/03_store_texte_und_eintraege.md`](play_store_assets/03_store_texte_und_eintraege.md) | Store-Beschreibungstexte, Rechts-URLs & Review-Hinweise für Google Play & App Store Connect |

---

## Projektstruktur

```text
season_planner/
├── .github/workflows/       # CI/CD: Android (APK & AAB) & iOS (IPA & TestFlight)
├── android/                 # Android-App (compileSdk 36, minSdk 23, Adaptive Icons)
├── appwrite_functions/      # Serverless Backend Functions (Node 22)
│   ├── audit_pdf_merger/    # PDF-Sammelmappe für Behörden-Audits
│   ├── ics_feed/            # Persönlicher iCalendar-Feed (ics.tragegurt.com)
│   ├── push_notifier/       # Event-getriggerter FCM-Push-Versand
│   └── tragegurt_security/  # AuthZ, Admin-Aktionen, DSGVO & geplante Jobs
├── docs/                    # Projektdokumentation & iOS-Release-Anleitung
├── ios/                     # iOS-App (CocoaPods, FCM/APNs)
├── lib/                     # Flutter-Quellcode
│   ├── core/                # Appwrite-Config, Theme, Router, Modelle, Services, Shared Widgets
│   ├── user/                # Teammitglied-Bereich (Home, Kalender, Verfügbarkeiten, Zeiten, Qualis)
│   └── fsAdmin/             # Flugschul-Admin-Bereich (Jahrestabelle, Events, Personal, Tandem, Audit)
├── play_store_assets/       # App-Icon, Feature Graphic & Store-Texte
├── test/                    # Unit-Tests
├── web/                     # Flutter-Web-Einstieg, Manifest & PWA-Icons
└── pubspec.yaml             # Versionierung & Abhängigkeiten
```

*(Angrenzende Tragegurt-Projekte wie `inventar_manager` und die statische Produktwebsite `website` liegen getrennt als eigene Ordner auf gleicher Ebene neben `season_planner`.)*

---

## Lokale Entwicklung & Builds

### Voraussetzungen
- Flutter SDK (Channel `stable`, Dart `^3.7.0`)
- Für lokale Android-Builds: JDK 17 & Android SDK

### Befehle
```bash
# Abhängigkeiten installieren
flutter pub get

# Statische Analyse & Tests
flutter analyze
flutter test

# Web-App lokal starten
flutter run -d chrome

# Web-Release-Build (auf Windows inkl. --no-tree-shake-icons)
flutter build web --release --no-pub --no-web-resources-cdn --no-tree-shake-icons
```

### Mobile Releases (CI/CD)
Ein Git-Tag im Format `vX.Y.Z` (nach Erhöhung von `version:` in `pubspec.yaml`) löst automatisch beide GitHub-Actions-Workflows aus:
- **Android:** baut signiertes `app-release.apk` und Play-Store-`app-release.aab`
- **iOS:** baut signierte `.ipa` und lädt automatisch zu TestFlight hoch
