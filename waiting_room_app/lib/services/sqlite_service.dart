import 'package:flutter/foundation.dart';
import '../models/client.dart';
import '../models/waiting_room.dart';

// Implémentation en mémoire pour le web
class SQLiteService {
  bool get isWeb => true;
  
  // Stockage en mémoire
  final List<WaitingRoom> _waitingRooms = [];
  final List<Client> _clients = [];
  
  // Méthodes pour les salles d'attente
  Future<List<WaitingRoom>> getWaitingRooms() async {
    return List.from(_waitingRooms);
  }
  
  Future<void> insertWaitingRoom(WaitingRoom room) async {
    if (!_waitingRooms.any((r) => r.id == room.id)) {
      _waitingRooms.add(room);
    }
  }
  
  Future<void> updateWaitingRoom(WaitingRoom room) async {
    final index = _waitingRooms.indexWhere((r) => r.id == room.id);
    if (index != -1) {
      _waitingRooms[index] = room;
    }
  }
  
  Future<void> deleteWaitingRoom(String id) async {
    _waitingRooms.removeWhere((r) => r.id == id);
  }
  
  Future<WaitingRoom?> getWaitingRoomById(String id) async {
    try {
      return _waitingRooms.firstWhere((r) => r.id == id);
    } catch (e) {
      return null;
    }
  }
  
  // Méthodes pour les clients
  Future<List<Client>> getClients() async {
    return List.from(_clients);
  }
  
  Future<void> insertClient(Client client) async {
    if (!_clients.any((c) => c.id == client.id)) {
      _clients.add(client);
    }
  }
  
  Future<void> updateClient(Client client) async {
    final index = _clients.indexWhere((c) => c.id == client.id);
    if (index != -1) {
      _clients[index] = client;
    }
  }
  
  Future<void> deleteClient(String id) async {
    _clients.removeWhere((c) => c.id == id);
  }
  
  Future<void> deleteAllClients() async {
    _clients.clear();
  }
  
  Future<Client?> getClientById(String id) async {
    try {
      return _clients.firstWhere((c) => c.id == id);
    } catch (e) {
      return null;
    }
  }
  
  // Méthodes utilitaires
  Future<void> close() async {}
  
  Future<int> getClientCount() async => _clients.length;
  
  Future<int> getWaitingRoomCount() async => _waitingRooms.length;
  
  Future<void> clearAllData() async {
    _waitingRooms.clear();
    _clients.clear();
  }
}
