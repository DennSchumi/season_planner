import { Client, Messaging, Query, TablesDB, Users } from 'node-appwrite';

const SP_DB = process.env.SEASON_PLANNER_DB_ID || 'season_planner_db';
const ASSIGNMENTS_TABLE =
  process.env.TEAM_ASSIGNMENTS_TABLE_ID || 'team_assignments_events';

/**
 * Prüft anhand der in Appwrite `user.prefs.notif_prefs` gespeicherten
 * Einstellungen (identisch zur Flutter-App), ob der Nutzer diese Kategorie
 * aktiviert hat.
 */
function isCategoryAllowed(userPrefs, categoryKey) {
  try {
    const raw = userPrefs?.notif_prefs;
    if (!raw) return true; // Standard: aktiviert
    const parsed = typeof raw === 'string' ? JSON.parse(raw) : raw;
    if (parsed.enabled === false) return false;
    if (parsed[categoryKey] === false) return false;
    return true;
  } catch {
    return true;
  }
}

/**
 * Baut eine deterministische, Appwrite-konforme Message-ID (max. 36 Zeichen,
 * alphanumerisch + Unterstrich), damit derselbe Zustand bei Folge-Edits
 * (z. B. Notizen-Änderung an einem bereits zugesagten Event) keinen doppelten
 * Push auslöst (Appwrite antwortet mit HTTP 409 -> sauber übersprungen).
 */
function makeDedupMessageId(prefix, primaryId, secondaryId = '') {
  const clean = (v) => String(v || '').replace(/[^a-zA-Z0-9]/g, '');
  const p = clean(prefix).slice(0, 6) || 'push';
  const a = clean(primaryId).slice(-20);
  const b = clean(secondaryId).slice(-8);
  return [p, a, b].filter(Boolean).join('_').slice(0, 36);
}

function formatDateShort(iso) {
  if (!iso) return '';
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  const dd = String(d.getDate()).padStart(2, '0');
  const mm = String(d.getMonth() + 1).padStart(2, '0');
  return `${dd}.${mm}.`;
}

function extractMembershipUserId(payload) {
  const direct = String(payload?.user_id || '').trim();
  if (direct) return direct;
  const rel = payload?.users;
  if (rel && typeof rel === 'object') {
    const authId = String(rel.auth_id || '').trim();
    if (authId) return authId;
    const relId = String(rel.$id || '').trim();
    if (relId) return relId;
  }
  return '';
}

async function listAllEventAssignments(tablesDB, eventId) {
  const all = [];
  let cursor = null;
  while (true) {
    const queries = [Query.equal('events', [eventId]), Query.limit(100)];
    if (cursor) queries.push(Query.cursorAfter(cursor));
    const res = await tablesDB.listRows({
      databaseId: SP_DB,
      tableId: ASSIGNMENTS_TABLE,
      queries,
    });
    const rows = res.rows || [];
    all.push(...rows);
    if (rows.length < 100) break;
    cursor = rows[rows.length - 1].$id;
  }
  return all;
}

export default async ({ req, res, log, error }) => {
  const endpoint =
    process.env.APPWRITE_FUNCTION_API_ENDPOINT ||
    process.env.APPWRITE_ENDPOINT ||
    'https://appwrite.tragegurt.com/v1';
  const projectId =
    process.env.APPWRITE_FUNCTION_PROJECT_ID || process.env.APPWRITE_PROJECT_ID;
  const apiKey =
    req.headers?.['x-appwrite-key'] || process.env.APPWRITE_API_KEY || '';

  if (!projectId || !apiKey) {
    error('APPWRITE_FUNCTION_PROJECT_ID oder dynamischer x-appwrite-key fehlt.');
    return res.json({ ok: false, reason: 'missing_env' }, 500);
  }

  const client = new Client()
    .setEndpoint(endpoint)
    .setProject(projectId)
    .setKey(apiKey);

  const users = new Users(client);
  const tablesDB = new TablesDB(client);
  const messaging = new Messaging(client);

  const eventName = String(
    req.headers?.['x-appwrite-event'] ||
      req.headers?.['x-appwrite-trigger-event'] ||
      ''
  );
  const actorUserId = String(req.headers?.['x-appwrite-user-id'] || '').trim();

  let payload = {};
  try {
    payload =
      typeof req.body === 'string' && req.body.trim().length > 0
        ? JSON.parse(req.body)
        : req.body || {};
  } catch {
    payload = {};
  }

  // Liste auszulösender Push-Nachrichten (meist 0 oder 1, bei Events evtl. Status + Verschiebung)
  const notifications = [];

  if (eventName.includes('team_assignments_events')) {
    const assignId = String(payload.$id || '').trim();
    const status = String(payload.status || '');
    const userId = String(payload.user_id || '').trim();
    const role = String(payload.role || 'Einsatz').trim() || 'Einsatz';
    const swapBy = String(payload.swap_requested_by || '').trim();

    if (assignId && userId) {
      if (status === 'pending_user') {
        notifications.push({
          messageId: makeDedupMessageId('asreq', assignId, userId),
          recipients: [userId],
          categoryKey: 'assignmentRequests',
          title: 'Neue Einsatz-Anfrage',
          body: `Du wurdest für die Position „${role}“ angefragt. Bitte bestätige oder lehne ab.`,
        });
      } else if (status === 'accepted_flight_school') {
        notifications.push({
          messageId: makeDedupMessageId('asacc', assignId, userId),
          recipients: [userId],
          categoryKey: 'assignmentRequests',
          title: 'Einsatz bestätigt',
          body: `Deine Zuteilung als „${role}“ wurde bestätigt.`,
        });
      } else if (status === 'denied_flight_school') {
        notifications.push({
          messageId: makeDedupMessageId('asden', assignId, userId),
          recipients: [userId],
          categoryKey: 'assignmentRequests',
          title: 'Rückmeldung zu deiner Bewerbung',
          body: `Deine Bewerbung für „${role}“ wurde nicht berücksichtigt.`,
        });
      }
      if (swapBy) {
        notifications.push({
          messageId: makeDedupMessageId('asswp', assignId, swapBy),
          recipients: [userId],
          categoryKey: 'swapRequests',
          title: 'Neue Tauschanfrage',
          body: `Für deine Position „${role}“ liegt ein Tauschwunsch vor.`,
        });
      }
    }
  } else if (
    (eventName.includes('.events.') || eventName.includes('tables.events')) &&
    eventName.includes('.update')
  ) {
    const status = String(payload.status || '');
    const eventId = String(payload.$id || '').trim();
    const displayName = String(payload.display_name || 'Event').trim() || 'Event';
    const startIso = String(payload.start_time || '');
    const prevStartIso = String(payload.previous_start_time || '').trim();
    const prevEndIso = String(payload.previous_end_time || '').trim();
    const endIso = String(payload.end_time || '');
    const dateStr = formatDateShort(startIso);
    const dateSuffix = dateStr ? ` (${dateStr})` : '';

    const isStatusNotify = status === 'provisional' || status === 'canceled';
    const isRescheduled =
      status !== 'canceled' &&
      status !== 'draft' &&
      Boolean(prevStartIso) &&
      Boolean(prevEndIso) &&
      (prevStartIso !== startIso || prevEndIso !== endIso);

    if (eventId && (isStatusNotify || isRescheduled)) {
      try {
        const rows = await listAllEventAssignments(tablesDB, eventId);
        const relevantStatuses = new Set([
          'accepted_user',
          'accepted_flight_school',
          'user_requests_change',
          'pending_user',
          'pending_flight_school',
        ]);
        const ids = new Set();
        for (const row of rows) {
          const uid = String(row.user_id || '').trim();
          const st = String(row.status || '');
          if (uid && relevantStatuses.has(st)) {
            ids.add(uid);
          }
        }
        const recipients = [...ids];
        if (recipients.length > 0) {
          if (status === 'provisional') {
            notifications.push({
              messageId: makeDedupMessageId('evprov', eventId),
              recipients,
              categoryKey: 'eventStatusChanges',
              title: 'Event zugesagt',
              body: `„${displayName}“${dateSuffix} findet statt und wurde zugesagt.`,
            });
          } else if (status === 'canceled') {
            notifications.push({
              messageId: makeDedupMessageId('evcanc', eventId),
              recipients,
              categoryKey: 'eventStatusChanges',
              title: 'Event abgesagt',
              body: `„${displayName}“${dateSuffix} wurde abgesagt.`,
            });
          }
          if (isRescheduled) {
            notifications.push({
              messageId: makeDedupMessageId('evrsh', eventId, startIso),
              recipients,
              categoryKey: 'eventStatusChanges',
              title: 'Event verschoben',
              body: `„${displayName}“ hat einen neuen Termin${dateSuffix}.`,
            });
          }
        }
      } catch (e) {
        error(`Zuweisungen für Event ${eventId} konnten nicht geladen werden: ${e.message}`);
      }
    }
  } else if (eventName.includes('tandem_duties')) {
    const dutyId = String(payload.$id || '').trim();
    const status = String(payload.status || '');
    const userId = String(payload.user_id || '').trim();
    const dateStr = formatDateShort(payload.start_date);
    const dateSuffix = dateStr ? ` am ${dateStr}` : '';

    if (dutyId && userId) {
      if (status === 'requestedByAdmin') {
        notifications.push({
          messageId: makeDedupMessageId('tdreq', dutyId, userId),
          recipients: [userId],
          categoryKey: 'assignmentRequests',
          title: 'Neue Tandem-Anfrage',
          body: `Tandempilot${dateSuffix} – bitte zusagen oder ablehnen.`,
        });
      } else if (status === 'confirmed' && actorUserId !== userId) {
        notifications.push({
          messageId: makeDedupMessageId('tdcnf', dutyId, userId),
          recipients: [userId],
          categoryKey: 'assignmentRequests',
          title: 'Tandem-Einsatz bestätigt',
          body: `Dein Tandem-Einsatz${dateSuffix} wurde bestätigt.`,
        });
      } else if (status === 'declined' && actorUserId !== userId) {
        notifications.push({
          messageId: makeDedupMessageId('tddec', dutyId, userId),
          recipients: [userId],
          categoryKey: 'assignmentRequests',
          title: 'Tandem-Anfrage abgelehnt',
          body: `Deine Tandem-Anfrage${dateSuffix} wurde nicht bestätigt.`,
        });
      }
    }
  } else if (eventName.includes('memberships')) {
    const membershipId = String(payload.$id || '').trim();
    const status = String(payload.status || '');
    const userId = extractMembershipUserId(payload);
    if (membershipId && status === 'invited' && userId) {
      notifications.push({
        messageId: makeDedupMessageId('mbinv', membershipId, userId),
        recipients: [userId],
        categoryKey: 'flightSchoolInvites',
        title: 'Flugschul-Einladung',
        body: 'Du wurdest in das Team einer Flugschule eingeladen.',
      });
    }
  }

  if (notifications.length === 0) {
    log(`Kein Push erforderlich für Event: ${eventName || '(manuell)'}`);
    return res.json({ ok: true, skipped: true });
  }

  let totalSent = 0;
  let totalDedupSkipped = 0;

  for (const notif of notifications) {
    const allowedUsers = [];
    for (const uid of notif.recipients) {
      try {
        const user = await users.get({ userId: uid });
        if (isCategoryAllowed(user.prefs, notif.categoryKey)) {
          allowedUsers.push(uid);
        }
      } catch (e) {
        error(`Benutzer ${uid} konnte nicht geladen werden: ${e.message}`);
      }
    }

    if (allowedUsers.length === 0) {
      log(`Alle Empfänger haben Kategorie ${notif.categoryKey} deaktiviert.`);
      continue;
    }

    try {
      await messaging.createPush({
        messageId: notif.messageId,
        title: notif.title,
        body: notif.body,
        topics: [],
        users: allowedUsers,
        targets: [],
        data: {
          category: notif.categoryKey,
          event: eventName,
        },
      });
      totalSent += allowedUsers.length;
      log(
        `Push gesendet (${notif.messageId}) an ${allowedUsers.length} Empfänger (${notif.categoryKey}).`
      );
    } catch (e) {
      const code = Number(e?.code || 0);
      const type = String(e?.type || '');
      if (code === 409 || type.includes('already_exists')) {
        totalDedupSkipped++;
        log(`Push ${notif.messageId} wurde bereits zuvor versendet (Dedup).`);
        continue;
      }
      error(`Push-Versand (${notif.messageId}) fehlgeschlagen: ${e.message}`);
    }
  }

  return res.json({
    ok: true,
    sentTo: totalSent,
    dedupSkipped: totalDedupSkipped,
  });
};
