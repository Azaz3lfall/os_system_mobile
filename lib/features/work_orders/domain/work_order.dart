import 'package:isar/isar.dart';

part 'work_order.g.dart';

@collection
class WorkOrder {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late int remoteId;

  late String customerId;
  late String customerName;
  int? technicianId;
  late String address;
  late String status; // 'PENDING', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED'
  late DateTime createdAt;
  
  String? type; // Instalação, Retirada, Manutenção
  String? description;
  String? vehiclePlate;
  String? vehicleModel;
  DateTime? scheduledAt;

  // Campos antigos/legados
  List<String>? equipmentType; 
  String? equipmentModel;
  String? equipmentSerial;
  String? chipNumber;
  List<String>? lockType; 
  String? deviceImei;
  
  // Novos campos estruturados
  String? installationDetails;
  List<EquipmentItem>? equipmentItems;
  List<int>? devicesToRemove;
  bool deleteVehicleIfEmpty = false;
  
  List<ChecklistItem>? checklist;
  
  List<String>? photoPaths;
  String? signaturePath;
  String? vehiclePhotoPath;
  String? localVehiclePhotoPath;
  
  bool isSynced = true;
}

@embedded
class ChecklistItem {
  late String title;
  late bool isDone;
  String? comment;
}

@embedded
class EquipmentItem {
  String? equipmentType;
  int? deviceId;
  String? deviceImei;
  String? equipmentModel;
  String? equipmentSerial;
  String? chipNumber;
  String? lockType;
}

