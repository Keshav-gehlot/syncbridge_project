import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../services/discovery_service.dart';
import '../widgets/pairing_flow_sheet.dart';

/// Screen showing discovered LAN devices
class DiscoveryScreen extends ConsumerWidget {
  const DiscoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devicesAsync = ref.watch(discoveryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Discover Devices'),
        centerTitle: true,
      ),
      body: devicesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text('Error: $error'),
            ],
          ),
        ),
        data: (devices) {
          if (devices.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.devices_other_rounded, size: 64, color: Theme.of(context).colorScheme.outline),
                  const SizedBox(height: 16),
                  Text(
                    'No devices found',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Make sure other devices are on the same network',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  FilledButton.tonalIcon(
                    onPressed: () => context.push('/pairing/qr_scan'),
                    icon: const Icon(Icons.qr_code_2_rounded),
                    label: const Text('Scan QR Code Instead'),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: devices.length,
            itemBuilder: (context, index) {
              final device = devices[index];
              return _DeviceCard(device: device, onConnect: () {
                showModalBottomSheet<void>(
                  context: context,
                  isDismissible: false,
                  enableDrag: false,
                  builder: (context) => PairingFlowSheet(
                    onStartPairing: (pairingService) => pairingService.initiateFromDiscovery(
                      ip: device.ip,
                      port: device.port,
                      remoteDeviceId: device.deviceId,
                      remoteDeviceName: device.deviceName,
                    ),
                    onSuccess: () {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Device paired successfully!'),
                          backgroundColor: Colors.green,
                        ),
                      );
                      context.go('/clipboard'); // or wherever they should go after pairing
                    },
                    onError: (error) {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Pairing failed: $error'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    },
                  ),
                );
              });
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/pairing/qr_scan'),
        icon: const Icon(Icons.qr_code_2),
        label: const Text('Scan QR'),
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  final DiscoveredDevice device;
  final VoidCallback onConnect;

  const _DeviceCard({
    required this.device,
    required this.onConnect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ListTile(
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.important_devices_rounded, color: theme.colorScheme.secondary),
          ),
          title: Text(
            device.deviceName,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                'IP: ${device.ip}:${device.port}',
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              Text(
                'ID: ${device.deviceId.substring(0, 8)}...',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
              ),
            ],
          ),
          trailing: FilledButton.icon(
            onPressed: onConnect,
            icon: const Icon(Icons.power_rounded, size: 18),
            label: const Text('Connect'),
          ),
        ),
      ),
    );
  }
}
