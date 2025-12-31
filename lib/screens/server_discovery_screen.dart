import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/discovered_server.dart';
import '../theme/app_theme.dart';
import '../widgets/server_connection_confirmation_dialog.dart';

class ServerDiscoveryScreen extends StatefulWidget {
  const ServerDiscoveryScreen({super.key});

  @override
  State<ServerDiscoveryScreen> createState() => _ServerDiscoveryScreenState();
}

class _ServerDiscoveryScreenState extends State<ServerDiscoveryScreen> {
  // Static list of servers for UI testing
  final List<DiscoveredServer> _staticServers = [
    DiscoveredServer(
      name: 'Home Assistant',
      ipAddress: '192.168.1.1',
      baseUrl: 'http://192.168.1.1:8123',
      version: '2024.1.0',
      locationName: 'Living Room',
    ),
    DiscoveredServer(
      name: 'Home Assistant',
      ipAddress: '192.168.1.2',
      baseUrl: 'http://192.168.1.2:8123',
      version: '2024.1.0',
      locationName: 'Bedroom',
    ),
    DiscoveredServer(
      name: 'Home Assistant',
      ipAddress: '192.168.1.3',
      baseUrl: 'http://192.168.1.3:8123',
      version: '2024.1.0',
      locationName: 'Kitchen',
    ),
    DiscoveredServer(
      name: 'Home Assistant',
      ipAddress: '192.168.1.4',
      baseUrl: 'http://192.168.1.4:8123',
      version: '2024.1.0',
      locationName: 'Office',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 40),
            const Text(
              'Searching on network',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 40),
            Expanded(
              child: _buildServerList(_staticServers),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildServerList(List<DiscoveredServer> servers) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: servers.length,
        itemBuilder: (context, index) {
          final server = servers[index];
          return _buildServerCard(server);
        },
      ),
    );
  }

  Widget _buildServerCard(DiscoveredServer server) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTheme.serverCardBackground,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor,
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _onServerSelected(server),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: AppTheme.serverCardIconBackground,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: SvgPicture.asset(
                      'assets/icons/server_list_icon.svg',
                      width: 20,
                      height: 20,
                      colorFilter: const ColorFilter.mode(
                        AppTheme.serverCardIconColor,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        server.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textWhite,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        server.ipAddress,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.textWhite70,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _onServerSelected(DiscoveredServer server) {
    debugPrint('Selected server: ${server.name} at ${server.ipAddress}');
    
    // Show confirmation dialog
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return ServerConnectionConfirmationDialog(server: server);
      },
    );
  }
}
