import 'package:flutter/material.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildNotificationGroup(
            context,
            'Today',
            [
              _NotificationItem(
                icon: Icons.content_copy_rounded,
                color: Colors.blue,
                title: 'Clipboard Synced',
                subtitle: 'Copied from Desktop: "https://github.com/..."',
                time: '12:45 PM',
              ),
              _NotificationItem(
                icon: Icons.file_download_done_rounded,
                color: Colors.green,
                title: 'File Received',
                subtitle: 'Presentation.pdf (4.2 MB) saved to Downloads',
                time: '10:20 AM',
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildNotificationGroup(
            context,
            'Yesterday',
            [
              _NotificationItem(
                icon: Icons.devices_rounded,
                color: Colors.purple,
                title: 'New Device Paired',
                subtitle: 'Windows-Work-Desktop connected successfully',
                time: '4:15 PM',
              ),
              _NotificationItem(
                icon: Icons.error_outline_rounded,
                color: Colors.orange,
                title: 'Sync Interrupted',
                subtitle: 'Connection lost with OnePlus 12',
                time: '9:00 AM',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationGroup(BuildContext context, String title, List<Widget> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
          ),
        ),
        ...items,
      ],
    );
  }
}

class _NotificationItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String time;

  const _NotificationItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.time,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.1),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: Text(time, style: theme.textTheme.bodySmall),
        isThreeLine: true,
      ),
    );
  }
}
