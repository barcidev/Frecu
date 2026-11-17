import 'package:frecu/features/lobby/data/datasources/invite_links_datasource.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'invite_links_provider.g.dart';

/// Enlaces de invitación que abren la app: `frecu://join` y los https del
/// punto de encuentro.
@Riverpod(keepAlive: true)
InviteLinksDataSource inviteLinks(Ref ref) =>
    InviteLinksDataSource(config: ref.watch(cloudConfigProvider));
