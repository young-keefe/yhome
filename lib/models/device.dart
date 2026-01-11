class Device {
  final String id;
  final String name;
  final String area;
  final String label;

  Device({
    required this.id,
    required this.name,
    required this.area,
    required this.label,
  });

  Device copyWith({
    String? id,
    String? name,
    String? area,
    String? label,
  }) {
    return Device(
      id: id ?? this.id,
      name: name ?? this.name,
      area: area ?? this.area,
      label: label ?? this.label,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'area': area,
      'label': label,
    };
  }

  factory Device.fromJson(Map<String, dynamic> json) {
    return Device(
      id: json['id'],
      name: json['name'],
      area: json['area'],
      label: json['label'],
    );
  }
}
