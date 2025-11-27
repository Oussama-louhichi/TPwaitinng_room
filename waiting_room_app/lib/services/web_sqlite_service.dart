import '../models/client.dart';
import '../models/waiting_room.dart';

class SQLiteService {
  bool get isWeb => true;
  
  // Méthodes factices pour le web
  Future<List<WaitingRoom>> getWaitingRooms() async => [];
  Future<void> insertWaitingRoom(WaitingRoom room) async {}
  Future<void> updateWaitingRoom(WaitingRoom room) async {}
  Future<void> deleteWaitingRoom(String id) async {}
  
  Future<List<Client>> getClients() async => [];
  Future<void> insertClient(Client client) async {}
  Future<void> updateClient(Client client) async {}
  Future<void> deleteClient(String id) async {}
  Future<void> deleteAllClients() async {}
  Future<void> close() async {}
  Future<int> getClientCount() async => 0;
  Future<int> getWaitingRoomCount() async => 0;
  Future<void> clearDatabase() async {}
  
  Future<WaitingRoom?> getWaitingRoomById(String id) async {
    return null; // Retourne null car c'est une implémentation factice pour le web
  }
}