import 'package:flutter/material.dart';
import 'package:season_planner/core/data/models/event_model.dart';
import 'package:season_planner/core/data/models/role_document_model.dart';
import 'package:season_planner/core/services/role_document_service.dart';
import 'package:season_planner/core/widgets/checklist_runner_view.dart';
import 'package:season_planner/core/widgets/markdown_document_view.dart';

/// Zentrale Navigation für interne Dokumentverweise (`doc://<dokumentId>`)
/// aus Checklisten und Arbeitsanweisungen.
class RoleDocumentNavigator {
  static const int maxNavigationDepth = 8;

  /// Öffnet das referenzierte Dokument (Arbeitsanweisung oder Checkliste).
  /// Gibt `true` zurück, wenn eine interaktive Unter-Checkliste geöffnet wurde
  /// (damit die aufrufende Ansicht danach den Fortschritt neu laden kann).
  static Future<bool> openReferencedDocument({
    required BuildContext context,
    required String documentId,
    String? fallbackTitle,
    Map<String, RoleDocument>? preloadedDocs,
    Event? event,
    String? userId,
    String? parentAssignmentId,
    bool parentIsSigned = false,
    int navigationDepth = 0,
  }) async {
    final trimmedId = documentId.trim();
    if (trimmedId.isEmpty) return false;

    if (navigationDepth >= maxNavigationDepth) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text(
            'Maximale Verschachtelungstiefe erreicht. Bitte gehe einen Schritt zurück.',
          ),
        ),
      );
      return false;
    }

    final service = RoleDocumentService();
    RoleDocument? doc = preloadedDocs?[trimmedId];

    if (doc == null) {
      doc = await service.getDocumentById(trimmedId);
      if (!context.mounted) return false;
      if (doc != null && preloadedDocs != null) {
        preloadedDocs[doc.id] = doc;
      }
    }

    if (doc == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'Das verlinkte Dokument „${fallbackTitle ?? trimmedId}“ wurde nicht gefunden oder gelöscht.',
          ),
        ),
      );
      return false;
    }

    if (doc.docType == RoleDocumentType.instruction) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MarkdownDocumentView(
            document: doc!,
            event: event,
            userId: userId,
            parentAssignmentId: parentAssignmentId,
            parentIsSigned: parentIsSigned,
            preloadedDocs: preloadedDocs,
            navigationDepth: navigationDepth + 1,
          ),
        ),
      );
      // Auch aus einer Arbeitsanweisung heraus könnte eine Unter-Checkliste geöffnet worden sein
      return event != null && parentAssignmentId != null;
    }

    // Ziel ist eine Checkliste:
    if (event != null &&
        userId != null &&
        userId.trim().isNotEmpty &&
        parentAssignmentId != null &&
        parentAssignmentId.trim().isNotEmpty) {
      final subCompletion = await service.getSubChecklistCompletion(
        parentAssignmentId: parentAssignmentId,
        checklistId: doc.id,
      );
      if (!context.mounted) return false;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChecklistRunnerView.subChecklist(
            event: event,
            userId: userId,
            parentAssignmentId: parentAssignmentId,
            checklist: doc!,
            initialCompletion: subCompletion,
            readOnly: parentIsSigned,
            preloadedDocs: preloadedDocs,
            navigationDepth: navigationDepth + 1,
          ),
        ),
      );
      return true;
    }

    // Außerhalb eines Event-Kontexts (z. B. Admin-Vorschau oder freie Arbeitsanweisung):
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChecklistRunnerView.preview(
          checklist: doc!,
          preloadedDocs: preloadedDocs,
          navigationDepth: navigationDepth + 1,
        ),
      ),
    );
    return false;
  }
}
