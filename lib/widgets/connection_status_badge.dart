import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/connectivity_service.dart';
import '../utils/constants.dart';

class ConnectionStatusBadge extends StatelessWidget {
  const ConnectionStatusBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final connectivity = Provider.of<ConnectivityService>(context);
    
    Color backgroundColor;
    Color textColor;
    IconData icon;
    
    switch (connectivity.status) {
      case ConnectionStatus.online:
        backgroundColor = AppConstants.successColor;
        textColor = Colors.white;
        icon = Icons.wifi;
        break;
      case ConnectionStatus.offline:
        backgroundColor = AppConstants.offlineColor;
        textColor = Colors.white;
        icon = Icons.wifi_off;
        break;
      case ConnectionStatus.sms:
        backgroundColor = AppConstants.smsColor;
        textColor = Colors.white;
        icon = Icons.network_check;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: textColor, size: 16),
          const SizedBox(width: 4),
          Text(
            connectivity.status.displayName,
            style: TextStyle(
              color: textColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
