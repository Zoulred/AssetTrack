import 'dart:async';

import 'package:flutter/material.dart';
import '../services/connectivity_service.dart';
import 'offline_connection_screen.dart';

class ConnectivityGate extends StatefulWidget {
  const ConnectivityGate({
    super.key,
    required this.host,
    required this.child,
  });

  final String host;
  final Widget child;

  @override
  State<ConnectivityGate> createState() => _ConnectivityGateState();
}

class _ConnectivityGateState extends State<ConnectivityGate> {
  static const _checkInterval = Duration(seconds: 3);
  bool _connected = true;
  bool _checking = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _checkConnection();
    _timer = Timer.periodic(_checkInterval, (_) => _checkConnection());
  }

  Future<void> _checkConnection() async {
    if (_checking) return;
    setState(() => _checking = true);
    final connected =
        await ConnectivityService.hasConnection(host: widget.host);
    if (!mounted) return;
    setState(() {
      _connected = connected;
      _checking = false;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_connected) return widget.child;
    return OfflineConnectionScreen(
      checking: _checking,
      onRetry: _checkConnection,
    );
  }
}
