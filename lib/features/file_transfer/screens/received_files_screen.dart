import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ReceivedFilesScreen extends StatefulWidget {
  const ReceivedFilesScreen({super.key});

  @override
  State<ReceivedFilesScreen> createState() => _ReceivedFilesScreenState();
}

class _ReceivedFilesScreenState extends State<ReceivedFilesScreen> {
  List<FileSystemEntity> _files = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _refreshFiles();
  }

  Future<void> _refreshFiles() async {
    setState(() => _isLoading = true);
    
    try {
      String? path;
      if (Platform.isAndroid) {
        final externalDir = await getExternalStorageDirectory();
        if (externalDir != null) {
          path = p.join(externalDir.path, 'SyncBridge');
        } else {
          path = '/storage/emulated/0/Download/SyncBridge';
        }
      } else {
        path = (await getDownloadsDirectory())?.path;
      }

      if (path != null) {
        final dir = Directory(path);
        if (await dir.exists()) {
          final list = dir.listSync().whereType<File>().toList();
          list.sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
          setState(() => _files = list);
        }
      }
    } catch (e) {
      debugPrint('Error listing files: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _openFile(String path) {
    OpenFile.open(path);
  }

  void _showFileActions(File file) {
    
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.open_in_new_rounded),
              title: const Text('Open'),
              onTap: () {
                Navigator.pop(context);
                _openFile(file.path);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_rounded),
              title: const Text('Share'),
              onTap: () {
                // Share implementation (e.g. using share_plus)
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: Colors.red),
              title: const Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () async {
                await file.delete();
                if (!context.mounted) return;
                Navigator.pop(context);
                _refreshFiles();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Received Files'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refreshFiles,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshFiles,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _files.isEmpty
                ? _buildEmptyState(cs, theme)
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _files.length,
                    itemBuilder: (context, index) {
                      final file = _files[index] as File;
                      final stat = file.statSync();
                      final filename = p.basename(file.path);

                      return ListTile(
                        leading: _FileIcon(extension: p.extension(file.path)),
                        title: Text(filename),
                        subtitle: Text(
                          '${_formatBytes(stat.size)} • ${DateFormat('MMM d, HH:mm').format(stat.modified)}',
                        ),
                        onTap: () => _openFile(file.path),
                        onLongPress: () => _showFileActions(file),
                      );
                    },
                  ),
      ),
    );
  }

  Widget _buildEmptyState(ColorScheme cs, ThemeData theme) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.folder_open_rounded, size: 64, color: cs.onSurfaceVariant.withValues(alpha: 0.2)),
          const SizedBox(height: 16),
          Text('No files received yet', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            'Files received from other devices will appear here.',
            style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _FileIcon extends StatelessWidget {
  final String extension;

  const _FileIcon({required this.extension});

  @override
  Widget build(BuildContext context) {
    final ext = extension.toLowerCase();
    IconData iconData = Icons.insert_drive_file_rounded;
    Color color = Colors.grey;

    if (ext == '.pdf') {
      iconData = Icons.picture_as_pdf_rounded;
      color = Colors.red;
    } else if (['.jpg', '.jpeg', '.png', '.gif', '.webp'].contains(ext)) {
      iconData = Icons.image_rounded;
      color = Colors.blue;
    } else if (['.mp4', '.mkv', '.mov'].contains(ext)) {
      iconData = Icons.movie_rounded;
      color = Colors.purple;
    } else if (['.zip', '.rar', '.7z'].contains(ext)) {
      iconData = Icons.archive_rounded;
      color = Colors.orange;
    }

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(iconData, color: color),
    );
  }
}
