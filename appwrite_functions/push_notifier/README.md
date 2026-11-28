# Appwrite Function: `push_notifier`

Sendet echte Hintergrund-Push-Benachrichtigungen über **Appwrite Messaging** (FCM für Android/iOS/Web), sobald sich relevante Datensätze in der Datenbank ändern – und berücksichtigt dabei automatisch die in der App gesetzten Benachrichtigungs-Einstellungen (`account.prefs.notif_prefs`).

## Funktionsweise & Anti-Spam-Deduplizierung

- Verwendet Appwrite 2.x dynamische API-Keys (`req.headers['x-appwrite-key']`) mit minimalen Function-Scopes (`users.read`, `databases.read`, `tables.read`, `rows.read`, `messages.write`).
- Nutzt deterministische `messageId`s (z. B. `evprov_<eventId>`, `evcanc_<eventId>`, `asreq_<assignId>_<userId>`), sodass nachträgliche Edits (z. B. Notizen an einem bereits zugesagten Event) per HTTP `409` sauber dedupliziert werden.

## Abonnierte Datenbank-Events

- `databases.season_planner_db.tables.events.rows.*.update` (Event zugesagt / abgesagt / verschoben)
- `databases.season_planner_db.tables.team_assignments_events.rows.*.create`
- `databases.season_planner_db.tables.team_assignments_events.rows.*.update`
- `databases.season_planner_db.tables.tandem_duties.rows.*.create`
- `databases.season_planner_db.tables.tandem_duties.rows.*.update`
- `databases.core_db.tables.memberships.rows.*.create`
- `databases.core_db.tables.memberships.rows.*.update`
