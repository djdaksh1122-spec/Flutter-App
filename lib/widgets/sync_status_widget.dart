import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/sync_service.dart';
import '../services/connectivity_service.dart';
import '../utils/constants.dart';

class SyncStatusWidget extends StatelessWidget {
  const SyncStatusWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final syncService = Provider.of<SyncService>(context);
    final connectivityService = Provider.of<ConnectivityService>(context);

    final pendingCount = syncService.pendingCount;
    final isSyncing = syncService.isSyncing;
    final isOnline = connectivityService.isOnline;

    if (pendingCount == 0) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isOnline
            ? AppConstants.warningColor.withOpacity(0.1)
            : AppConstants.offlineColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOnline
              ? AppConstants.warningColor.withOpacity(0.3)
              : AppConstants.offlineColor.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isOnline
                  ? AppConstants.warningColor.withOpacity(0.2)
                  : AppConstants.offlineColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: isSyncing
                ? Padding(
                    padding: const EdgeInsets.all(10),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(
                        isOnline ? AppConstants.warningColor : AppConstants.offlineColor,
                      ),
                    ),
                  )
                : Icon(
                    isOnline ? Icons.cloud_upload : Icons.cloud_off,
                    color: isOnline ? AppConstants.warningColor : AppConstants.offlineColor,
                    size: 22,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSyncing 
                      ? 'Syncing...' 
                      : '$pendingCount item${pendingCount > 1 ? 's' : ''} pending sync',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: isOnline ? AppConstants.warningColor : AppConstants.offlineColor,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isOnline 
                      ? 'Will sync automatically when possible'
                      : 'Waiting for internet connection',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppConstants.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (isOnline && !isSyncing)
            IconButton(
              onPressed: () => syncService.syncAll(),
              icon: const Icon(Icons.refresh),
              color: AppConstants.warningColor,
            ),
        ],
      ),
    );
  }
}
