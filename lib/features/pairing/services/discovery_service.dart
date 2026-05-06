import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:multicast_dns/multicast_dns.dart';

class DiscoveredDevice {
  const DiscoveredDevice({
    required this.deviceId,
    required this.deviceName,
    required this.ip,
    required this.port,
    required this.lastSeen,
  });

  final String deviceId;
  final String deviceName;
  final String ip;
  final int port;
  final DateTime lastSeen;

  DiscoveredDevice copyWith({
    String? deviceId,
    String? deviceName,
    String? ip,
    int? port,
    DateTime? lastSeen,
  }) {
    return DiscoveredDevice(
      deviceId: deviceId ?? this.deviceId,
      deviceName: deviceName ?? this.deviceName,
      ip: ip ?? this.ip,
      port: port ?? this.port,
      lastSeen: lastSeen ?? this.lastSeen,
    );
  }

  factory DiscoveredDevice.fromJson(Map<String, dynamic> json) {
    return DiscoveredDevice(
      deviceId: json['deviceId'] as String? ?? '',
      deviceName: json['deviceName'] as String? ?? '',
      ip: json['ip'] as String? ?? '',
      port: json['port'] as int? ?? 0,
      lastSeen: DateTime.tryParse(json['lastSeen'] as String? ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'deviceId': deviceId,
      'deviceName': deviceName,
      'ip': ip,
      'port': port,
      'lastSeen': lastSeen.toIso8601String(),
    };
  }
}

class DiscoveryService {
  DiscoveryService({
    this.discoveryPort = 45678,
    this.servicePort = 8765,
  });

  final int discoveryPort;
  final int servicePort;

  final Map<String, DiscoveredDevice> _devices = <String, DiscoveredDevice>{};
  final StreamController<List<DiscoveredDevice>> _devicesController =
      StreamController<List<DiscoveredDevice>>.broadcast();

  RawDatagramSocket? _socket;
  Timer? _broadcastTimer;
  Timer? _expiryTimer;
  MDnsClient? _mdnsClient;
  final List<StreamSubscription<dynamic>> _mdnsSubscriptions = <StreamSubscription<dynamic>>[];
  bool _started = false;
  bool _stopped = false;
  String? _localDeviceId;
  String? _localDeviceName;
  String? _localIp;

  Stream<List<DiscoveredDevice>> get devices => _devicesController.stream;

  Future<void> start() async {
    if (_started) {
      return;
    }
    _started = true;
    _stopped = false;

    final identity = await _resolveLocalIdentity();
    _localDeviceId = identity.deviceId;
    _localDeviceName = identity.deviceName;
    _localIp = await _resolveLocalIp();

    if (!kIsWeb) {
      try {
        _socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4,
          discoveryPort,
          reuseAddress: true,
          reusePort: true,
        );
        _socket!
          ..broadcastEnabled = true
          ..listen(_handleDatagramEvent);
      } catch (_) {
        // Ignore socket binding errors on web/unsupported platforms
      }
    }

    _emitDevices(); // Emit initial empty state

    _broadcastTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _broadcastBeacon(),
    );

    _expiryTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _pruneExpiredDevices(),
    );

    _broadcastBeacon();
    await _startMdnsFallback();
  }

  Future<void> stop() async {
    _stopped = true;
    _started = false;
    _broadcastTimer?.cancel();
    _expiryTimer?.cancel();
    for (final subscription in _mdnsSubscriptions) {
      await subscription.cancel();
    }
    _mdnsSubscriptions.clear();
    _mdnsClient?.stop();
    _mdnsClient = null;
    _socket?.close();
    _socket = null;
    _devices.clear();
    _emitDevices();
  }

  void _handleDatagramEvent(RawSocketEvent event) {
    if (event != RawSocketEvent.read) {
      return;
    }

    final socket = _socket;
    if (socket == null) {
      return;
    }

    while (true) {
      final datagram = socket.receive();
      if (datagram == null) {
        break;
      }

      _handleBeaconPayload(
        utf8.decode(datagram.data),
        datagram.address.address,
      );
    }
  }

  void _handleBeaconPayload(String payload, String fallbackIp) {
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map) {
        return;
      }

      final map = Map<String, dynamic>.from(decoded);
      if (map['type'] != 'discovery_beacon') {
        return;
      }

      final deviceId = map['device_id'] as String? ?? '';
      if (deviceId.isEmpty || deviceId == _localDeviceId) {
        return;
      }

      final device = DiscoveredDevice(
        deviceId: deviceId,
        deviceName: map['device_name'] as String? ?? 'Unknown Device',
        ip: map['ip'] as String? ?? fallbackIp,
        port: map['port'] as int? ?? servicePort,
        lastSeen: DateTime.now(),
      );
      _upsertDevice(device);
    } catch (_) {
      // Ignore malformed beacon payloads.
    }
  }

  void _broadcastBeacon() {
    final socket = _socket;
    final deviceId = _localDeviceId;
    final deviceName = _localDeviceName;
    final localIp = _localIp;

    if (socket == null || deviceId == null || deviceName == null || localIp == null) {
      return;
    }

    final payload = utf8.encode(
      jsonEncode(<String, dynamic>{
        'type': 'discovery_beacon',
        'device_id': deviceId,
        'device_name': deviceName,
        'ip': localIp,
        'port': servicePort,
      }),
    );

    socket.send(payload, InternetAddress('255.255.255.255'), discoveryPort);
  }

  void _upsertDevice(DiscoveredDevice device) {
    final current = _devices[device.deviceId];
    _devices[device.deviceId] = current == null
        ? device
        : current.copyWith(
            deviceName: device.deviceName,
            ip: device.ip,
            port: device.port,
            lastSeen: device.lastSeen,
          );
    _emitDevices();
  }

  void _pruneExpiredDevices() {
    final threshold = DateTime.now().subtract(const Duration(seconds: 60));
    final before = _devices.length;
    _devices.removeWhere((_, device) => device.lastSeen.isBefore(threshold));
    if (_devices.length != before) {
      _emitDevices();
    }
  }

  void _emitDevices() {
    if (_devicesController.isClosed || _stopped) {
      return;
    }
    final devices = _devices.values.toList(growable: false)
      ..sort((left, right) => left.deviceName.toLowerCase().compareTo(right.deviceName.toLowerCase()));
    _devicesController.add(devices);
  }

  Future<void> _startMdnsFallback() async {
    final client = MDnsClient();
    _mdnsClient = client;
    await client.start();

    const serviceType = '_syncbridge._tcp.local';

    _mdnsSubscriptions.add(
      client
          .lookup<PtrResourceRecord>(ResourceRecordQuery.serverPointer(serviceType))
          .listen((ptr) {
        _discoverMdnsService(client, ptr.domainName);
      }),
    );
  }

  void _discoverMdnsService(MDnsClient client, String serviceInstance) {
    _mdnsSubscriptions.add(
      client
          .lookup<SrvResourceRecord>(ResourceRecordQuery.service(serviceInstance))
          .listen((srv) {
        final deviceName = _extractDeviceName(serviceInstance);
        final candidate = DiscoveredDevice(
          deviceId: serviceInstance,
          deviceName: deviceName,
          ip: srv.target,
          port: srv.port,
          lastSeen: DateTime.now(),
        );
        _upsertDevice(candidate);

        _mdnsSubscriptions.add(
          client
              .lookup<IPAddressResourceRecord>(ResourceRecordQuery.addressIPv4(srv.target))
              .listen((record) {
            _upsertDevice(
              candidate.copyWith(
                ip: record.address.address,
                lastSeen: DateTime.now(),
              ),
            );
          }),
        );

        _mdnsSubscriptions.add(
          client
              .lookup<IPAddressResourceRecord>(ResourceRecordQuery.addressIPv6(srv.target))
              .listen((record) {
            _upsertDevice(
              candidate.copyWith(
                ip: record.address.address,
                lastSeen: DateTime.now(),
              ),
            );
          }),
        );
      }),
    );
  }

  String _extractDeviceName(String serviceInstance) {
    final index = serviceInstance.indexOf('._syncbridge._tcp.local');
    if (index > 0) {
      return serviceInstance.substring(0, index);
    }
    return serviceInstance;
  }

  Future<_LocalDiscoveryIdentity> _resolveLocalIdentity() async {
    final deviceInfo = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        final webBrowserInfo = await deviceInfo.webBrowserInfo;
        return _LocalDiscoveryIdentity(
          deviceId: webBrowserInfo.vendor ?? 'web-id',
          deviceName: webBrowserInfo.browserName.name,
        );
      } else if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        return _LocalDiscoveryIdentity(
          deviceId: androidInfo.id,
          deviceName: androidInfo.model,
        );
      }
    } catch (_) {}

    final fallback = kIsWeb ? 'Web Browser' : InternetAddress.loopbackIPv4.address;
    return _LocalDiscoveryIdentity(
      deviceId: fallback,
      deviceName: fallback,
    );
  }

  Future<String> _resolveLocalIp() async {
    if (kIsWeb) return '127.0.0.1';
    
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
        includeLinkLocal: false,
      );
      for (final networkInterface in interfaces) {
        for (final address in networkInterface.addresses) {
          if (!address.isLoopback && address.type == InternetAddressType.IPv4) {
            return address.address;
          }
        }
      }
    } catch (_) {
      // Fall through to loopback.
    }

    return InternetAddress.loopbackIPv4.address;
  }
}

class _LocalDiscoveryIdentity {
  const _LocalDiscoveryIdentity({
    required this.deviceId,
    required this.deviceName,
  });

  final String deviceId;
  final String deviceName;
}

final discoveryServiceProvider = Provider<DiscoveryService>((ref) {
  final service = DiscoveryService();
  ref.onDispose(service.stop);
  return service;
});

final discoveryProvider = StreamProvider.autoDispose<List<DiscoveredDevice>>((ref) async* {
  final service = ref.watch(discoveryServiceProvider);
  await service.start();
  ref.onDispose(service.stop);
  yield* service.devices;
});
