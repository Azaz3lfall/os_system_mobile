import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import 'package:os_system_mobile/core/api/dio_client.dart';
import 'package:os_system_mobile/core/database/isar_provider.dart';
import 'package:os_system_mobile/features/auth/data/auth_repository.dart';
import 'package:os_system_mobile/features/work_orders/domain/device.dart';
import 'package:os_system_mobile/features/work_orders/domain/sms_template.dart';
import 'package:os_system_mobile/features/work_orders/domain/work_order.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

// Top-level function required for compute() — runs in a separate isolate
Uint8List _compressImageBytes(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return bytes;
  return Uint8List.fromList(img.encodeJpg(decoded, quality: 70));
}

class WorkOrderRepository {
  final Dio _dio;
  final Dio _fleetDio;
  final Isar _isar;
  final AuthRepository _authRepository;

  WorkOrderRepository(
    this._dio,
    this._fleetDio,
    this._isar,
    this._authRepository,
  );

  Future<void> fetchAndSyncWorkOrders() async {
    print('DEBUG: fetchAndSyncWorkOrders START');
    final userId = await _authRepository.getUserId();
    print('DEBUG: userId = $userId');
    if (userId == null) return;

    print('DEBUG: Calling _pushLocalChanges()');
    await _pushLocalChanges();

    print('DEBUG: Calling getTraccarCustomers()');
    final customers = await getTraccarCustomers();
    final Map<String, String> customerNames = {
      for (var c in customers) c['id'].toString(): c['name'] as String,
    };

    print('DEBUG: Calling getOsClients()');
    final osClients = await getOsClients();
    for (var c in osClients) {
      final id = c['id']?.toString();
      // Tenta pegar 'name' ou 'razao_social' do cliente
      final name = c['name']?.toString() ?? c['razao_social']?.toString();
      if (id != null && name != null) {
        customerNames[id] = name;
      }
    }

    try {
      print('DEBUG: Fetching /os-api/work-orders for technician_id: $userId');
      final response = await _dio.get(
        '/os-api/work-orders',
        queryParameters: {'technician_id': userId},
      );
      print('DEBUG: API Response Data: ${response.data}');

      print('DEBUG: Response statusCode: ${response.statusCode}');
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        print('DEBUG: Fetched ${data.length} work orders from API');

        await _isar.writeTxn(() async {
          final Set<int> remoteIdsInResponse = {};

          for (var item in data) {
            final remoteId = item['id'] is int
                ? item['id']
                : int.tryParse(item['id']?.toString() ?? '');
            if (remoteId == null) {
              print('DEBUG: Skipping item with missing or invalid id: $item');
              continue;
            }
            final customerId = item['customer_id']?.toString();
            remoteIdsInResponse.add(remoteId);
            print('DEBUG: Processing OS remoteId=$remoteId');

            // Busca se já existe essa OS localmente para não perder dados
            final existing = await _isar.workOrders
                .filter()
                .remoteIdEqualTo(remoteId)
                .findFirst();

            // Tenta obter o nome do cliente da resposta, ou do nosso mapa de clientes, ou do que já existia localmente
            String name =
                item['customer_name'] ??
                (customerId != null ? customerNames[customerId] : null) ??
                existing?.customerName ??
                'Cliente Desconhecido';

            final workOrder = WorkOrder()
              ..id = existing?.id ?? Isar.autoIncrement
              ..remoteId = remoteId
              ..customerId = customerId ?? existing?.customerId ?? ''
              ..customerName = name
              ..technicianId = int.tryParse(userId) ?? existing?.technicianId
              ..address = item['address'] ?? existing?.address ?? 'Sem endereço'
              ..status = item['status'] ?? existing?.status ?? 'PENDING'
              ..createdAt =
                  DateTime.tryParse(item['created_at'] ?? '') ??
                  existing?.createdAt ??
                  DateTime.now()
              ..type = item['type'] ?? existing?.type
              ..description = item['description'] ?? existing?.description
              ..vehiclePlate = item['vehicle_plate'] ?? existing?.vehiclePlate
              ..vehicleModel = item['vehicle_model'] ?? existing?.vehicleModel
              ..scheduledAt = item['scheduled_at'] != null
                  ? DateTime.tryParse(item['scheduled_at'])
                  : existing?.scheduledAt
              ..equipmentType = item['equipment_type'] is String
                  ? (item['equipment_type'] as String)
                        .split(',')
                        .map((e) => e.trim())
                        .toList()
                  : (item['equipment_type'] is List)
                  ? (item['equipment_type'] as List)
                        .map((e) => e.toString())
                        .toList()
                  : existing?.equipmentType
              ..equipmentModel =
                  item['equipment_model'] ?? existing?.equipmentModel
              ..equipmentSerial =
                  item['equipment_serial'] ?? existing?.equipmentSerial
              ..chipNumber = item['chip_number'] ?? existing?.chipNumber
              ..lockType = item['lock_type'] is String
                  ? (item['lock_type'] as String)
                        .split(',')
                        .map((e) => e.trim())
                        .toList()
                  : (item['lock_type'] is List)
                  ? (item['lock_type'] as List)
                        .map((e) => e.toString())
                        .toList()
                  : existing?.lockType
              ..installationDetails =
                  item['installation_details'] ?? existing?.installationDetails
              ..deleteVehicleIfEmpty = item['delete_vehicle_if_empty'] == true
              ..devicesToRemove =
                  (item['devices_to_remove'] as List?)
                      ?.map((e) => e as int)
                      .toList() ??
                  existing?.devicesToRemove
              ..equipmentItems =
                  (item['equipment_items'] as List?)
                      ?.map(
                        (e) => EquipmentItem()
                          ..equipmentType = e['equipment_type'] is List
                              ? (e['equipment_type'] as List).join(',')
                              : e['equipment_type']?.toString()
                          ..deviceId = e['device_id'] is int
                              ? e['device_id']
                              : (e['device_id'] != null
                                    ? int.tryParse(e['device_id'].toString())
                                    : null)
                          ..deviceImei = e['device_imei']?.toString()
                          ..equipmentModel = e['equipment_model']?.toString()
                          ..equipmentSerial = e['equipment_serial']?.toString()
                          ..chipNumber = e['chip_number']?.toString()
                          ..lockType = e['lock_type'] is List
                              ? (e['lock_type'] as List).join(',')
                              : e['lock_type']?.toString(),
                      )
                      .toList() ??
                  existing?.equipmentItems;

            await _isar.workOrders.put(workOrder);
          }

          // Cleanup stale records assigned to this user
          final parsedUserId = int.tryParse(userId);
          final localWorkOrders = await _isar.workOrders.where().findAll();
          print(
            'DEBUG: Running Cleanup. Found ${localWorkOrders.length} local total OS',
          );
          for (var localOs in localWorkOrders) {
            print(
              'DEBUG: Checking local OS ${localOs.remoteId} (tech: ${localOs.technicianId})',
            );
            // Se houver uma OS antiga que não tenha technicianId, atualiza para evitar orphans
            // (assumimos que o primeiro login é o dono inicial na transição de versão)
            if (localOs.technicianId == null && parsedUserId != null) {
              localOs.technicianId = parsedUserId;
              await _isar.workOrders.put(localOs);
              print('DEBUG: Assigned techId to local OS ${localOs.remoteId}');
            }

            // Remover se pertence ao usuário logado, tem um remoteId, e não veio na resposta da API
            if (localOs.technicianId == parsedUserId &&
                !remoteIdsInResponse.contains(localOs.remoteId)) {
              print('DEBUG: Deleting obsolete local OS ${localOs.remoteId}');
              await _isar.workOrders.delete(localOs.id);
            }
          }
        });
      } else {
        print('DEBUG: API returned statusCode != 200');
      }
    } catch (e) {
      print('DEBUG: Exception in fetchAndSyncWorkOrders: $e');
      // Offline ou erro na API - os dados locais serão usados
    }
  }

  Future<void> _pushLocalChanges() async {
    final pending = await _isar.workOrders
        .filter()
        .isSyncedEqualTo(false)
        .findAll();
    for (var os in pending) {
      await syncChecklist(
        os.remoteId,
        os.checklist ?? [],
        installationDetails: os.installationDetails,
        osDetails: os,
      );
    }
  }

  Future<int?> createWorkOrder(WorkOrder os) async {
    try {
      final userId = await _authRepository.getUserId();
      final response = await _dio.post(
        '/os-api/work-orders',
        data: {
          'customer_name': os.customerName,
          'customer_id': os.customerId,
          'technician_id':
              os.technicianId ?? (userId != null ? int.tryParse(userId) : null),
          'address': os.address,
          'type': os.type,
          'description': os.description,
          'vehicle_plate': os.vehiclePlate,
          'vehicle_model': os.vehicleModel,
          'scheduled_at': os.scheduledAt?.toIso8601String(),
          'status': 'PENDING',
        },
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        final remoteId = response.data['id'];
        os.remoteId = remoteId;
        os.status = 'PENDING';
        await _isar.writeTxn(() => _isar.workOrders.put(os));
        return remoteId;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<bool> linkDevice(String customerId, String imei) async {
    try {
      final response = await _dio.post(
        '/traccar-api/link-device',
        data: {'uniqueId': imei, 'userId': customerId},
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<List<SmsTemplate>> getSmsTemplates() async {
    try {
      final response = await _dio.get('/gestao/telecom/templates');
      final data = response.data;
      if (data is List) {
        return data.map((e) => SmsTemplate.fromJson(e)).toList();
      }
      return [];
    } on DioException catch (dioE) {
      if (dioE.response != null) {
        throw Exception(
          dioE.response?.data['message'] ??
              dioE.response?.data['error'] ??
              'Erro no servidor.',
        );
      }
      throw Exception('Erro de Conexão. Verifique sua rede.');
    } catch (e) {
      throw Exception('Erro Inesperado: $e');
    }
  }

  Future<List<BatchTemplate>> getBatchTemplates() async {
    try {
      final response = await _dio.get('/gestao/telecom/batch-templates');
      final data = response.data;
      if (data is List) {
        return data.map((e) => BatchTemplate.fromJson(e)).toList();
      }
      return [];
    } on DioException catch (dioE) {
      if (dioE.response != null) {
        throw Exception(
          dioE.response?.data['message'] ??
              dioE.response?.data['error'] ??
              'Erro no servidor.',
        );
      }
      throw Exception('Erro de Conexão. Verifique sua rede.');
    } catch (e) {
      throw Exception('Erro Inesperado: $e');
    }
  }

  Future<void> sendSms(int deviceId, String numero, String mensagem) async {
    try {
      final response = await _dio.post(
        '/gestao/telecom/sms/send',
        data: {'deviceId': deviceId, 'numero': numero, 'mensagem': mensagem},
      );
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception('Falha ao enviar SMS: HTTP ${response.statusCode}');
      }
    } on DioException catch (dioE) {
      if (dioE.response?.statusCode == 503) {
        throw Exception('Módulo Telecom indisponível');
      }
      if (dioE.response != null) {
        throw Exception(
          dioE.response?.data['message'] ??
              dioE.response?.data['error'] ??
              'Erro no servidor.',
        );
      }
      throw Exception('Erro de Conexão. Verifique sua rede.');
      // Note: sem outer catch(e) para evitar double-wrap das exceções acima
    }
  }

  Future<void> sendBatchSms(int deviceId, int batchTemplateId) async {
    try {
      final response = await _dio.post(
        '/gestao/telecom/sms/send-batch',
        data: {'deviceId': deviceId, 'batchTemplateId': batchTemplateId},
      );
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception('Falha ao enviar SMS em lote: HTTP ${response.statusCode}');
      }
    } on DioException catch (dioE) {
      if (dioE.response?.statusCode == 503) {
        throw Exception('Módulo Telecom indisponível');
      }
      if (dioE.response != null) {
        throw Exception(
          dioE.response?.data['message'] ??
              dioE.response?.data['error'] ??
              'Erro no servidor.',
        );
      }
      throw Exception('Erro de Conexão. Verifique sua rede.');
      // Note: sem outer catch(e) para evitar double-wrap das exceções acima
    }
  }

  Future<void> registerDevice(
    String imei,
    String name, {
    String? model,
    String? phone,
  }) async {
    try {
      // Omite 'userId' intencionalmente — device vai para estoque (sem vínculo com cliente).
      // Devices sem atributo PLACA no Traccar não aparecem no mapa (regra do Traccar Wrapper).
      final data = <String, dynamic>{'uniqueId': imei, 'name': name};
      if (model != null && model.isNotEmpty) data['model'] = model;
      if (phone != null && phone.isNotEmpty) data['phone'] = phone;
      final response = await _dio.post('/traccar-api/link-device', data: data);
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception('Falha ao registrar device: HTTP ${response.statusCode}');
      }
    } on DioException catch (dioE) {
      if (dioE.response != null) {
        throw Exception(
          dioE.response?.data['message'] ??
              dioE.response?.data['error'] ??
              'Erro no servidor.',
        );
      }
      throw Exception('Erro de Conexão. Verifique sua rede.');
    } catch (e) {
      throw Exception('Erro Inesperado: $e');
    }
  }

  Future<void> saveChecklistLocal(
    int remoteId,
    List<ChecklistItem> items, {
    String? installationDetails,
    WorkOrder? osDetails,
  }) async {
    final os = await _isar.workOrders
        .filter()
        .remoteIdEqualTo(remoteId)
        .findFirst();
    if (os != null) {
      os.checklist = items;
      if (installationDetails != null)
        os.installationDetails = installationDetails;
      if (osDetails != null) {
        os.equipmentType = osDetails.equipmentType;
        os.equipmentModel = osDetails.equipmentModel;
        os.equipmentSerial = osDetails.equipmentSerial;
        os.chipNumber = osDetails.chipNumber;
        os.lockType = osDetails.lockType;
        os.equipmentItems = osDetails.equipmentItems;
        os.devicesToRemove = osDetails.devicesToRemove;
        os.deleteVehicleIfEmpty = osDetails.deleteVehicleIfEmpty;
        os.vehiclePhotoPath = osDetails.vehiclePhotoPath;
        os.localVehiclePhotoPath = osDetails.localVehiclePhotoPath;
      }
      os.isSynced = false;
      await _isar.writeTxn(() => _isar.workOrders.put(os));

      // Tenta sincronizar com o backend
      await syncChecklist(
        remoteId,
        items,
        installationDetails: installationDetails ?? os.installationDetails,
        osDetails: osDetails ?? os,
      );
    }
  }

  Future<void> updateWorkOrderLocal(WorkOrder updatedOs) async {
    await _isar.writeTxn(() => _isar.workOrders.put(updatedOs));
  }

  Future<bool> syncChecklist(
    int remoteId,
    List<ChecklistItem> items, {
    String? installationDetails,
    WorkOrder? osDetails,
  }) async {
    try {
      final response = await _dio.post(
        '/os-api/checklist',
        data: {
          'work_order_id': remoteId,
          'items': items
              .map(
                (e) => {
                  'title': e.title,
                  'isDone': e.isDone,
                  'comment': e.comment,
                },
              )
              .toList(),
          'installation_details': installationDetails,
          'equipment_type': osDetails?.equipmentType?.join(','),
          'equipment_model': osDetails?.equipmentModel,
          'equipment_serial': osDetails?.equipmentSerial,
          'chip_number': osDetails?.chipNumber,
          'lock_type': osDetails?.lockType?.join(','),
          'equipment_items': osDetails?.equipmentItems
              ?.map(
                (e) => {
                  'equipment_type':
                      e.equipmentType ?? 'GSM', // Backend pode exigir
                  'device_id': e.deviceId,
                  'device_imei': e.deviceImei,
                  'equipment_model': e.equipmentModel,
                  'equipment_serial': e.equipmentSerial,
                  'chip_number': e.chipNumber,
                  'lock_type': e.lockType, // Envia como String
                },
              )
              .toList(),
          'devices_to_remove': osDetails?.devicesToRemove,
          'delete_vehicle_if_empty': osDetails?.deleteVehicleIfEmpty,
          'vehicle_photo_path': osDetails?.vehiclePhotoPath,
          'osDetails': {
            'vehiclePhotoPath': osDetails?.vehiclePhotoPath,
            'installationDetails': installationDetails,
          },
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final os = await _isar.workOrders
            .filter()
            .remoteIdEqualTo(remoteId)
            .findFirst();
        if (os != null) {
          os.isSynced = true;
          await _isar.writeTxn(() => _isar.workOrders.put(os));
        }
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> uploadPhotos(int remoteId, List<File> photos) async {
    try {
      final formData = FormData();
      for (var photo in photos) {
        final bytes = await photo.readAsBytes();
        final compressedBytes = await compute(_compressImageBytes, bytes);
        formData.files.add(
          MapEntry(
            'photos',
            MultipartFile.fromBytes(
              compressedBytes,
              filename: 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg',
            ),
          ),
        );
      }

      final response = await _dio.post(
        '/os-api/work-orders/$remoteId/photos',
        data: formData,
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<bool> uploadSignature(int remoteId, File signatureFile) async {
    try {
      final formData = FormData.fromMap({
        'signature': await MultipartFile.fromFile(
          signatureFile.path,
          filename: 'signature.png',
        ),
      });

      final response = await _dio.post(
        '/os-api/work-orders/$remoteId/signature',
        data: formData,
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<bool> finalizeWorkOrder(int remoteId) async {
    try {
      final response = await _dio.patch(
        '/os-api/work-orders/$remoteId/status',
        data: {'status': 'COMPLETED'},
      );

      if (response.statusCode == 200) {
        final os = await _isar.workOrders
            .filter()
            .remoteIdEqualTo(remoteId)
            .findFirst();
        if (os != null) {
          os.status = 'COMPLETED';
          await _isar.writeTxn(() => _isar.workOrders.put(os));
        }
        return true;
      }
      return false;
    } on DioException catch (e) {
      if (e.response?.statusCode == 400) {
        // Provavelmente bloqueio por checklist incompleto
        throw Exception(e.response?.data['message'] ?? 'Checklist incompleto.');
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getTraccarCustomers() async {
    try {
      final response = await _dio.get('/traccar-api/users');
      if (response.statusCode == 200) {
        return List<Map<String, dynamic>>.from(response.data);
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> createTraccarCustomer(
    String name,
    String email,
    String password,
  ) async {
    try {
      final response = await _dio.post(
        '/traccar-api/users',
        data: {'name': name, 'email': email, 'password': password},
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        if (response.data['user'] != null) {
          return Map<String, dynamic>.from(response.data['user']);
        }
        // Fallback caso venha apenas o ID ou o objeto direto
        return Map<String, dynamic>.from(response.data);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // --- Novos métodos espelhando a Web (OSAPI.md) ---

  Future<List<Map<String, dynamic>>> getOsClients() async {
    try {
      final response = await _fleetDio.get('/api/clients');
      if (response.statusCode == 200) {
        if (response.data is List)
          return List<Map<String, dynamic>>.from(response.data);
        if (response.data['data'] is List)
          return List<Map<String, dynamic>>.from(response.data['data']);
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getVehiclesByClient(
    String clientId,
  ) async {
    try {
      final response = await _fleetDio.get('/api/vehicles/client/$clientId');
      final data = response.data;
      if (data is List) return List<Map<String, dynamic>>.from(data);
      if (data is Map && data['data'] != null)
        return List<Map<String, dynamic>>.from(data['data']);
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> createClient(Map<String, dynamic> data) async {
    try {
      final response = await _fleetDio.post('/api/clients', data: data);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      throw Exception('Falha ao criar Cliente: HTTP ${response.statusCode}');
    } on DioException catch (dioE) {
      if (dioE.response != null) {
        throw Exception(
          dioE.response?.data['message'] ??
              dioE.response?.data['error'] ??
              'Erro no servidor.',
        );
      }
      throw Exception('Erro de Conexão. Verifique sua rede.');
    } catch (e) {
      throw Exception('Erro Inesperado: $e');
    }
  }

  Future<Map<String, dynamic>?> createVehicle(Map<String, dynamic> data) async {
    try {
      final response = await _fleetDio.post('/api/vehicles', data: data);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<String?> uploadVehiclePhoto(File file) async {
    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          file.path,
          filename: 'vehicle_photo.jpg',
        ),
      });
      // Conforme instrução: POST /api/vehicles/upload (Fleet API)
      final response = await _fleetDio.post(
        '/api/vehicles/upload',
        data: formData,
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data['filePath'];
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<List<Device>> getAvailableDevices() async {
    try {
      final response = await _fleetDio.get('/api/vehicles/available-devices');
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          return data.map((json) => Device.fromJson(json)).toList();
        } else if (data is Map && data['data'] is List) {
          return (data['data'] as List)
              .map((json) => Device.fromJson(json))
              .toList();
        }
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<List<Device>> getLinkedDevices(String plate, String clientId) async {
    try {
      final response = await _fleetDio.get(
        '/api/vehicles/linked-devices',
        queryParameters: {'plate': plate, 'client_id': clientId},
      );
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          return data.map((json) => Device.fromJson(json)).toList();
        }
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Stream<List<WorkOrder>> watchWorkOrders(int userId) {
    return _isar.workOrders
        .filter()
        .technicianIdEqualTo(userId)
        .and()
        .not()
        .statusEqualTo('COMPLETED')
        .and()
        .not()
        .statusEqualTo('CANCELLED')
        .watch(fireImmediately: true);
  }
}

final workOrderRepositoryProvider = Provider((ref) {
  final dio = ref.watch(dioProvider);
  final fleetDio = ref.watch(fleetCoreDioProvider);
  final isar = ref.watch(isarProvider);
  final authRepo = ref.watch(authRepositoryProvider);
  return WorkOrderRepository(dio, fleetDio, isar, authRepo);
});

final workOrdersStreamProvider = StreamProvider<List<WorkOrder>>((ref) async* {
  final repo = ref.watch(workOrderRepositoryProvider);
  final authRepo = ref.watch(authRepositoryProvider);

  final userIdStr = await authRepo.getUserId();
  final userId = int.tryParse(userIdStr ?? '');

  if (userId == null) {
    yield [];
    return;
  }

  repo.fetchAndSyncWorkOrders(); // Tenta sincronizar ao abrir
  yield* repo.watchWorkOrders(userId);
});
