import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:nearby_connections/nearby_connections.dart';

const _serviceId = 'com.example.walkie';
const _strategy = Strategy.P2P_CLUSTER; // many-to-many mesh

/// Packet header byte.
const _kDirect = 0;
const _kBroadcast = 1;

class Peer {
  final String id; // nearby endpoint id
  final String uid; // our own stable random id (used to break connection ties)
  String name;
  bool connected = false;
  bool talking = false;
  bool talkingToAll = false;
  Timer? _talkTimer;

  Peer(this.id, this.uid, this.name);
}

class MeshService extends ChangeNotifier {
  final String name;
  final String uid = _randomHex(8);
  final Map<String, Peer> peers = {};

  /// Called with raw 16-bit 16kHz mono PCM when audio arrives.
  void Function(Uint8List pcm)? onAudio;

  MeshService(this.name);

  String get _advertisedName => '$name|$uid';
  List<Peer> get peerList => peers.values.toList();
  int get connectedCount => peers.values.where((p) => p.connected).length;

  Future<void> start() async {
    await stop();
    try {
      await Nearby().startAdvertising(
        _advertisedName,
        _strategy,
        serviceId: _serviceId,
        onConnectionInitiated: _onInit,
        onConnectionResult: _onResult,
        onDisconnected: _onDisconnected,
      );
      await Nearby().startDiscovery(
        _advertisedName,
        _strategy,
        serviceId: _serviceId,
        onEndpointFound: _onFound,
        onEndpointLost: (id) {
          peers.remove(id);
          notifyListeners();
        },
      );
    } catch (e) {
      debugPrint('mesh start error: $e');
    }
  }

  Future<void> stop() async {
    await Nearby().stopAdvertising();
    await Nearby().stopDiscovery();
    await Nearby().stopAllEndpoints();
    peers.clear();
    notifyListeners();
  }

  // ---------- discovery / connection ----------

  void _onFound(String id, String endpointName, String serviceId) {
    final parts = endpointName.split('|');
    if (parts.length != 2) return;
    final peer = peers.putIfAbsent(id, () => Peer(id, parts[1], parts[0]));
    notifyListeners();
    _maybeConnect(peer);
  }

  /// Only the device with the smaller uid initiates, so two phones never
  /// request each other at the same moment.
  void _maybeConnect(Peer peer) {
    if (peer.connected || uid.compareTo(peer.uid) >= 0) return;
    Nearby()
        .requestConnection(
      _advertisedName,
      peer.id,
      onConnectionInitiated: _onInit,
      onConnectionResult: _onResult,
      onDisconnected: _onDisconnected,
    )
        .catchError((_) {
      // retry shortly if it fails (already connecting, radio busy, ...)
      Future.delayed(const Duration(seconds: 3), () {
        if (peers.containsKey(peer.id)) _maybeConnect(peer);
      });
      return false;
    });
  }

  void _onInit(String id, ConnectionInfo info) {
    // Auto-accept everyone: an open walkie talkie channel.
    final parts = info.endpointName.split('|');
    peers.putIfAbsent(
        id, () => Peer(id, parts.length > 1 ? parts[1] : id, parts[0]));
    Nearby().acceptConnection(
      id,
      onPayLoadRecieved: _onPayload,
      onPayloadTransferUpdate: (_, __) {},
    );
  }

  void _onResult(String id, Status status) {
    final p = peers[id];
    if (p == null) return;
    p.connected = status == Status.CONNECTED;
    notifyListeners();
    if (!p.connected) {
      Future.delayed(const Duration(seconds: 3), () {
        final q = peers[id];
        if (q != null) _maybeConnect(q);
      });
    }
  }

  void _onDisconnected(String id) {
    final p = peers[id];
    if (p == null) return;
    p.connected = false;
    notifyListeners();
    Future.delayed(const Duration(seconds: 2), () {
      final q = peers[id];
      if (q != null) _maybeConnect(q);
    });
  }

  // ---------- audio ----------

  /// [to] == null -> broadcast to every connected peer.
  void sendAudio(Uint8List pcm, {String? to}) {
    final packet = Uint8List(pcm.length + 1)
      ..[0] = to == null ? _kBroadcast : _kDirect
      ..setRange(1, pcm.length + 1, pcm);
    final targets = to != null
        ? [to]
        : peers.values.where((p) => p.connected).map((p) => p.id);
    for (final id in targets) {
      Nearby().sendBytesPayload(id, packet);
    }
  }

  void _onPayload(String id, Payload payload) {
    if (payload.type != PayloadType.BYTES || payload.bytes == null) return;
    final data = payload.bytes!;
    if (data.length < 2) return;
    final p = peers[id];
    if (p != null) {
      p.talking = true;
      p.talkingToAll = data[0] == _kBroadcast;
      p._talkTimer?.cancel();
      p._talkTimer = Timer(const Duration(milliseconds: 500), () {
        p.talking = false;
        notifyListeners();
      });
      notifyListeners();
    }
    onAudio?.call(Uint8List.sublistView(data, 1));
  }
}

String _randomHex(int n) {
  final r = Random.secure();
  return List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
}
