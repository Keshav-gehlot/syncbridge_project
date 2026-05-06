import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/file_transfer_service.dart';

class FileSendScreen extends ConsumerStatefulWidget {
  const FileSendScreen({super.key});

  @override
  ConsumerState<FileSendScreen> createState() => _FileSendScreenState();
}

class _FileSendScreenState extends ConsumerState<FileSendScreen> {
  final List<PlatformFile> _selectedFiles = [];
  bool _isSending = false;

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withReadStream: true,
    );

    if (result != null) {
      setState(() {
        _selectedFiles.addAll(result.files);
      });
    }
  }

  Future<void> _sendFiles() async {
    if (_selectedFiles.isEmpty) return;

    setState(() => _isSending = true);
    final service = ref.read(fileTransferServiceProvider);

    try {
      for (final file in List<PlatformFile>.from(_selectedFiles)) {
        if (file.path != null) {
          await service.sendFile(file.path!);
          setState(() {
            _selectedFiles.remove(file);
          });
        }
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final service = ref.watch(fileTransferServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Send Files'),
        actions: [
          if (_selectedFiles.isNotEmpty)
            TextButton.icon(
              onPressed: _isSending ? null : _sendFiles,
              icon: const Icon(Icons.send_rounded),
              label: const Text('Send All'),
            ),
        ],
      ),
      body: Column(
        children: [
          if (_selectedFiles.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.file_upload_outlined, size: 64, color: cs.onSurfaceVariant.withValues(alpha: 0.3)),
                    const SizedBox(height: 16),
                    Text('No files selected', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      onPressed: _pickFiles,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Pick Files'),
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _selectedFiles.length,
                itemBuilder: (context, index) {
                  final file = _selectedFiles[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(Icons.insert_drive_file_rounded),
                      title: Text(file.name),
                      subtitle: Text(_formatBytes(file.size)),
                      trailing: IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _isSending ? null : () => setState(() => _selectedFiles.removeAt(index)),
                      ),
                    ),
                  );
                },
              ),
            ),
          
          // Active Transfers
          StreamBuilder<TransferProgress>(
            stream: service.updates,
            builder: (context, snapshot) {
              final active = service.activeTransfers.values
                  .where((t) => t.direction == TransferDirection.outgoing)
                  .toList();
              
              if (active.isEmpty) return const SizedBox.shrink();

              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Active Transfers', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 12),
                    ...active.map((t) => _TransferRow(progress: t)),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      floatingActionButton: _selectedFiles.isNotEmpty && !_isSending
          ? null
          : FloatingActionButton.extended(
              onPressed: _pickFiles,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Files'),
            ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _TransferRow extends StatelessWidget {
  final TransferProgress progress;

  const _TransferRow({required this.progress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isComplete = progress.status == TransferStatus.complete;
    final isFailed = progress.status == TransferStatus.failed;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  progress.filename,
                  style: theme.textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isComplete)
                const Icon(Icons.check_circle_rounded, color: Colors.green, size: 20)
              else if (isFailed)
                const Icon(Icons.error_rounded, color: Colors.red, size: 20)
              else
                Text(
                  '${(progress.speed / 1024 / 1024).toStringAsFixed(1)} MB/s',
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: isComplete ? 1.0 : progress.progress,
              backgroundColor: cs.surfaceContainerLowest,
              color: isComplete ? Colors.green : (isFailed ? Colors.red : cs.primary),
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }
}
