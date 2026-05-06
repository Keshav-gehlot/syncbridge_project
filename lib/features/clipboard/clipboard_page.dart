import 'package:flutter/material.dart';

class ClipboardPage extends StatelessWidget {
  const ClipboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Clipboard')),
      body: const Center(child: Text('Clipboard feature scaffold')),
    );
  }
}
