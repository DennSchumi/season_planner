# Tragegurt – Season Planner: Projektdokumentation

> **Stand:** 19.12.2026 · **App-Version:** `1.0.9+10` · **Repository:** `https://github.com/DennSchumi/season_planner`  
> **Plattformen:** Flutter Web, Android (`com.tragegurt.seasonplanner`), iOS (`com.tragegurt.seasonplanner`)  
> **Backend:** Self-Hosted Appwrite 2.x (`https://appwrite.tragegurt.com/v1`, Projekt-ID: `tragegurt`)

---

## Inhaltsverzeichnis

1. [Projektüberblick & Funktionsumfang](#1-projektüberblick--funktionsumfang)
2. [Systemarchitektur & Tech-Stack](#2-systemarchitektur--tech-stack)
3. [Server-, Domain- & Appwrite-Konfiguration](#3-server--domain---appwrite-konfiguration)
4. [Datenbankstrukturen (Live-Schema)](#4-datenbankstrukturen-live-schema)
   - [4.1 ER-Übersicht](#41-er-übersicht)
   - [4.2 Datenbank `core_db` (9 Tabellen)](#42-datenbank-core_db-tragegurt-core--9-tabellen)
   - [4.3 Datenbank `season_planner_db` (11 Tabellen)](#43-datenbank-season_planner_db-season-planner--11-tabellen)
   - [4.4 Datenbank `inventory_db` (3 Tabellen, geteilt)](#44-datenbank-inventory_db-inventar-manager--3-tabellen-geteilt)
5. [Storage Buckets & Dateiverwaltung](#5-storage-buckets--dateiverwaltung)
6. [Appwrite Functions (Serverless Backend)](#6-appwrite-functions-serverless-backend)
7. [Authentifizierung, Rollen-, Rechte- & Sicherheitskonzept (DSGVO)](#7-authentifizierung-rollen--rechte---sicherheitskonzept-dsgvo)
8. [Fachlogik & Kernmodule der Flutter-App](#8-fachlogik--kernmodule-der-flutter-app)
9. [Codebase-Struktur](#9-codebase-struktur)
10. [Build-, CI/CD- & Release-Prozess](#10-build--cicd---release-prozess)
11. [Backup- & Disaster-Recovery-Konzept](#11-backup---disaster-recovery-konzept)
12. [Monitoring, Wartung & bekannte Betriebsregeln](#12-monitoring-wartung--bekannte-betriebsregeln)

---

## 1. Projektüberblick & Funktionsumfang

**Tragegurt – Season Planner** ist eine mandantenfähige Plattform zur Saison-, Kurs-, Personal-, Tandem- und Compliance-Planung für Gleitschirm- und Flugschulen im deutschsprachigen Raum. Ein Benutzerkonto kann Mitglied (oder Admin) in **mehreren Flugschulen gleichzeitig** sein und teilt sich die Benutzer- und Flugschulbasis (`core_db`) mit dem Tragegurt Inventar-Manager (`https://inventar.tragegurt.com`).

### Kernfunktionen für Teammitglieder (User-Modus)
- **Startseite & To-Do-Zentrale:** Offene Anfragen, offene Bewerbungsstellen, ausstehende Sicherheits-Checklisten, fällige Stundenzettel, Ablaufwarnungen für Qualifikationen und aktuelle Events.
- **Kalender (Monat & Agenda):** Eigene Einsätze (inkl. ausgegrauter Resttage bei Teilzeitraum-Zuweisungen), offene Stellen, Tandemdienste, Verfügbarkeiten/Abwesenheiten sowie ausgegraute Gesamtübersicht aller Schul-Events für das Stammteam.
- **Bewerbungen, Bestätigungen & Platztausch:** Bewerben auf offene Stellen (Stufe 2/3), Zu-/Absage direkter Anfragen, Ersatzanfrage und kollegialer Platztausch (Stufe 3) mit automatischer schulübergreifender Doppelbuchungsprüfung.
- **Verfügbarkeiten & Blackouts:** Zeitraum-basierte Meldung von Verfügbarkeiten (Stufe 1) und Abwesenheiten (Blackouts).
- **Qualifikationen, Dokumente & Checklisten:** Hochladen von Lizenzen/Nachweisen (inkl. clientseitiger Bild-/PDF-Komprimierung), Lesen von Arbeitsanweisungen, digitales Ausfüllen und Unterschreiben von Event-Checklisten.
- **Stundenzettel (Lehrpersonal):** Erfassung täglicher Arbeits-/Lehrzeiten pro Event inkl. Unterschrift sowie PDF-/CSV-Export.
- **Persönliches Profil & Sicherheit:** Profilbild, Notfallkontakt, Lizenzdaten, direktes Ändern/Zurücksetzen des Passworts, Benachrichtigungseinstellungen, persönliches ICS-Kalender-Abo, DSGVO-Datenexport (JSON) und vollständige Kontolöschung.

### Kernfunktionen für Flugschul-Admins (Admin-Modus)
- **Admin-Übersicht:** Aufgaben-Dashboard (Beitrittsanfragen, Bewerbungen, Ersatz-/Tauschanfragen, Qualifikationsprüfungen, Tandem-Anfragen, fehlende Checklisten/Stundenzettel, unbesetzte Stellen der nächsten 14/90 Tage).
- **Kalender & Admin-Jahrestabelle (`Monat | Agenda | Tabelle`):**
  - Vollbildfähige, horizontal virtualisierte 365-Tage-Jahrestabelle mit Zoom (`S`/`M`/`L`), Monats-Schnellsprung, Event-Spuren, dynamischen Rollenzeilen, Tandem-Block, einklappbarer Team-Verfügbarkeitsmatrix sowie einzeln zuschaltbaren Feiertagen (AT, DE-Bayern) und Schulferien (AT Tirol/West).
  - Direktes Zuteilen (Account, Anfrage oder Platzhalter-Name ohne Account) inkl. zeitlicher Aufteilung einer Position über mehrere Tage (z. B. Mo–Mi / Do–So).
- **Events & Vorlagen:** Einzelevents, Serienevents, wiederverwendbare Event-Vorlagen, Status-Workflow (`Entwurf`, `Geplant`, `Zugesagt`, `Abgesagt`, `Abgeschlossen`), Teamevent-Einladungen (Alle / Nur Stammteam / Individuell).
- **Platzhalter-Namen & Auto-Verknüpfung:** Vorplanung mit Namen ohne Account inkl. Schnellauswahl bereits genutzter Namen; bei späterer Bestätigung einer Beitrittsanfrage automatischer Namensabgleich über alle Events und Übernahme inkl. automatischer Zuweisung der Rollen & verknüpften Pflicht-Qualifikationen.
- **Personal-, Rollen-, Qualifikations- & Saisonverwaltung:** Team-Stufen (`Stammteam`, `Erweitertes Team`, `Nur Tandem`), dynamische Rollen, Pflicht-Qualifikationen, Arbeitsanweisungen/Checklisten, Planungsstufen (`Stufe 0 – Entwurf` bis `Stufe 3 – Produktion`), Tandem-Bedarf & -Dienste, Stundenzettel-Auswertung, ÖAeC-Audit-Exporte (Stellenbesetzungsplan, Sammel-PDF) und Audit-Log.

---

## 2. Systemarchitektur & Tech-Stack

```mermaid
flowchart LR
    subgraph Clients["Clients (Flutter 3.x / Dart ^3.7)"]
        WEB["Web SPA\nplanner.tragegurt.com"]
        AND["Android App\nGoogle Play"]
        IOS["iOS App\nTestFlight / App Store"]
    end

    subgraph Appwrite["Self-Hosted Appwrite 2.x (appwrite.tragegurt.com)"]
        AUTH["Appwrite Auth\n(E-Mail/Passwort, Email OTP, OAuth2)"]
        RT["Appwrite Realtime\n(WebSockets)"]
        DB_CORE[("TablesDB: core_db\n7 Tabellen")]
        DB_SP[("TablesDB: season_planner_db\n11 Tabellen")]
        DB_INV[("TablesDB: inventory_db\n3 Tabellen")]
        ST["Appwrite Storage\n7 Buckets (verschlüsselt + AV)"]
        SITES["Appwrite Sites\n(season_planner, tragegurt_web)"]
        subgraph FNS["Appwrite Functions (Node.js 22)"]
            FN_SEC["tragegurt_security\n(AuthZ, DSGVO, Cron)"]
            FN_PUSH["push_notifier\n(Event-getriggerte Pushes)"]
            FN_ICS["ics_feed\n(ics.tragegurt.com)"]
            FN_PDF["audit_pdf_merger\n(PDF-Sammelmappe)"]
        end
        MSG["Appwrite Messaging\n(SMTP + FCM)"]
    end

    FCM["Firebase Cloud Messaging\n(Android / iOS Push)"]
    SMTP["SMTP Mailserver\n(OTP, Recovery)"]

    WEB & AND & IOS -->|HTTPS REST + WebSocket| Appwrite
    AUTH --> SMTP
    FN_PUSH --> MSG --> FCM
    FN_SEC --> DB_CORE & DB_SP & DB_INV & ST
    FN_ICS --> DB_CORE & DB_SP
    FN_PDF --> ST
```

### Frontend Tech-Stack (`pubspec.yaml`)
| Komponente | Paket / Version | Zweck |
|---|---|---|
| Framework | Flutter (Dart SDK `^3.7.0`) | Cross-Platform UI (Web, Android, iOS) |
| Backend SDK | `appwrite ^26.2.0` | Auth, TablesDB, Storage, Functions, Realtime |
| State Management | `provider ^6.1.5` | `UserProvider`, `FlightSchoolProvider` |
| Push (Native) | `firebase_core ^5.2.0`, `firebase_messaging ^17.1.0` | FCM-Registrierung & Push-Empfang (Android/iOS) |
| Lokale Benachrichtigungen | `flutter_local_notifications ^22.3.3` | Lokale System-Notifications & Android-Channels |
| PDF-Rendering & -Erstellung | `pdfrx ^2.4.8`, `pdf ^3.11.3` | Native/Web-PDF-Vorschau, Stundenzettel- & Audit-PDFs |
| Medien & Dateien | `file_picker ^10.0.0`, `image_picker ^1.1.2`, `image ^4.13.1`, `signature ^6.4.0` | Upload, clientseitige Bildkompression, Unterschriften |
| Markdown & Kalender | `flutter_markdown_plus ^1.0.12`, `add_2_calendar_new ^1.0.4` | Arbeitsanweisungen, nativer Kalenderexport |
| Lokaler Cache | `shared_preferences ^2.3.5` | Session-Flag, Notification-Prefs, Tabellen-Prefs, Offline-User-Cache |
| Typografie | `google_fonts ^6.2.1` + lokales `Inter`-Font-Bundle | DSGVO-konforme lokale Schriftarten (kein externer Font-Fetch nötig) |

---

## 3. Server-, Domain- & Appwrite-Konfiguration

### 3.1 Domains & Endpunkte
| URL | Dienst / Ziel | Zweck |
|---|---|---|
| `https://appwrite.tragegurt.com/v1` | Self-Hosted Appwrite API | Zentrales Backend (Projekt-ID: `tragegurt`) |
| `https://planner.tragegurt.com` | Appwrite Site `season_planner` | Flutter Web SPA (Season Planner) |
| `https://tragegurt.com` | Appwrite Site `tragegurt_web` | Produktwebsite + Rechtsseiten (`/impressum`, `/datenschutz`, `/agb`, `/konto-loeschen`) |
| `https://admin.tragegurt.com` | Appwrite Site `tragegurt_admin` | Plattform Super-Admin Panel (Flugschulen, Abos, App-Versionen, Wartung, Support) |
| `https://ics.tragegurt.com` | Appwrite Function `ics_feed` | Dynamische iCalendar-Feeds (`?type=user\|school&id=...&token=...`) |
| `https://inventar.tragegurt.com` | Inventar-Manager Web | Schwester-App auf derselben Appwrite-Instanz (`core_db` + `inventory_db`) |

> **Client-Konfiguration:** Alle URLs und IDs sind in [lib/core/appwrite_config.dart](file:///g:/Meine%20Ablage/Projekte/Tragegurt/season_planner/lib/core/appwrite_config.dart) zentral hinterlegt und lassen sich per `--dart-define` überschreiben (`APPWRITE_ENDPOINT`, `APPWRITE_PROJECT_ID`, `WEB_BASE_URL`, `ICS_FEED_URL`, `INVENTORY_WEB_URL`, `APPWRITE_FCM_PROVIDER_ID`, `APPWRITE_APNS_PROVIDER_ID`).

### 3.2 Appwrite Sites (Static Hosting)
| Site-ID | Name | Framework / Adapter | Output-Verzeichnis | Fallback-Datei | Aktiv |
|---|---|---|---|---|---|
| `season_planner` | Season Planner | `other` / `static` | `./` | `index.html` (SPA-Routing inkl. `/reset-password`) | Ja |
| `tragegurt_web` | Tragegurt Website | `other` / `static` | `.` | *(keine)* | Ja |
| `tragegurt_admin` | Tragegurt Super-Admin | `other` / `static` | `.` | `index.html` | Ja |

### 3.3 Appwrite Messaging Provider
| Provider-ID | Name | Typ | Engine | Status | Zweck |
|---|---|---|---|---|---|
| `6b0345a7000f0260421c` | Production sender | `email` | `smtp` | Aktiv | Versand von Registrierungs-OTPs & Passwort-Reset-Links |
| `6b06f19b000394981ebf` | Google Pushup | `push` | `fcm` | Aktiv | Hintergrund-Push-Benachrichtigungen über Firebase Cloud Messaging |

> **Hinweis iOS Push:** Für iOS-Push über Firebase wird der APNs-Schlüssel (`.p8`) im Firebase-Projekt hinterlegt (FCM-Bridge) oder optional ein eigener APNs-Provider in Appwrite über `--dart-define=APPWRITE_APNS_PROVIDER_ID=...` angebunden.

### 3.4 Appwrite Auth & Plattform-Registrierung
In der Appwrite-Konsole (Projekt `tragegurt`) sind folgende Plattformen und Auth-Methoden konfiguriert:
- **Web-Plattformen:** `planner.tragegurt.com`, `tragegurt.com`, `inventar.tragegurt.com` (zwingend erforderlich für CORS, OAuth2-Redirects & Passwort-Recovery-URLs).
- **Android-Plattform:** Package Name `com.tragegurt.seasonplanner` (mit `google-services.json` für FCM).
- **iOS-Plattform:** Bundle ID `com.tragegurt.seasonplanner` (mit `GoogleService-Info.plist` für FCM).
- **Auth-Methoden:** E-Mail & Passwort, E-Mail-OTP (6-stelliger Einmal-Code bei Registrierung), OAuth2 (Google / Apple), Passwort-Recovery per signiertem Einmal-Link (`/reset-password?userId=...&secret=...`).

---

## 4. Datenbankstrukturen (Live-Schema)

Die Appwrite-Instanz betreibt **3 Datenbanken** mit **21 Tabellen** auf Basis von Appwrite **TablesDB**. Alle Tabellen nutzen **`rowSecurity: true`** (zeilenbasierte Berechtigungen pro Benutzer / Flugschul-Team `team:<flightSchoolId>`).

### 4.1 ER-Übersicht

```mermaid
erDiagram
    USERS ||--o{ MEMBERSHIPS : "hat"
    FLIGHT_SCHOOLS ||--o{ MEMBERSHIPS : "hat"
    FLIGHT_SCHOOLS ||--o{ TEAM_ROLES : "definiert"
    FLIGHT_SCHOOLS ||--o{ QUALIFICATIONS : "definiert"
    USERS ||--o{ QUALIFICATION_DOCUMENTS : "lädt hoch"
    QUALIFICATION_DOCUMENTS ||--o{ QUALIFICATION_APPROVALS : "wird geprüft"
    FLIGHT_SCHOOLS ||--o{ PLANNING_PERIODS : "plant"
    FLIGHT_SCHOOLS ||--o{ EVENTS : "veranstaltet"
    EVENTS ||--o{ TEAM_ASSIGNMENTS_EVENTS : "besetzt"
    FLIGHT_SCHOOLS ||--o{ AVAILABILITY_SUBMISSIONS : "sammelt"
    FLIGHT_SCHOOLS ||--o{ ROLE_DOCUMENTS : "verwaltet"
    EVENTS ||--o{ CHECKLIST_COMPLETIONS : "dokumentiert"
    EVENTS ||--o{ EVENT_TIMESHEETS : "erfasst"
    FLIGHT_SCHOOLS ||--o{ TANDEM_DUTIES : "plant"
    FLIGHT_SCHOOLS ||--o{ TANDEM_DEMANDS : "fordert an"
    FLIGHT_SCHOOLS ||--o{ EVENT_TEMPLATES : "speichert"
    FLIGHT_SCHOOLS ||--o{ AUDIT_LOGS : "protokolliert"
```

---

### 4.2 Datenbank `core_db` (*Tragegurt Core* – 9 Tabellen)

Wird gemeinsam von **Season Planner** und **Inventar-Manager** genutzt.

#### 1. `users` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `auth_id` | `varchar(255)` | Nein | Appwrite Auth User-ID (`idx_auth_id`) |
| `name` | `varchar(255)` | Nein | Vollständiger Anzeigename |
| `email` | `varchar(255)` | Nein | Konto-E-Mail |
| `phone` | `varchar(50)` | Nein | Telefonnummer |
| `memberships` | `relationship` | Nein | `manyToOne` ↔ `memberships` (child, twoWay) |
| `ics_token` | `varchar(128)` | Nein | Geheimes Token für persönliches ICS-Abo |
| `avatar_url` | `varchar(1000)` | Nein | DSGVO-konforme URL auf eigenen Bucket `user_avatars` |
| `avatar_file_id` | `varchar(255)` | Nein | Datei-ID in `user_avatars` |
| `emergency_contact_name` | `varchar(255)` | Nein | Notfallkontakt Name |
| `emergency_contact_relation` | `varchar(120)` | Nein | Beziehung (z. B. Partner/in) |
| `emergency_contact_phone` | `varchar(60)` | Nein | Notfallkontakt Telefon |
| `birth_date` | `varchar(32)` | Nein | Geburtsdatum (ÖAeC / Personaldaten) |
| `address` | `varchar(255)` | Nein | Anschrift |
| `license_number` | `varchar(128)` | Nein | Flugschein-/Lizenznummer |
| `license_ratings` | `varchar(255)` | Nein | Berechtigungen (z. B. SoPi, Tandem, Fluglehrer) |
| `employment_type` | `varchar(64)` | Nein | Beschäftigungsart |
| `active_since` | `varchar(32)` | Nein | Tätig seit |

- **Indizes:** `idx_auth_id` (`auth_id`)

#### 2. `flight_schools` (Row-Security: `true`, Table-Perms: `read("users")`, `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `display_name` | `varchar(255)` | **Ja** | Name der Flugschule |
| `display_short_name` | `varchar(50)` | Nein | Kurzname / Kürzel |
| `database_id` | `varchar(255)` | Nein | Default: `season_planner_db` |
| `events_id` | `varchar(255)` | Nein | Default: `events` |
| `team_assigments_events_id` | `varchar(255)` | Nein | Default: `team_assignments_events` *(historische Schreibweise)* |
| `audit_logs_id` | `varchar(255)` | Nein | Default: `audit_logs` |
| `admin_users` | `varchar(255)[]` | Nein | Liste der Admin-User-IDs (`auth_id`) |
| `logo_link` | `varchar(1000)` | Nein | URL zum Flugschul-Logo |
| `logo_id` | `varchar(255)` | Nein | Datei-ID in `flight_school_logos` |
| `inventoryEnabled` | `boolean` | Nein | Default: `true` |
| `seasonPlannerEnabled` | `boolean` | Nein | Default: `true` |
| `memberships` | `relationship` | Nein | `manyToOne` ↔ `memberships` (child, twoWay) |
| `subscription_status` | `varchar(30)` | Nein | Default: `pending` (`active` entsperrt Schreibaktionen) |
| `ics_token` | `varchar(128)` | Nein | Token für Schul-ICS-Feed |
| `tandem_enabled` | `boolean` | Nein | Default: `true` |
| `timesheet_enabled` | `boolean` | Nein | Default: `true` |
| `timesheet_qualification_ids` | `varchar(64)[]` | Nein | Qualifikationen, die Stundenzettel erfordern |
| `audit_exports_enabled` | `boolean` | Nein | Default: `true` |
| `audit_profile_json` | `text` | Nein | JSON-Konfiguration für ÖAeC-Audit-Kopfdaten |

#### 3. `memberships` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `status` | `varchar(50)` | Nein | Default: `active` (`requested`, `active`, `invited`, …) |
| `roles` | `varchar(100)[]` | Nein | Zugewiesene Arbeitsrollen des Mitglieds |
| `users` | `relationship` | Nein | `manyToOne` → `users` (parent, twoWay) |
| `flightSchools` | `relationship` | Nein | `manyToOne` → `flight_schools` (parent, twoWay) |
| `qualifications` | `varchar(255)[]` | Nein | Bestätigte Qualifikations-IDs |
| `requested_qualifications` | `varchar(255)[]` | Nein | Vom Mitglied angefragte Qualifikations-IDs |
| `team_tier` | `string(24)` | Nein | `core` (Stammteam), `extended` (Erw. Team), `tandem_only` (Nur Tandem) |

#### 4. `team_roles` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `flight_school_id` | `varchar(255)` | **Ja** | Mandanten-ID (`idx_flight_school_id`) |
| `name` | `varchar(100)` | **Ja** | Rollenname (z. B. `Fluglehrer`, `Startplatz`) |
| `is_default` | `boolean` | Nein | Default: `false` |
| `required_documents` | `varchar(120)[]` | Nein | Legacy-Pflichtdokumenttypen |
| `checklist_id` | `varchar(255)` | Nein | Verknüpfte Checklisten-ID (`role_documents`) |
| `instruction_ids` | `varchar(255)[]` | Nein | Verknüpfte Arbeitsanweisungs-IDs (`role_documents`) |
| `required_qualification_ids` | `varchar(255)[]` | Nein | Pflicht-Qualifikationen dieser Rolle |
| `require_all_qualifications` | `boolean` | Nein | Default: `true` (`true` = UND, `false` = ODER) |

- **Indizes:** `idx_flight_school_id` (`flight_school_id`)

#### 5. `qualifications` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `flight_school_id` | `varchar(255)` | **Ja** | Mandanten-ID (`idx_flight_school_id`) |
| `name` | `varchar(100)` | **Ja** | Bezeichnung (z. B. `Fluglehrer-Lizenz`, `Erste Hilfe`) |
| `is_default` | `boolean` | Nein | Default: `false` |
| `required_documents` | `varchar(120)[]` | Nein | Benötigte Nachweistypen |

- **Indizes:** `idx_flight_school_id` (`flight_school_id`)

#### 6. `qualification_documents` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `user_id` | `varchar(255)` | **Ja** | Besitzer (`idx_user_id`) |
| `document_type` | `varchar(120)` | **Ja** | Primärer Nachweistyp |
| `document_types` | `string(255)[]` | Nein | Mehrere abgedeckte Nachweistypen (Multi-Type-Support) |
| `title` | `varchar(255)` | Nein | Dokumenttitel |
| `file_id` | `varchar(255)` | **Ja** | Datei-ID im Bucket `qualification_documents` |
| `file_name` | `varchar(255)` | Nein | Ursprünglicher Dateiname |
| `issued_at` | `datetime` | Nein | Ausstellungsdatum |
| `expires_at` | `datetime` | Nein | Ablaufdatum (löst 30-Tage-Warnungen aus) |

- **Indizes:** `idx_user_id` (`user_id`)

#### 7. `qualification_approvals` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `document_id` | `varchar(255)` | **Ja** | Referenz auf `qualification_documents.$id` |
| `user_id` | `varchar(255)` | **Ja** | Antragsteller (`idx_user_id`) |
| `flight_school_id` | `varchar(255)` | **Ja** | Prüfende Flugschule (`idx_school_status`) |
| `document_type` | `varchar(120)` | **Ja** | Nachweistyp |
| `status` | `varchar(30)` | Nein | Default: `submitted` (`submitted`, `approved`, `rejected`) |
| `reviewed_by` | `varchar(255)` | Nein | Prüfer User-ID |
| `reviewed_at` | `datetime` | Nein | Prüfzeitpunkt |
| `comment` | `varchar(500)` | Nein | Kommentar / Ablehnungsgrund |

- **Indizes:** `idx_school_status` (`flight_school_id`, `status`), `idx_user_id` (`user_id`)

#### 8. `email_change_challenges` (Row-Security: `true`, Table-Perms: `[]` – rein serverseitig)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `user_id` | `varchar(64)` | **Ja** | Anfragender Auth-User (`idx_user_id`) |
| `new_email` | `varchar(320)` | **Ja** | Ziel-E-Mail-Adresse (noch nicht aktiv) |
| `code_hash` | `varchar(128)` | **Ja** | Gesalzener SHA-256-Hash des 6-stelligen Einmal-Codes |
| `salt` | `varchar(64)` | **Ja** | Zufälliger Hex-Salt pro Challenge |
| `expires_at` | `datetime` | **Ja** | Ablaufzeitpunkt (15 Min. TTL, `idx_expires_at`) |
| `attempts` | `integer` | Nein | Fehlversuchs-Zähler (Default `0`, max. `5`) |
| `created_at` | `datetime` | **Ja** | Erstellungszeitpunkt (60s-Cooldown) |

- **Indizes:** `idx_user_id` (`user_id`), `idx_expires_at` (`expires_at`)

#### 9. `app_config` (Row-Security: `true`, Table-Perms: `[]`, Zeile `season_planner`: `read("any")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `android_min_build` / `android_latest_build` | `integer` | Nein | Pflicht- bzw. empfohlene Android-Build-Nummer (`+BUILD` aus `pubspec.yaml`, Default `1`) |
| `android_store_url` | `varchar(512)` | Nein | Play-Store-Fallback-URL (`https://play.google.com/store/apps/details?id=com.tragegurt.seasonplanner`) |
| `ios_min_build` / `ios_latest_build` | `integer` | Nein | Pflicht- bzw. empfohlene iOS-Build-Nummer (Default `1`) |
| `ios_store_url` | `varchar(512)` | Nein | App-Store-URL (`https://apps.apple.com/app/id<APPLE_ID>`) |
| `web_min_build` / `web_latest_build` | `integer` | Nein | Pflicht- bzw. empfohlene Web-Build-Nummer (Default `1`) |
| `update_message` | `varchar(500)` | Nein | Optionaler Hinweistext im Update-Dialog |
| `maintenance_mode` / `maintenance_message` | `boolean` / `varchar(500)` | Nein | Globaler Wartungsmodus-Schalter inkl. Hinweistext |

---

### 4.3 Datenbank `season_planner_db` (*Season Planner* – 11 Tabellen)

#### 1. `events` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `flight_school_id` | `varchar(255)` | Nein | Mandanten-ID (zusammengesetzte Indizes) |
| `identifier` | `varchar(255)` | Nein | Optionale Kennung (z. B. `SHT-2027-01`) |
| `display_name` | `varchar(255)` | **Ja** | Event-Titel |
| `status` | `varchar(50)` | **Ja** | `draft`, `scheduled`, `provisional`, `canceled`, `done` |
| `start_time` | `datetime` | **Ja** | Beginn (ISO-8601) |
| `end_time` | `datetime` | **Ja** | Ende (ISO-8601) |
| `location` | `varchar(255)` | Nein | Veranstaltungsort |
| `notes` | `text` | Nein | Notizen / Beschreibung |
| `team_assignments` | `relationship` | Nein | `manyToOne` ↔ `team_assignments_events` (child, twoWay) |
| `planning_period_id` | `varchar(255)` | Nein | Optionale Referenz auf `planning_periods.$id` |
| `series_id` | `varchar(255)` | Nein | Gemeinsame ID für Serienevents |
| `previous_start_time` | `string(64)` | Nein | Vorherige Startzeit bei Terminverschiebung |
| `previous_end_time` | `string(64)` | Nein | Vorherige Endzeit bei Terminverschiebung |

- **Indizes:** `idx_start_time` (`start_time`), `idx_planning_period_id` (`planning_period_id`), `idx_school_start_time` (`flight_school_id`, `start_time`), `idx_school_end_time` (`flight_school_id`, `end_time`)

#### 2. `team_assignments_events` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `user_id` | `varchar(255)` | Nein | Appwrite User-ID; leer (`""`) bei offenen Stellen & Platzhalter-Namen |
| `name` | `varchar(255)` | Nein | Anzeigename oder Platzhalter-Name (ohne Account); leer bei offenen Stellen |
| `role` | `varchar(100)` | **Ja** | Dynamischer Rollenname oder `Teamevent` |
| `status` | `varchar(50)` | **Ja** | `open`, `accepted_flight_school`, `accepted_user`, `pending_flight_school`, `pending_user`, `denied_user`, `denied_flight_school`, `user_requests_change` |
| `events` | `relationship` | Nein | `manyToOne` → `events` (parent, twoWay) |
| `swap_offered` | `boolean` | Nein | Default: `false` (Platz zum Tausch freigegeben) |
| `swap_requested_by` | `varchar(255)` | Nein | User-ID des Tausch-Interessenten |
| `swap_requested_by_name` | `varchar(255)` | Nein | Name des Tausch-Interessenten |
| `assignment_start` | `datetime` | Nein | Optionaler Teilzeitraum-Beginn innerhalb eines mehrtägigen Events |
| `assignment_end` | `datetime` | Nein | Optionales Teilzeitraum-Ende innerhalb eines mehrtägigen Events |

- **Indizes:** `idx_user_id` (`user_id`), `idx_swap_offered` (`swap_offered`)

#### 3. `planning_periods` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `flight_school_id` | `varchar(255)` | **Ja** | Mandanten-ID (`idx_flight_school_id`) |
| `season_label` | `varchar(100)` | **Ja** | z. B. `Saison 2027` |
| `stage` | `integer` | Nein | **Min: `0`, Max: `3`**, Default: `3` (`0`=Entwurf, `1`=Verfügbarkeit, `2`=Bewerbung, `3`=Produktion) |
| `start_date` | `datetime` | Nein | Gültig ab |
| `end_date` | `datetime` | Nein | Gültig bis |

- **Indizes:** `idx_flight_school_id` (`flight_school_id`)

#### 4. `availability_submissions` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `user_id` | `varchar(255)` | **Ja** | Mitglied (`idx_user_id`) |
| `flight_school_id` | `varchar(255)` | **Ja** | Flugschule (`idx_school_period`) |
| `planning_period_id` | `varchar(255)` | Nein | Optionale Saison-Zuordnung |
| `kind` | `varchar(30)` | Nein | Default: `available` (`available` \| `blackout`) |
| `start_date` | `datetime` | **Ja** | Starttag |
| `end_date` | `datetime` | **Ja** | Endtag |
| `notes` | `varchar(500)` | Nein | Optionale Bemerkung |

- **Indizes:** `idx_school_period` (`flight_school_id`, `planning_period_id`), `idx_user_id` (`user_id`)

#### 5. `role_documents` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `flight_school_id` | `varchar(255)` | **Ja** | Mandanten-ID (`idx_school_type`) |
| `doc_type` | `varchar(30)` | **Ja** | `instruction` (Arbeitsanweisung) oder `checklist` (Checkliste) |
| `title` | `varchar(255)` | **Ja** | Dokumenttitel |
| `content_md` | `text` | **Ja** | Markdown-Inhalt bzw. Checklistenpunkte |
| `asset_file_ids` | `varchar(255)[]` | Nein | Eingebettete Bilder (`instruction_assets`) |
| `version` | `integer` | Nein | Default: `1` |
| `updated_at` | `datetime` | Nein | Letzte Änderung |

- **Indizes:** `idx_school_type` (`flight_school_id`, `doc_type`)

#### 6. `checklist_completions` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `flight_school_id` | `varchar(255)` | **Ja** | Mandanten-ID (`idx_school_status`) |
| `event_id` | `varchar(255)` | **Ja** | Event-ID (`idx_event_id`) |
| `assignment_id` | `varchar(255)` | **Ja** | Zuweisungs-ID (`idx_assignment_id`) |
| `user_id` | `varchar(255)` | **Ja** | Ausführendes Mitglied |
| `role_name` | `varchar(120)` | **Ja** | Rolle zum Zeitpunkt der Durchführung |
| `checklist_id` | `varchar(255)` | **Ja** | Quell-Checkliste |
| `checklist_title` | `varchar(255)` | **Ja** | Snapshot-Titel |
| `checklist_version` | `integer` | Nein | Default: `1` |
| `items_snapshot_json` | `text` | **Ja** | Unveränderlicher JSON-Snapshot aller abgehakten Punkte |
| `total_count` / `checked_count` | `integer` | Nein | Default: `0` |
| `is_complete` | `boolean` | Nein | Default: `false` |
| `status` | `varchar(30)` | Nein | Default: `in_progress` (`in_progress` \| `signed`) |
| `notes` | `text` | Nein | Bemerkungen |
| `signature_file_id` | `varchar(255)` | Nein | Unterschrifts-PNG in `checklist_signatures` |
| `signed_at` / `updated_at` | `datetime` | Nein | Zeitstempel |

- **Indizes:** `idx_assignment_id`, `idx_event_id`, `idx_school_status` (`flight_school_id`, `status`)

#### 7. `event_timesheets` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `flight_school_id` | `varchar(255)` | **Ja** | Mandanten-ID |
| `event_id` | `varchar(255)` | **Ja** | Event-ID (`idx_event_id`) |
| `assignment_id` | `varchar(255)` | **Ja** | Zuweisungs-ID (`idx_assignment_id`) |
| `user_id` | `varchar(255)` | **Ja** | Lehrkraft (`idx_user_id`) |
| `event_name` / `role_name` | `varchar(255/128)` | Nein | Snapshot-Bezeichnungen |
| `event_start` / `event_end` | `datetime` | Nein | Event-Zeitraum (`idx_school_event_start`) |
| `entries_json` | `text` | Nein | Tägliche Zeiteinträge (JSON) |
| `total_minutes` / `active_days` | `integer` | Nein | Summierte Arbeitszeit & Einsatztage (Default: `0`) |
| `status` | `varchar(32)` | Nein | Default: `draft` (`draft` \| `submitted`) |
| `signature_file_id` | `varchar(128)` | Nein | Unterschrifts-PNG in `timesheet_signatures` |
| `submitted_at` / `updated_at` | `datetime` | Nein | Zeitstempel |

- **Indizes:** `idx_assignment_id`, `idx_event_id`, `idx_user_id`, `idx_school_status`, `idx_school_event_start`

#### 8. `event_templates` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `flight_school_id` | `varchar(255)` | **Ja** | Mandanten-ID (`idx_fs`) |
| `template_name` / `display_name` | `varchar(255)` | **Ja** | Vorlagen- & Standard-Eventname |
| `identifier` / `location` / `notes` | `varchar` / `text` | Nein | Standardfelder |
| `status` | `varchar(50)` | Nein | Default: `scheduled` |
| `duration_minutes` | `integer` | **Ja** | Min: `1` |
| `default_start_hour` / `default_start_minute` | `integer` | Nein | Default: `9:00` (`0–23` / `0–59`) |
| `roles` | `varchar(255)[]` | Nein | Liste der anzulegenden offenen Stellen |

#### 9. `tandem_duties` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `flight_school_id` | `varchar(255)` | **Ja** | Mandanten-ID |
| `user_id` | `varchar(255)` | **Ja** | Tandempilot (`idx_user`) |
| `start_date` / `end_date` | `datetime` | **Ja** | Zeitraum (`idx_school_dates`, `idx_school_end_date`) |
| `is_full_day` | `boolean` | Nein | Default: `true` |
| `status` | `varchar(40)` | Nein | Default: `confirmed` (`confirmed`, `requestedByPilot`, `requestedByAdmin`, `cancellationRequested`, `declined`) |
| `notes` | `varchar(500)` | Nein | Notizen |
| `created_by` | `varchar(255)` | Nein | Ersteller-ID |

#### 10. `tandem_demands` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `flight_school_id` | `varchar(255)` | **Ja** | Mandanten-ID (`idx_school`) |
| `start_date` / `end_date` | `datetime` | **Ja** | Bedarfszeitraum |
| `target_pilots` | `integer` | **Ja** | Min: `0`, Max: `100` |
| `weekdays` | `varchar(30)` | Nein | Default: `1,2,3,4,5,6,7` (ISO-Wochentage) |
| `label` | `varchar(120)` | Nein | Bezeichnung (z. B. `Hauptsaison`) |

#### 11. `audit_logs` (Row-Security: `true`, Table-Perms: `create("users")`)
| Spalte | Typ | Pflicht | Details / Default |
|---|---|---|---|
| `flight_school_id` | `varchar(255)` | Nein | Mandanten-ID |
| `user_id` | `varchar(255)` | Nein | Ausführender Nutzer |
| `action` | `varchar(255)` | **Ja** | Aktion (z. B. `Event erstellt`, `Platzhalter-Stellen verknüpft`) |
| `details` | `text` | Nein | Beschreibung |
| `timestamp` | `datetime` | Nein | Zeitpunkt (`idx_school_timestamp`) |

---

### 4.4 Datenbank `inventory_db` (*Inventar Manager* – 3 Tabellen, geteilt)

Vom Season Planner lesend genutzt (u. a. für Wartungs-To-Dos im Benutzer-Dashboard via `InventoryTodoService`):
- **`categories`**: `schoolId`, `name`, `prefix`, `serviceIntervalMonths`, `serviceRequiresDoc`, `iconData` (`idx_schoolId`)
- **`items`**: `schoolId`, `categoryId`, `materialNumber`, `name`, `serialNumber`, `status` (`in_stock`), `assignedTo`, `lastServiceDate`, `nextServiceDate`, `isLocked`, `lockReason` (`idx_schoolId`, `idx_categoryId`)
- **`transactions`**: `schoolId`, `itemId`, `type`, `status`, `initiator`, `captureMethod`, `details`, `date` (`idx_itemId`, `idx_type_status`, `idx_date`)

---

## 5. Storage Buckets & Dateiverwaltung

Alle 7 Storage Buckets laufen mit **`fileSecurity: true`**, **serverseitiger Verschlüsselung (`encryption: true`)** und **Antivirus-Scan (`antivirus: true`)**. Zusätzlich komprimiert die App Bilder und PDFs bereits clientseitig vor dem Upload (`FileOptimizationService`).

| Bucket-ID | Zweck | Max. Dateigröße | Erlaubte Formate | Bucket-Permissions |
|---|---|---|---|---|
| `flight_school_logos` | Flugschul-Logos | **512 KB** (`524288 B`) | `png, jpg, jpeg, webp, svg` | `read("any")`, `create("users")` |
| `user_avatars` | Benutzer-Profilbilder (inkl. DSGVO-Spiegelung von Google-OAuth-Avataren) | **512 KB** (`524288 B`) | `png, jpg, jpeg, webp` | `read("users")`, `create("users")` |
| `checklist_signatures` | Digitale Checklisten-Unterschriften | **1 MB** (`1048576 B`) | `png` | `create("users")` *(fein pro Datei)* |
| `timesheet_signatures` | Digitale Stundenzettel-Unterschriften | **1 MB** (`1048576 B`) | `png` | `create("users")` *(fein pro Datei)* |
| `qualification_documents` | Hochgeladene Lizenzen & Nachweise | **4 MB** (`4194304 B`) | `pdf, jpg, jpeg, png, webp` | `create("users")` *(fein pro Datei)* |
| `instruction_assets` | Bilder innerhalb von Arbeitsanweisungen | **4 MB** (`4194304 B`) | `png, jpg, jpeg, webp, gif, svg` | `read("users")`, `create("users")` |
| `service_proofs` | Prüf-/Wartungsnachweise (Inventar-Manager) | **10 MB** (`10485760 B`) | `pdf, jpg, jpeg, png, webp` | `read("users")`, `create("users")` |

---

## 6. Appwrite Functions (Serverless Backend)

Alle 5 Functions laufen auf **`node-22`** (`entrypoint: src/main.js`, `commands: npm install`) und verwenden ausschließlich **dynamische Appwrite-Ausführungsschlüssel (`req.headers['x-appwrite-key']`)** mit minimalen Scopes – es werden **keine statischen API-Keys** in Umgebungsvariablen gespeichert.

| Function-ID | Auslösung (`execute` / Trigger) | Timeout | Scopes | Aufgaben |
|---|---|---|---|---|
| **`tragegurt_security`** | `users` + Cron `0 4 1 * *` (monatl. 1., 04:00) | 60 s | `users`, `teams`, `databases`, `tables`, `rows`, `files` (read/write), `messages.write`, `targets` (read/write) | Zentrale Sicherheits-, Rechte-, E-Mail-OTP- & DSGVO-Function (Details unten) |
| **`tragegurt_superadmin`** | `users` (nur Label `superadmin`) + Trigger `flight_schools.rows.*.create` | 60 s | `users`, `teams`, `databases`, `tables`, `rows`, `files`, `targets` (read/write), `messages.write` | Plattform-Super-Admin-API (Abos, Module, `app_config`, Nutzer-Support) + E-Mail-Benachrichtigung bei neuer Flugschule |
| **`push_notifier`** | 7 TablesDB-Event-Trigger (`execute: []`) | 30 s | `users.read`, `databases.read`, `tables.read`, `rows.read`, `messages.write` | Hintergrund-Push-Versand über Appwrite Messaging / FCM bei geschlossener App |
| **`ics_feed`** | `any` (HTTP GET über `https://ics.tragegurt.com`) | 15 s | `tables.read`, `rows.read` | Token-geschützte iCalendar-Feeds (`timingSafeEqual`) für Nutzer & Flugschulen |
| **`audit_pdf_merger`** | `users` | 60 s | `files.read` | Zusammenführen von Basis-PDF + Qualifikations-Nachweisen (PDF/PNG/JPG) via `pdf-lib` für ÖAeC-Audit-Mappen |

### Operationen in `tragegurt_security`
1. `syncSchoolTeam` – Synchronisiert Appwrite-Teams (`team:<flightSchoolId>`) mit aktiven `memberships`.
2. `syncDocumentPermissions` – Setzt zeilen-/dateibasierte Lese-/Schreibrechte für Qualifikationsdokumente.
3. `revokeSchoolAccess` – Entzieht Zugriffsrechte beim Austritt/Entfernen aus einer Flugschule.
4. `getTeamPublicProfiles` – Liefert datensparsam Name & Avatar-URL für Teamkollegen (ohne sensible Stammdaten).
5. `adminAction` – Serverseitig autorisierte Admin-Operationen (`updateAdmins`, `approveJoinRequest`, `rejectJoinRequest`, `reviewApproval`, `approveSwap`) inkl. Prüfung auf aktives Abo (`subscription_status == active`).
6. `checkCrossSchoolConflicts` – Datenschutzkonforme Doppelbuchungsprüfung über alle Flugschulen hinweg (ohne fremde Eventnamen offenzulegen).
7. `checkEventCompletion` – Automatischer Abschluss vergangener Events (`status: done`).
8. `requestJoinFlightSchools` – Serverseitige Anlage von Beitrittsanfragen (`status: requested`).
9. `requestEmailChange` / `confirmEmailChange` – 2-stufige E-Mail-Änderung mit serverseitiger Passwortprüfung (falls Passwort gesetzt), 6-stelligem OTP an die neue Adresse (gesalzener SHA-256-Hash, 15 Min. TTL, max. 5 Versuche, 60s-Cooldown), atomarer Umstellung (`users.updateEmail` + `emailVerification=true` + `core_db.users`) und Sicherheits-Hinweis an die bisherige Adresse.
10. `exportMyData` – DSGVO Art. 15/20 Datenexport aller personenbezogenen Daten als strukturiertes JSON.
11. `deleteMyAccount` – DSGVO Art. 17 Kontolöschung (löscht Auth-User, Profil, Avatar, Qualifikationsdokumente, Mitgliedschaften, zukünftige Zuweisungen; bewahrt gesetzlich aufbewahrungspflichtige Stundenzettel & unterschriebene Checklisten archiviert auf).
12. **Cron-Job (`0 4 1 * *`):** Monatliche automatische Bereinigung / Retention-Wartung (inkl. abgelaufener `email_change_challenges`).

### Event-Trigger in `push_notifier`
- `databases.season_planner_db.tables.events.rows.*.update` (Event zugesagt / abgesagt / verschoben; überspringt `draft`)
- `databases.season_planner_db.tables.team_assignments_events.rows.*.create` & `.update` (Anfragen, Bestätigungen, Ablehnungen, Tauschwünsche)
- `databases.season_planner_db.tables.tandem_duties.rows.*.create` & `.update`
- `databases.core_db.tables.memberships.rows.*.create` & `.update`
- **Anti-Spam & Nutzerpräferenzen:** Deterministische `messageId` (HTTP-409-Deduplizierung) sowie Prüfung der im Nutzerkonto gespeicherten `user.prefs.notif_prefs` pro Kategorie.

---

## 7. Authentifizierung, Rollen-, Rechte- & Sicherheitskonzept (DSGVO)

### 7.1 Mandanten-Isolation & Row-Level Security
- Jede Flugschule besitzt ein eigenes Appwrite-Team `team:<flightSchoolId>` (verwaltet durch `tragegurt_security`).
- Tabellen erlauben auf Tabellenebene nur `create("users")`; Lese-, Änderungs- und Löschrechte werden strikt zeilenbasiert (`Role.user(uid)` / `Role.team(flightSchoolId)`) erteilt.
- Privilegierte Admin-Aktionen und schulübergreifende Prüfungen laufen gekapselt über `tragegurt_security` und prüfen serverseitig `flight_schools.admin_users` sowie `subscription_status == active`.

### 7.2 Team-Stufen (`TeamTierEnum`)
| Wert | Bezeichnung | Kalender- & Eventsicht |
|---|---|---|
| `core` | **Stammteam** | Sieht eigene Einsätze, passende offene Stellen und alle übrigen Schul-Events (Stufe 2/3) ausgegraut zur Orientierung (Details/Team nur bei eigener Einteilung). |
| `extended` | **Erweitertes Team** | Sieht eigene verbindliche Einsätze & direkte Anfragen sowie grobe Eventzeiträume ohne Teamdetails. |
| `tandem_only` | **Nur Tandem** | Sieht ausschließlich Tandemdienste sowie explizite eigene Einsätze/direkte Anfragen. |

### 7.3 Planungsstufen (`PlanningStage`) & Event-Status (`EventStatusEnum`)
| Planungsstufe | Wert | Sichtbarkeit & Funktionen |
|---|---|---|
| **Stufe 0 – Entwurf** | `0` | **Nur für Admins sichtbar** (für das Team komplett ausgeblendet, keine To-Dos/Statistiken). Ideal zum groben Planen & Verschieben einer neuen Saison. |
| **Stufe 1 – Verfügbarkeit** | `1` | Team sieht geplante Termine und meldet Verfügbarkeiten/Blackouts (keine Rollen-/Teamdetails). |
| **Stufe 2 – Bewerbung** | `2` | Team sieht passende offene Stellen und kann sich bewerben; Teamliste nur bei eigener Einteilung. |
| **Stufe 3 – Produktion** | `3` | Voller Betrieb inkl. kollegialem Platztausch. |

**Event-Status:** `draft` (Entwurf – nur Admins, ausschließlich offene Stellen), `scheduled` (Geplant), `provisional` (Zugesagt), `canceled` (Abgesagt), `done` (Abgeschlossen).

### 7.4 DSGVO-Maßnahmen
- **Avatar-Spiegelung:** Externe OAuth-Avatare (z. B. Google) werden beim ersten Login einmalig in den eigenen Bucket `user_avatars` gespiegelt (keine Drittanbieter-Requests beim Laden von Teamlisten).
- **Web-Cache-Datenminimierung:** Im Web (`kIsWeb`) werden sensible Stammdaten (Telefon, Anschrift, Geburtsdatum, Notfallkontakt, Lizenznummer) vor dem Speichern in `localStorage` gezielt entfernt (`AuthService.saveCachedUser`).
- **Auskunft, Export & Löschung:** In-App-Export (`exportMyData`), In-App-Kontolöschung (`deleteMyAccount`) sowie öffentliche Lösch-Infoseite (`https://tragegurt.com/konto-loeschen`) für Google Play / App Store Compliance.
- **Passwort-Sicherheit:** Passwortänderung im Profil per `account.updatePassword(password, oldPassword)`; bei vergessenem Passwort signierter Appwrite-Einmal-Recovery-Link (`account.createRecovery` → `/reset-password`).

---

## 8. Fachlogik & Kernmodule der Flutter-App

- **Zuweisungstypen (`TeamMember`):** Saubere Trennung zwischen echtem Account (`hasAccount`), Platzhalter-Name ohne Account (`isGuest`: `user_id == ""` + `name != ""` + `status != open`) und offener Stelle (`isSlot`).
- **Geteilte Zeiträume (`assignment_start` / `assignment_end`):** Mehrtägige Positionen können auf mehrere Personen aufgeteilt werden (z. B. Mo–Mi / Do–So); im Nutzerkalender bleiben nicht zugewiesene Resttage des Events ausgegraut sichtbar.
- **Teamevents (`kTeamEventRoleName = 'Teamevent'`):** Massen-Einladung (`Alle` / `Nur Stammteam` / individuell) als normale Anfrage (`pending_user`), kompakte Summenzeile in der Admin-Jahrestabelle, automatisch aus Stundenzetteln, Arbeitsstatistik und Doppelbuchungssperren ausgenommen.
- **Sommerzeit-sichere Datumsarithmetik (MEZ/MESZ):** Sämtliche Kalender-Raster, Wochentags-Indizes, Jahrestabellen-Offsets und Feiertagsberechnungen nutzen kalendertag-basierte Konstruktoren `DateTime(y, m, d + delta)` bzw. `DateTime.utc(...).difference(...)` statt lokaler `Duration(days: ...)`-Additionen.
- **Feiertage & Schulferien (`HolidayCalendarService`):** 100 % offline-fähige Berechnung für Österreich (Feiertage + Schulferien Tirol/West) und Deutschland (Bayern) für beliebige Jahre.
- **Realtime-Sync & Offline-Resilienz:** `RealtimeService` abonniert Appwrite-Events und lädt selektiv nach (`refreshEventsOnly`, `refreshMembersOnly`, `refreshTandemOnly`, `refreshPlanningOnly`) mit 3-Minuten-Fallback-Polling; `AuthService.isLoggedIn()` wirft Nutzer bei schlechtem Empfang am Startplatz nicht heraus (nur bei explizitem HTTP 401).

---

## 9. Codebase-Struktur

### 9.1 Lokale Workspace-Aufteilung (`Tragegurt/`)
```text
Tragegurt/
├── season_planner/                    # Haupt-App (dieses Repository)
├── inventar_manager/                  # Eigenständiges Git-Repository (App für Material-/Inventarverwaltung)
├── website/                           # Statische Produktwebsite (tragegurt.com, Appwrite Site `tragegurt_web`)
└── super_admin/                       # Eigenständiges Super-Admin-Panel (`admin.tragegurt.com` + Function `tragegurt_superadmin`)
```

### 9.2 Repository-Struktur (`season_planner/`)
```text
season_planner/
├── .github/workflows/
│   ├── build_android.yml              # CI/CD: Android APK & Play-Store AAB
│   └── build_ios.yml                  # CI/CD: iOS IPA & TestFlight Upload
├── appwrite_functions/
│   ├── audit_pdf_merger/              # PDF-Sammelmappe (pdf-lib)
│   ├── ics_feed/                      # iCalendar-Feed (ics.tragegurt.com)
│   ├── push_notifier/                 # Event-getriggerter FCM-Push-Versand
│   └── tragegurt_security/            # AuthZ, Admin-Aktionen, DSGVO, Cron
├── docs/                              # PROJEKTDOKUMENTATION.md & ios_release_setup.md
├── play_store_assets/                 # Store-Icon, Feature Graphic, Store-Texte
├── test/                              # Unit-Tests (`domain_models_test.dart`)
├── lib/
│   ├── main.dart                      # App-Einstieg, /reset-password-Routing, Session-Check
│   ├── core/
│   │   ├── appwrite_config.dart       # Zentrale Endpunkte, DB-, Tabellen-, Bucket- & Function-IDs
│   │   ├── app_router.dart            # Named Routes
│   │   ├── theme.dart                 # Light/Dark/Desktop Themes & Farb-Tokens
│   │   ├── data/
│   │   │   ├── enums/                 # EventStatusEnum, EventUserStatusEnum, EventRoleEnum, TeamTierEnum, ...
│   │   │   └── models/                # Event, TeamMember, PlanningPeriod, Qualification, Tandem, Timesheet, ...
│   │   ├── features/                  # Login, Register (Email OTP), ResetPassword, Onboarding, NotificationSettings
│   │   ├── services/                  # AuthService, NotificationService, PlanningService, QualificationService,
│   │   │                              # SecurityPrivacyService, RealtimeService, TandemService, TimesheetService,
│   │   │                              # AuditExportService, HolidayCalendarService, FileOptimizationService, ...
│   │   └── widgets/                   # EventsCalendar, ChangePasswordDialog, DocumentPreviewDialog,
│   │                                  # EmbeddedPdfView (Web/Native), DesktopAppShell, UxComponents, ...
│   ├── user/
│   │   ├── user_provider.dart         # Zentraler Nutzer-State
│   │   ├── services/                  # DatabaseService, UserBadgeStateService
│   │   └── features/                  # Home, Calendar, Account, Availability,
│   │                                  # Qualifications, Timesheets, News/To-Dos
│   └── fsAdmin/
│       ├── flight_school_provider.dart# Zentraler Flugschul-Admin-State
│       ├── services/                  # FlightSchoolService, FlightSchoolFunctions
│       └── features/                  # AdminHome, Calendar + AdminYearTableView, ManageEvents,
│                                      # ManagePersonal, ManageRoles, ManageQualifications, ManagePlanning,
│                                      # ManageTandem, ManageTimesheets, AuditExports, Statistics, AuditLog,
│                                      # EventUpsertView, AdminEventPreviewSheet, LinkGuestAssignmentsDialog
├── android/                           # Android-Projekt (compileSdk 36, minSdk 23, JDK 17, Adaptive Icons)
├── ios/                               # iOS-Projekt (CocoaPods, FCM/APNs)
├── web/                               # Web-Entry (`index.html`, Service Worker, Icons)
├── README.md                          # Repository-Einstieg & Quickstart
└── pubspec.yaml                       # Versionierung (`version: X.Y.Z+build`) & Abhängigkeiten
```

---

## 10. Build-, CI/CD- & Release-Prozess

### 10.1 Versionierung & Git-Workflow
- **Version:** In `pubspec.yaml` als `MAJOR.MINOR.PATCH+BUILD` (aktuell `1.0.9+10`). Jedes Play-Store-/TestFlight-Upload erfordert einen strikt höheren `+BUILD`-Code.
- **Branches:** Entwicklung auf `inventorymanager`; `main` wird per Fast-Forward synchronisiert.
- **Wichtige lokale Windows/Google-Drive-Regel:** Da das lokale Repository auf `G:\Meine Ablage\...` liegt, niemals `git checkout main` ausführen (Dateisperrkonflikte durch Google Drive). Stattdessen immer ohne Working-Tree-Wechsel synchronisieren:
  ```powershell
  git merge-base --is-ancestor main inventorymanager
  if ($LASTEXITCODE -eq 0) { git branch -f main inventorymanager }
  git tag -a v1.0.7 -m "Release 1.0.7"
  git push origin inventorymanager main v1.0.7
  ```

### 10.2 Web-Build & Deployment (Appwrite Sites)
```powershell
flutter analyze
flutter build web --release --no-pub --no-web-resources-cdn --no-tree-shake-icons
tar -czf season_planner_web.tar.gz -C build\web .
```
Das Archiv `season_planner_web.tar.gz` wird anschließend über die Appwrite Sites API (Site-ID: `season_planner`, `activate: true`) hochgeladen und aktiviert (`https://planner.tragegurt.com`).

### 10.3 Android Release (GitHub Actions – `.github/workflows/build_android.yml`)
- **Auslöser:** Push eines Git-Tags `v*` oder manuell via `workflow_dispatch`.
- **Runner:** `ubuntu-latest`, JDK 17 (Temurin), Flutter `3.44.3` (mit Google Maven Central Mirror gegen HTTP 429).
- **Artefakte (30 Tage gespeichert):** `app-release.apk` (Direktinstallation) & `app-release.aab` (Google Play Console).
- **Erforderliche GitHub Repository Secrets (Android):**
  - `GOOGLE_SERVICES_JSON_BASE64` (Firebase-Konfiguration für FCM)
  - `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`
  - `APPWRITE_FCM_PROVIDER_ID` *(optional, wenn nicht Standard-Provider)*

### 10.4 iOS Release & TestFlight (GitHub Actions – `.github/workflows/build_ios.yml`)
- **Auslöser:** Push eines Git-Tags `v*` oder manuell via `workflow_dispatch`.
- **Runner:** `macos-latest`, Flutter `stable`, CocoaPods (`pod install --repo-update`).
- **Ablauf:** Erstellt temporären Keychain, importiert Distribution-Zertifikat & Provisioning Profile, baut signierte `.ipa` (`com.tragegurt.seasonplanner`) und lädt sie optional direkt über `xcrun altool` zu App Store Connect / TestFlight hoch. Detailanleitung: [docs/ios_release_setup.md](file:///g:/Meine%20Ablage/Projekte/Tragegurt/season_planner/docs/ios_release_setup.md).
- **Erforderliche GitHub Repository Secrets (iOS):**
  - `IOS_DIST_CERT_P12_BASE64`, `IOS_DIST_CERT_PASSWORD`, `IOS_PROVISION_PROFILE_BASE64`
  - `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_API_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY_P8_BASE64`
  - `IOS_GOOGLE_SERVICE_INFO_PLIST_BASE64`

### 10.5 Deployment von Appwrite Functions
Änderungen unter `appwrite_functions/<name>/` werden als `tar.gz` (mit `src/main.js` & `package.json` im Archiv-Root, ohne `node_modules`) über die Appwrite Functions API (oder Appwrite CLI `appwrite push functions`) als neues Deployment hochgeladen und aktiviert.

### 10.6 Zentrale Update-Steuerung & Wartungsmodus (`core_db.app_config`)
Die App prüft beim Start sowie beim Zurückkehren aus dem Hintergrund (max. alle 15 Min.) die Zeile `core_db.app_config/season_planner` (`AppUpdateService` & `AppUpdateGate`):
- **Optionaler Hinweis:** `latest_build` auf die neue `+BUILD`-Nummer setzen → Nutzer mit älterem Build erhalten einmalig einen schließbaren Hinweisdialog.
- **Pflicht-Update (Sperrbildschirm):** `min_build` auf die neue `+BUILD`-Nummer setzen (**erst nachdem der jeweilige Store das Update freigegeben hat!**) → ältere Builds werden blockiert, Android startet Google Play In-App-Update (mit Store-Link-Fallback), iOS öffnet `ios_store_url`, Web lädt per Hard-Reload neu.
- **Wartungsmodus:** `maintenance_mode = true` sperrt die App plattformübergreifend mit `maintenance_message` (Offline-Fail-Safe: ohne Internet keine Fehlsperre).

---

## 11. Backup- & Disaster-Recovery-Konzept

Da Appwrite selbst gehostet wird (`appwrite.tragegurt.com`), trägt der Betreiber die Verantwortung für vollständige, regelmäßige und getestete Backups.

### 11.1 Was zwingend gesichert werden muss (Backup-Inventar)

| Kategorie | Inhalt / Pfad (Appwrite Docker Host) | Kritikalität | Empfohlene Frequenz |
|---|---|---|---|
| **1. Datenbank (MariaDB)** | Alle Appwrite-Systemdaten + `core_db`, `season_planner_db`, `inventory_db`, Auth-User, Teams, Permissions | **Kritisch** | Täglich (nachts) + vor jedem Appwrite-Upgrade |
| **2. Storage-Dateien** | Docker-Volume `appwrite-uploads` (`/storage/uploads`: Lizenzen, Unterschriften, Logos, Avatare, Assets) | **Kritisch** | Täglich (inkrementell via `restic`/`borg`/`rsync`) |
| **3. Appwrite-Konfiguration & Encryption-Key** | `docker-compose.yml` und `.env` – **insbesondere `_APP_OPENSSL_KEY_V1`**! | **Extrem kritisch** | Bei jeder Änderung + sicher offline verwahrt |
| **4. Zertifikate & Functions-Daten** | Docker-Volumes `appwrite-certificates`, `appwrite-functions`, `appwrite-sites` | Hoch | Wöchentlich (Code ist zusätzlich in Git) |
| **5. Signing- & Store-Schlüssel (lokal/Vault)** | Android `upload-keystore.jks` + Passwörter, Apple Distribution `.p12` + `.p8` Key, Firebase `google-services.json` & `GoogleService-Info.plist` | **Extrem kritisch** | Einmalig + bei Rotation im Passwort-Tresor (z. B. Bitwarden/KeePass + Offline-Stick) |

> **⚠️ WICHTIG – `_APP_OPENSSL_KEY_V1`:** Alle Appwrite-Storage-Buckets haben `encryption: true` aktiviert, und auch SMTP-/FCM-Provider-Credentials in MariaDB sind mit `_APP_OPENSSL_KEY_V1` verschlüsselt. **Ohne diesen Schlüssel aus der Appwrite-`.env` sind gesicherte Storage-Dateien und DB-Secrets im Notfall nicht entschlüsselbar!** Dieser Schlüssel muss getrennt vom Backup-Storage sicher verwahrt werden.

### 11.2 Empfohlene 3-2-1-Backup-Strategie
- **3 Kopien** der Daten (Produktivsystem + lokales Server-Backup + externes Offsite-Backup)
- **2 verschiedene Speicherorte/Medien** (z. B. VPS-Platte + Hetzner Storage Box / S3-kompatibler EU-Object-Storage wie Hetzner Object Storage / Backblaze EU)
- **1 Offsite-Kopie verschlüsselt** (z. B. mit `restic` oder `borgbackup` in einem EU-Rechenzentrum – DSGVO-konform!)
- **Aufbewahrung (Retention):** 7 tägliche, 4 wöchentliche, 6 monatliche Stände (und ggf. 1–2 Jahresstände für gesetzliche Nachweispflichten von Stundenzetteln/Checklisten).

### 11.3 Beispiel-Backup-Skript für den Appwrite-Linux-Server

Speicherort z. B. `/opt/backups/backup_appwrite.sh` (Ausführung per Root-Cronjob täglich um `03:00 Uhr`):

```bash
#!/usr/bin/env bash
set -euo pipefail

BACKUP_ROOT="/opt/backups/appwrite"
APPWRITE_DIR="/root/appwrite"          # Pfad zur Appwrite docker-compose.yml & .env
STAMP="$(date +%Y-%m-%d_%H-%M-%S)"
TARGET="${BACKUP_ROOT}/${STAMP}"
RETENTION_DAYS=14

mkdir -p "${TARGET}"

# 1) MariaDB-Kennwort aus Appwrite .env laden
source "${APPWRITE_DIR}/.env"

# 2) Konsistenter SQL-Dump aller Datenbanken (inkl. Appwrite-Metadaten, Auth & TablesDB)
docker exec appwrite-mariadb mariadb-dump \
  --single-transaction \
  --routines \
  --triggers \
  --all-databases \
  -u root -p"${_APP_DB_ROOT_PASS}" \
  | gzip -9 > "${TARGET}/mariadb_all.sql.gz"

# 3) Storage-Uploads (verschlüsselte Bucket-Dateien) sichern
#    Pfad ggf. mit `docker volume inspect appwrite_appwrite-uploads` prüfen
UPLOADS_DIR="$(docker volume inspect --format '{{ .Mountpoint }}' appwrite_appwrite-uploads)"
tar -czf "${TARGET}/storage_uploads.tar.gz" -C "${UPLOADS_DIR}" .

# 4) Konfiguration (docker-compose.yml & .env) sichern – nur root-lesbar!
cp "${APPWRITE_DIR}/docker-compose.yml" "${TARGET}/docker-compose.yml"
cp "${APPWRITE_DIR}/.env" "${TARGET}/env.backup"
chmod 600 "${TARGET}/env.backup"

# 5) Offsite-Synchronisation (Beispiel mit restic auf Hetzner Storage Box / EU-S3)
# restic -r sftp:uXXXXXX@uXXXXXX.your-storagebox.de:/backups/appwrite backup "${TARGET}"
# restic -r sftp:uXXXXXX@uXXXXXX.your-storagebox.de:/backups/appwrite forget --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --prune

# 6) Lokale Alt-Backups aufräumen
find "${BACKUP_ROOT}" -maxdepth 1 -mindepth 1 -type d -mtime +"${RETENTION_DAYS}" -exec rm -rf {} +

echo "[$(date -Is)] Backup erfolgreich abgeschlossen: ${TARGET}"
```

**Cronjob einrichten (`crontab -e`):**
```cron
0 3 * * * /opt/backups/backup_appwrite.sh >> /var/log/appwrite_backup.log 2>&1
```

### 11.4 Disaster-Recovery / Restore-Runbook (Schritt für Schritt)
1. **Neuen Server vorbereiten:** Docker & Docker Compose installieren, `docker-compose.yml` und `.env` (inkl. identischem `_APP_OPENSSL_KEY_V1`) aus dem Backup wiederherstellen.
2. **Container initial starten & App-Container pausieren:**
   ```bash
   cd /root/appwrite
   docker compose up -d mariadb redis
   ```
3. **MariaDB-Dump einspielen:**
   ```bash
   gunzip -c /opt/backups/appwrite/<STAMP>/mariadb_all.sql.gz \
     | docker exec -i appwrite-mariadb mariadb -u root -p"${_APP_DB_ROOT_PASS}"
   ```
4. **Storage-Uploads zurückspielen:**
   ```bash
   UPLOADS_DIR="$(docker volume inspect --format '{{ .Mountpoint }}' appwrite_appwrite-uploads)"
   tar -xzf /opt/backups/appwrite/<STAMP>/storage_uploads.tar.gz -C "${UPLOADS_DIR}"
   ```
5. **Alle Appwrite-Dienste starten & Migration prüfen:**
   ```bash
   docker compose up -d
   docker compose exec appwrite migrate
   ```
6. **Funktionsprüfung (Smoke-Test):**
   - Login auf `https://planner.tragegurt.com`
   - Event + Teamliste + PDF-Vorschau eines Qualifikationsdokuments öffnen (prüft `_APP_OPENSSL_KEY_V1` + Storage!)
   - ICS-Feed unter `https://ics.tragegurt.com` abrufen
   - Test-Benachrichtigung über `push_notifier` prüfen
7. **Restore-Test-Empfehlung:** Mindestens **1× pro Halbjahr** das Backup probeweise auf einer Test-VM wiederherstellen, um die Integrität von Dump & Encryption-Key real zu verifizieren.

---

## 12. Monitoring, Wartung & bekannte Betriebsregeln

- **Appwrite-Logs & Function-Executions:** In der Appwrite-Konsole unter *Functions → Executions* regelmäßig Fehlerraten und Laufzeiten von `tragegurt_security`, `push_notifier` und `ics_feed` prüfen.
- **Zertifikate & Domains:** Appwrite verwaltet Let's-Encrypt-Zertifikate automatisch; DNS-Einträge (`A`/`AAAA`) für `appwrite.`, `planner.`, `ics.`, `inventar.` und `tragegurt.com` aktuell halten.
- **Play Store / App Store Updates:**
  - Android: `version: X.Y.Z+N` in `pubspec.yaml` hochzählen → Tag `vX.Y.Z` pushen → `app-release.aab` aus GitHub Actions in der Google Play Console hochladen.
  - iOS: Derselbe Tag `vX.Y.Z` triggert `build_ios.yml` und lädt automatisch nach TestFlight hoch (bei GitHub-macOS-Kapazitätsengpässen einfach *Re-run all jobs* klicken).
- **Windows-Entwicklerrechner (Smart App Control):** Web-Builds lokal immer mit `--no-tree-shake-icons` bauen (`flutter build web --release --no-pub --no-web-resources-cdn --no-tree-shake-icons`).
- **Weiterführende Dokumente im Repository:**
  - [docs/ios_release_setup.md](file:///g:/Meine%20Ablage/Projekte/Tragegurt/season_planner/docs/ios_release_setup.md) – iOS-Zertifikate, GitHub Secrets & TestFlight-Setup
  - [docs/code-review-sicherheit-stabilitaet-appwrite.md](file:///g:/Meine%20Ablage/Projekte/Tragegurt/season_planner/docs/code-review-sicherheit-stabilitaet-appwrite.md) – Sicherheits- & Appwrite-Architekturbewertung
  - [docs/ux-verbesserungen-season-planner.md](file:///g:/Meine%20Ablage/Projekte/Tragegurt/season_planner/docs/ux-verbesserungen-season-planner.md) – UX-Konzept & Verbesserungs-Historie
  - [play_store_assets/03_store_texte_und_eintraege.md](file:///g:/Meine%20Ablage/Projekte/Tragegurt/season_planner/play_store_assets/03_store_texte_und_eintraege.md) – Store-Listing-Texte
