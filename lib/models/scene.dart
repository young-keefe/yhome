class Scene {
  final String id;
  final String sceneId;
  final String name;
  final String? description;
  final String? iconPath;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Scene({
    required this.id,
    required this.sceneId,
    required this.name,
    this.description,
    this.iconPath,
    required this.createdAt,
    this.updatedAt,
  });

  Scene copyWith({
    String? id,
    String? sceneId,
    String? name,
    String? description,
    String? iconPath,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Scene(
      id: id ?? this.id,
      sceneId: sceneId ?? this.sceneId,
      name: name ?? this.name,
      description: description ?? this.description,
      iconPath: iconPath ?? this.iconPath,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
