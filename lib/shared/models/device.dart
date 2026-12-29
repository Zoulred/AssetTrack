class Device {
  final String id;
  final String assetId;
  final String deviceName;
  final String? category;
  final String? brand;
  final String? model;
  final String? serialNumber;
  final String? imageUrl;
  final String? processor;
  final String? ram;
  final String? storage;
  final String? operatingSystem;
  final String? assignedEmployee;
  final String? department;
  final String? location;
  final DateTime? purchaseDate;
  final DateTime? warrantyExpiration;
  final String? condition;
  final String? status;
  final Map<String, dynamic>? specifications;
  final DateTime? createdAt;
  final String? createdBy;
  final String? assignedTo;
  final DateTime? deletedAt;

  Device({
    required this.id,
    required this.assetId,
    required this.deviceName,
    this.category,
    this.brand,
    this.model,
    this.serialNumber,
    this.imageUrl,
    this.processor,
    this.ram,
    this.storage,
    this.operatingSystem,
    this.assignedEmployee,
    this.department,
    this.location,
    this.purchaseDate,
    this.warrantyExpiration,
    this.condition,
    this.status,
    this.specifications,
    this.createdAt,
    this.createdBy,
    this.assignedTo,
    this.deletedAt,
  });

  factory Device.fromJson(Map<String, dynamic> j) => Device(
        id: j['id'],
        assetId: j['asset_id'],
        deviceName: j['device_name'],
        category: j['category'],
        brand: j['brand'],
        model: j['model'],
        serialNumber: j['serial_number'],
        imageUrl: j['image_url'],
        processor: j['processor'],
        ram: j['ram'],
        storage: j['storage'],
        operatingSystem: j['operating_system'],
        assignedEmployee: j['assigned_employee'],
        department: j['department'],
        location: j['location'],
        purchaseDate: j['purchase_date'] != null
            ? DateTime.parse(j['purchase_date'])
            : null,
        warrantyExpiration: j['warranty_expiration'] != null
            ? DateTime.parse(j['warranty_expiration'])
            : null,
        condition: j['condition'],
        status: j['status'],
        specifications: j['specifications'] != null
            ? Map<String, dynamic>.from(j['specifications'])
            : null,
        createdAt:
            j['created_at'] != null ? DateTime.parse(j['created_at']) : null,
        createdBy: j['created_by'],
        assignedTo: j['assigned_to'],
        deletedAt:
            j['deleted_at'] != null ? DateTime.parse(j['deleted_at']) : null,
      );

  Map<String, dynamic> toMap() => {
        'asset_id': assetId,
        'device_name': deviceName,
        'category': category,
        'brand': brand,
        'model': model,
        'serial_number': serialNumber,
        'image_url': imageUrl,
        'processor': processor,
        'ram': ram,
        'storage': storage,
        'operating_system': operatingSystem,
        'assigned_employee': assignedEmployee,
        'department': department,
        'location': location,
        'purchase_date': purchaseDate?.toIso8601String().substring(0, 10),
        'warranty_expiration':
            warrantyExpiration?.toIso8601String().substring(0, 10),
        'condition': condition,
        'status': status,
        'specifications': specifications,
      };
}
