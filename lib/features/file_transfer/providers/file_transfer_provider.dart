import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/file_transfer_service.dart';

export '../services/file_transfer_service.dart'
    show TransferProgress, TransferStatus, TransferDirection;

/// Streams a map of all active transfers keyed by fileId.
/// UI rebuilds only when a transfer progresses.
final activeTransfersProvider = StreamProvider<Map<String, TransferProgress>>((ref) {
  final service = ref.watch(fileTransferServiceProvider);
  return service.updates.map((_) => service.activeTransfers);
});

/// Derived: list sorted newest-first for display.
final transferListProvider = Provider<List<TransferProgress>>((ref) {
  final map = ref.watch(activeTransfersProvider).valueOrNull ?? {};
  final list = map.values.toList();
  list.sort((a, b) {
    // completed/failed sink to the bottom
    if (a.status == TransferStatus.active && b.status != TransferStatus.active) return -1;
    if (b.status == TransferStatus.active && a.status != TransferStatus.active) return 1;
    return b.filename.compareTo(a.filename);
  });
  return list;
});

/// Derived: is any upload/download currently running?
final hasActiveTransferProvider = Provider<bool>((ref) {
  final map = ref.watch(activeTransfersProvider).valueOrNull ?? {};
  return map.values.any((t) => t.status == TransferStatus.active);
});
