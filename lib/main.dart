import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import 'audio_service.dart';
import 'mesh_service.dart';
import 'radar.dart';

void main() => runApp(const WalkieApp());

class WalkieApp extends StatelessWidget {
  const WalkieApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Walkie',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true).copyWith(
          scaffoldBackgroundColor: const Color(0xFF05100B),
          colorScheme: const ColorScheme.dark(primary: Color(0xFF00FF9C)),
        ),
        home: const HomePage(),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final MeshService mesh =
      MeshService('Radio-${Random().nextInt(9000) + 1000}');
  final audio = AudioService();

  String? selectedId; // null => broadcast
  bool transmitting = false;
  bool ready = false;
  String? error;

  @override
  void initState() {
    super.initState();
    mesh.addListener(() => mounted ? setState(() {}) : null);
    _boot();
  }

  Future<void> _boot() async {
    final res = await [
      Permission.microphone,
      Permission.location,
      Permission.bluetoothScan,
      Permission.bluetoothAdvertise,
      Permission.bluetoothConnect,
      Permission.nearbyWifiDevices,
    ].request();

    if (res[Permission.microphone] != PermissionStatus.granted ||
        res[Permission.location] != PermissionStatus.granted) {
      setState(
          () => error = 'Microphone and location permissions are required.');
      return;
    }
    await audio.init();
    mesh.onAudio = audio.play;
    await mesh.start();
    setState(() => ready = true);
  }

  Peer? get selected => selectedId == null ? null : mesh.peers[selectedId];

  Future<void> _startTx() async {
    if (transmitting || mesh.connectedCount == 0) return;
    HapticFeedback.heavyImpact();
    setState(() => transmitting = true);
    final target = selected?.connected == true ? selectedId : null;
    await audio.startTalking((chunk) => mesh.sendAudio(chunk, to: target));
  }

  Future<void> _stopTx() async {
    if (!transmitting) return;
    HapticFeedback.lightImpact();
    setState(() => transmitting = false);
    await audio.stopTalking();
  }

  @override
  void dispose() {
    audio.dispose();
    mesh.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final peers = mesh.peerList;
    final sel = selected;
    final targetLabel = sel == null ? 'EVERYONE' : sel.name.toUpperCase();
    final talkers = peers.where((p) => p.talking).toList();

    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(children: [
              const Icon(Icons.radar, color: Color(0xFF00FF9C)),
              const SizedBox(width: 8),
              Text(mesh.name,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const Spacer(),
              Text('${mesh.connectedCount} linked · ${peers.length} nearby',
                  style: const TextStyle(color: Colors.white60)),
            ]),
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                if (error != null) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(error!),
                    ),
                  );
                }
                if (!ready) {
                  return const Center(child: CircularProgressIndicator());
                }
                return RadarView(
                  peers: peers,
                  selectedId: selectedId,
                  onSelect: (id) => setState(() => selectedId = id),
                );
              },
            ),
          ),
          // incoming audio banner
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 34,
            alignment: Alignment.center,
            child: talkers.isEmpty
                ? const Text(
                    'Tap a dot to target one person · tap again for everyone',
                    style: TextStyle(color: Colors.white38, fontSize: 12))
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.volume_up,
                        color: Colors.orangeAccent, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      '${talkers.first.name} ${talkers.first.talkingToAll ? "(to all)" : "(to you)"}',
                      style: const TextStyle(color: Colors.orangeAccent),
                    ),
                  ]),
          ),
          // push to talk
          Padding(
            padding: const EdgeInsets.only(bottom: 28, top: 6),
            child: Listener(
              onPointerDown: (_) => _startTx(),
              onPointerUp: (_) => _stopTx(),
              onPointerCancel: (_) => _stopTx(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: transmitting ? 168 : 152,
                height: transmitting ? 168 : 152,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: transmitting
                      ? Colors.redAccent
                      : (sel == null
                          ? const Color(0xFF00C27A)
                          : Colors.cyan.shade600),
                  boxShadow: [
                    BoxShadow(
                      color: (transmitting
                              ? Colors.redAccent
                              : const Color(0xFF00FF9C))
                          .withValues(alpha: .45),
                      blurRadius: transmitting ? 40 : 18,
                    )
                  ],
                ),
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(transmitting ? Icons.mic : Icons.mic_none,
                          size: 44, color: Colors.black),
                      const SizedBox(height: 4),
                      Text(transmitting ? 'LIVE' : 'HOLD TO TALK',
                          style: const TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.w800,
                              fontSize: 13)),
                      Text('→ $targetLabel',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.black87, fontSize: 11)),
                    ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
