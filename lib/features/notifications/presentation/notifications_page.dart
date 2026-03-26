import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import '../../../core/network/api_client.dart';
import 'notifications_cubit.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => NotificationsCubit(GetIt.I<ApiClient>())..charger(),
      child: const _NotificationsView(),
    );
  }
}

class _NotificationsView extends StatelessWidget {
  const _NotificationsView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationsCubit, NotificationsState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Notifications'),
            actions: [
              if (state.nonLues > 0)
                TextButton(
                  onPressed: () => context.read<NotificationsCubit>().lireTout(),
                  child: const Text('Tout lire', style: TextStyle(color: Colors.white)),
                ),
            ],
          ),
          body: state.loading
              ? const Center(child: CircularProgressIndicator())
              : state.notifications.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.notifications_none, size: 64, color: Colors.grey),
                          SizedBox(height: 12),
                          Text('Aucune notification', style: TextStyle(color: Colors.grey)),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () => context.read<NotificationsCubit>().charger(),
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: state.notifications.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final n = state.notifications[index];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: n.lue
                                  ? Colors.grey.shade200
                                  : Theme.of(context).colorScheme.primaryContainer,
                              child: Icon(
                                Icons.notifications,
                                color: n.lue
                                    ? Colors.grey
                                    : Theme.of(context).colorScheme.primary,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              n.titre,
                              style: TextStyle(
                                fontWeight: n.lue ? FontWeight.normal : FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(n.message, maxLines: 2, overflow: TextOverflow.ellipsis),
                            trailing: Text(
                              _formatDate(n.createdAt),
                              style: const TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                          );
                        },
                      ),
                    ),
        );
      },
    );
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes}min';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return '${diff.inDays}j';
  }
}
