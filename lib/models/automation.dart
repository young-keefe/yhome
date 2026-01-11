class Automation {
  final String id;
  final String name;
  final String? description;
  final String? iconPath;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isEnabled;

  Automation({
    required this.id,
    required this.name,
    this.description,
    this.iconPath,
    required this.createdAt,
    this.updatedAt,
    this.isEnabled = true,
  });

  Automation copyWith({
    String? id,
    String? name,
    String? description,
    String? iconPath,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isEnabled,
  }) {
    return Automation(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      iconPath: iconPath ?? this.iconPath,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }
}

