import 'package:frecu/features/lobby/data/datasources/invite_alias_datasource.dart';
import 'package:frecu/features/lobby/domain/repositories/invite_alias_lookup.dart';
import 'package:frecu/features/lobby/domain/usecases/resolve_invite_link.dart';
import 'package:frecu/features/room/presentation/providers/room_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'resolve_invite_link_provider.g.dart';

/// Quien resuelve el alias de un enlace corto en el punto de encuentro.
@Riverpod(keepAlive: true)
InviteAliasLookup inviteAliasLookup(Ref ref) =>
    InviteAliasDataSource(config: ref.watch(cloudConfigProvider));

/// Caso de uso que convierte el enlace que abrió la app en la invitación
/// `frecu://join?…` de la tarjeta «Frecu encontrada».
@riverpod
ResolveInviteLink resolveInviteLink(Ref ref) =>
    ResolveInviteLink(ref.watch(inviteAliasLookupProvider));
