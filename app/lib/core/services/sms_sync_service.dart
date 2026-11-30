import 'package:flutter/foundation.dart';
import 'package:flutter_sms_inbox/flutter_sms_inbox.dart';
import 'package:permission_handler/permission_handler.dart';

import 'api_service.dart';
import 'sms_service.dart';
import 'storage_service.dart';

enum SyncStatus { done, permissionDenied, permissionBlocked, noMessages, nothingParsed, failed }

class SyncOutcome {
  final SyncStatus status;
  final int synced;
  final int skipped;
  final int unrecognised;
  final int found;
  final String? error;

  const SyncOutcome(
    this.status, {
    this.synced = 0,
    this.skipped = 0,
    this.unrecognised = 0,
    this.found = 0,
    this.error,
  });

  /// One-line, user-facing summary.
  String get message => switch (status) {
        SyncStatus.done => 'Done — $synced new, $skipped already synced'
            '${unrecognised > 0 ? ', $unrecognised not recognised' : ''}',
        SyncStatus.permissionDenied => 'SMS permission required',
        SyncStatus.permissionBlocked =>
          'SMS permission is blocked. Enable it in Settings.',
        SyncStatus.noMessages => 'M-Pesa messages sync is up to date',
        SyncStatus.nothingParsed =>
          'Found $found M-Pesa messages but none could be parsed',
        SyncStatus.failed => 'Sync failed: $error',
      };
}

/// Reads M-Pesa SMS from the inbox and uploads them to the backend.
/// Shared by the dashboard sync button, Settings → Sync now, and auto-sync.
class SmsSyncService {
  SmsSyncService._();

  static const _chunkSize = 200;

  /// [interactive] = false never shows a permission dialog (used for
  /// background auto-sync); it silently returns permissionDenied instead.
  static Future<SyncOutcome> sync(ApiService api, {bool interactive = true}) async {
    try {
      var status = await Permission.sms.status;
      if (!status.isGranted && interactive) status = await Permission.sms.request();
      if (status.isPermanentlyDenied) {
        return const SyncOutcome(SyncStatus.permissionBlocked);
      }
      if (!status.isGranted) return const SyncOutcome(SyncStatus.permissionDenied);

      // flutter_sms_inbox caps results at 1000 and doesn't sort them, so an
      // unfiltered query can miss every M-Pesa message. Its address filter
      // runs BEFORE the cap, so query the M-Pesa sender directly.
      final query = SmsQuery();
      var messages = <SmsMessage>[];
      for (final sender in const ['MPESA', 'M-PESA']) {
        messages = await query.querySms(
          kinds: [SmsQueryKind.inbox],
          address: sender,
          count: 1000,
        );
        if (messages.isNotEmpty) break;
      }

      final bodies = messages
          .map((m) => m.body ?? '')
          .where((b) => b.contains('Confirmed') && b.contains('M-PESA'))
          .toList();
      debugPrint('[SMS] ${messages.length} M-Pesa sender messages, '
          '${bodies.length} transaction confirmations');

      if (bodies.isEmpty) return const SyncOutcome(SyncStatus.noMessages);

      final txBatch =
          MpesaSmsParser.parseAll(bodies).map((p) => p.toJson()).toList();
      if (txBatch.isEmpty) {
        return SyncOutcome(SyncStatus.nothingParsed, found: bodies.length);
      }

      // Chunked so a large inbox doesn't hit the 30s receive timeout.
      var synced = 0, skipped = 0;
      for (var i = 0; i < txBatch.length; i += _chunkSize) {
        final end = (i + _chunkSize).clamp(0, txBatch.length);
        final result = await api.syncTransactions(txBatch.sublist(i, end));
        synced += (result['synced'] as num? ?? 0).toInt();
        skipped += (result['skipped'] as num? ?? 0).toInt();
      }

      await StorageService.setLastSynced(DateTime.now());
      return SyncOutcome(
        SyncStatus.done,
        synced: synced,
        skipped: skipped,
        unrecognised: bodies.length - txBatch.length,
        found: bodies.length,
      );
    } catch (e, st) {
      debugPrint('[SMS] Sync failed: $e');
      debugPrint('$st');
      return SyncOutcome(SyncStatus.failed, error: e.toString());
    }
  }
}
