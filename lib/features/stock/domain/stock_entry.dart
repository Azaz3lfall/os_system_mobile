class StockAgent {
  final int id;
  final String name;
  final String role; // TECHNICIAN | REPRESENTATIVE

  StockAgent({required this.id, required this.name, required this.role});

  factory StockAgent.fromJson(Map<String, dynamic> json) => StockAgent(
        id: json['id'] as int,
        name: (json['name'] ?? '').toString(),
        role: (json['role'] ?? 'TECHNICIAN').toString(),
      );

  String get roleLabel => role == 'REPRESENTATIVE' ? 'Representante' : 'Técnico';
}

class StockEntry {
  final int deviceId;
  final String? name;
  final String? uniqueId;
  final String? model;
  final String bucket; // general | agent | installed
  final StockAgent? agent;
  final String? plate;

  StockEntry({
    required this.deviceId,
    this.name,
    this.uniqueId,
    this.model,
    required this.bucket,
    this.agent,
    this.plate,
  });

  factory StockEntry.fromJson(Map<String, dynamic> json) => StockEntry(
        deviceId: json['device_id'] as int,
        name: json['name']?.toString(),
        uniqueId: json['uniqueId']?.toString(),
        model: json['model']?.toString(),
        bucket: (json['bucket'] ?? 'general').toString(),
        agent: json['agent'] != null
            ? StockAgent.fromJson(Map<String, dynamic>.from(json['agent']))
            : null,
        plate: json['plate']?.toString(),
      );

  String get custodyLabel {
    if (bucket == 'installed') return 'Instalado${plate != null ? ' · $plate' : ''}';
    if (bucket == 'agent' && agent != null) {
      final prefix = agent!.role == 'REPRESENTATIVE' ? 'Repr.' : 'Téc.';
      return '$prefix ${agent!.name}';
    }
    return 'Estoque geral';
  }
}

class StockMovement {
  final int id;
  final String movementType;
  final String? fromAgentName;
  final String? toAgentName;
  final int? workOrderId;
  final String? notes;
  final String? createdAt;

  StockMovement({
    required this.id,
    required this.movementType,
    this.fromAgentName,
    this.toAgentName,
    this.workOrderId,
    this.notes,
    this.createdAt,
  });

  factory StockMovement.fromJson(Map<String, dynamic> json) => StockMovement(
        id: json['id'] as int,
        movementType: (json['movement_type'] ?? '').toString(),
        fromAgentName: json['from_agent_name']?.toString(),
        toAgentName: json['to_agent_name']?.toString(),
        workOrderId: json['work_order_id'] is int
            ? json['work_order_id'] as int
            : int.tryParse(json['work_order_id']?.toString() ?? ''),
        notes: json['notes']?.toString(),
        createdAt: json['created_at']?.toString(),
      );

  String get typeLabel {
    switch (movementType) {
      case 'INTAKE':
        return 'Entrada';
      case 'TRANSFER':
        return 'Transferência';
      case 'RETURN':
        return 'Devolução';
      case 'INSTALL':
        return 'Instalação';
      case 'UNINSTALL':
        return 'Remoção';
      default:
        return movementType;
    }
  }
}
