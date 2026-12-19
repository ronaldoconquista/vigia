import 'dart:io';
import 'package:flutter/material.dart';
import '../../data/app_state.dart';
import '../../data/camera.dart';

class AddCameraPage extends StatefulWidget {
  const AddCameraPage({super.key});
  @override
  State<AddCameraPage> createState() => _AddCameraPageState();
}

class _AddCameraPageState extends State<AddCameraPage> {
  final name = TextEditingController(text: 'Porta da frente');
  final main = TextEditingController();
  final sub = TextEditingController();
  final user = TextEditingController(text: 'admin');
  final pass = TextEditingController();
  List<String> found = [];
  bool scanning = false;

  /// Varre a sub-rede /24 procurando a porta RTSP 554 aberta.
  Future<void> _scan() async {
    setState(() { scanning = true; found = []; });
    final ifs = await NetworkInterface.list(type: InternetAddressType.IPv4);
    String? base;
    for (final i in ifs) {
      for (final a in i.addresses) {
        if (!a.isLoopback) base ??= a.address.substring(0, a.address.lastIndexOf('.'));
      }
    }
    final hits = <String>[];
    if (base != null) {
      await Future.wait([
        for (var n = 1; n < 255; n++)
          () async {
            try {
              final s = await Socket.connect('$base.$n', 554, timeout: const Duration(milliseconds: 500));
              s.destroy();
              hits.add('$base.$n');
            } catch (_) {}
          }()
      ]);
    }
    hits.sort();
    if (mounted) setState(() { found = hits; scanning = false; });
  }

  void _fill(String ip) {
    // Padrão Dahua/Imou: subtype=0 principal, subtype=1 substream.
    main.text = 'rtsp://$ip:554/cam/realmonitor?channel=1&subtype=0';
    sub.text = 'rtsp://$ip:554/cam/realmonitor?channel=1&subtype=1';
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Adicionar câmera')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Nome')),
          TextField(controller: main, decoration: const InputDecoration(labelText: 'URL principal (rtsp:// ou http://…m3u8)')),
          TextField(controller: sub, decoration: const InputDecoration(labelText: 'URL substream (opcional)')),
          TextField(controller: user, decoration: const InputDecoration(labelText: 'Usuário')),
          TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Senha')),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: scanning ? null : _scan,
            icon: scanning
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.wifi_find),
            label: Text(scanning ? 'Escaneando…' : 'Escanear rede local (porta 554)'),
          ),
          for (final ip in found) ListTile(title: Text(ip), subtitle: const Text('RTSP aberto'), onTap: () => _fill(ip)),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              if (main.text.trim().isEmpty) return;
              await appState.addCamera(Camera(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                name: name.text.trim(), mainUrl: main.text.trim(), subUrl: sub.text.trim(),
                user: user.text.trim(), pass: pass.text, location: appState.location,
              ));
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Salvar'),
          ),
        ]),
      );
}
