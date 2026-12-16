import '../api/api_client.dart';
import '../api/models.dart';
import '../local/local_store.dart';

class UploadReport {
  int accepted = 0;
  int rejected = 0;
  int conflicts = 0;
  bool networkError = false;
  final List<Map<String, dynamic>> results = [];
}

/// Envoi de la file locale par paquets de 50 via POST /sync (§ 11.3 à 11.5).
/// Utilisé au premier plan et par la tâche périodique en arrière-plan (WorkManager / BGTaskScheduler).
class Uploader {
  final ApiClient api;
  final LocalStore store;
  Uploader(this.api, this.store);

  Future<UploadReport> run() async {
    final report = UploadReport();
    while (true) {
      final batch = await store.pending(limit: 50);
      if (batch.isEmpty) break;
      Map<String, dynamic> res;
      try {
        res = Map<String, dynamic>.from(
          await api.post('/sync', {
            'items': [
              for (final i in batch)
                {'id': i.id, 'type': i.type, 'payload': i.payload},
            ],
          }),
        );
      } on ApiException catch (e) {
        for (final i in batch) {
          await store.bumpAttempt(i.id);
        }
        if (e.isNetwork || e.status >= 500 || e.status == 401) {
          report.networkError = true;
          break;
        }
        // Lot refusé en bloc (ex. 422) : on isole les éléments un par un pour ne pas bloquer la file.
        for (final i in batch) {
          await _single(i, report);
        }
        continue;
      }
      for (final r in List<Map<String, dynamic>>.from(
        (res['results'] as List).map((e) => Map<String, dynamic>.from(e)),
      )) {
        await _apply(r, report);
      }
      if (batch.length < 50) break;
    }
    return report;
  }

  Future<void> _single(OutboxItem i, UploadReport report) async {
    try {
      final res = await api.post('/sync', {
        'items': [
          {'id': i.id, 'type': i.type, 'payload': i.payload},
        ],
      });
      await _apply(
        Map<String, dynamic>.from((res['results'] as List).first),
        report,
      );
    } on ApiException catch (e) {
      if (e.isNetwork) {
        report.networkError = true;
        return;
      }
      await store.markFailed(i.id, 'conflict', e.code);
      report.conflicts++;
    }
  }

  Future<void> _apply(Map<String, dynamic> r, UploadReport report) async {
    final id = r['id'] as String;
    final status = r['status'] as String? ?? 'conflict';
    report.results.add(r);
    if (status == 'accepted') {
      await store.acknowledge(id);
      report.accepted++;
    } else if (status == 'rejected_auto' && r['reason'] == 'daily_cap') {
      report.rejected++; // reste en file : sera renvoyé demain
    } else {
      await store.markFailed(id, status, r['reason'] as String?);
      status == 'rejected_auto' ? report.rejected++ : report.conflicts++;
    }
  }
}
