enum TransferStatus {
  queued,
  inProgress,
  paused,
  completed,
  failed,
  cancelled,
}

class TransferProgress {
  const TransferProgress({
    required this.transferId,
    required this.fileName,
    required this.bytesSent,
    required this.totalBytes,
    required this.status,
  });

  final String transferId;
  final String fileName;
  final int bytesSent;
  final int totalBytes;
  final TransferStatus status;

  double get percent => totalBytes == 0 ? 0 : bytesSent / totalBytes;

  factory TransferProgress.fromJson(Map<String, dynamic> json) {
    return TransferProgress(
      transferId: json['transferId'] as String? ?? '',
      fileName: json['fileName'] as String? ?? '',
      bytesSent: json['bytesSent'] as int? ?? 0,
      totalBytes: json['totalBytes'] as int? ?? 0,
      status: TransferStatus.values.firstWhere(
        (value) => value.name == (json['status'] as String? ?? ''),
        orElse: () => TransferStatus.failed,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'transferId': transferId,
      'fileName': fileName,
      'bytesSent': bytesSent,
      'totalBytes': totalBytes,
      'status': status.name,
    };
  }
}
