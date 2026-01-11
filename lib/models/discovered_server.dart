class DiscoveredServer {
  final String name;
  final String ipAddress;
  final String? baseUrl;
  final String? version;
  final String? locationName;
  final int? port;

  DiscoveredServer({
    required this.name,
    required this.ipAddress,
    this.baseUrl,
    this.version,
    this.locationName,
    this.port,
  });

  factory DiscoveredServer.fromJson(Map<String, dynamic> json) {
    return DiscoveredServer(
      name: json['name'] ?? 'Server Name',
      ipAddress: json['ipAddress'] ?? '',
      baseUrl: json['baseUrl'],
      version: json['version'],
      locationName: json['locationName'],
      port: json['port'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'ipAddress': ipAddress,
      'baseUrl': baseUrl,
      'version': version,
      'locationName': locationName,
      'port': port,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DiscoveredServer &&
        other.name == name &&
        other.ipAddress == ipAddress;
  }

  @override
  int get hashCode => name.hashCode ^ ipAddress.hashCode;
}
