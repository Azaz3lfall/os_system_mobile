class Device {
  final int? id;
  final String? uniqueId;
  final String? name;
  final String? status;
  final String? model;
  final String? phone;
  final Map<String, dynamic>? attributes;

  Device({
    this.id,
    this.uniqueId,
    this.name,
    this.status,
    this.model,
    this.phone,
    this.attributes,
  });

  factory Device.fromJson(Map<String, dynamic> json) {
    return Device(
      id: json['id'],
      uniqueId: json['uniqueId'],
      name: json['name'],
      status: json['status'],
      model: json['model'],
      phone: json['phone'],
      attributes: json['attributes'] != null ? Map<String, dynamic>.from(json['attributes']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'uniqueId': uniqueId,
      'name': name,
      'status': status,
      'model': model,
      'phone': phone,
      'attributes': attributes,
    };
  }

  @override
  String toString() => name ?? uniqueId ?? 'Desconhecido';
}
