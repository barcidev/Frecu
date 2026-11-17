// AC1: el invitado sin red no alcanza el Worker (la resolución DNS falla o
// se agota) y por eso no toma la frecu.
// AC2: un fallo de red al abrir el relé se distingue de un rechazo de la
// nube.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:frecu/core/constants/cloud_config.dart';
import 'package:frecu/core/network/cloud_reach.dart';
import 'package:frecu/features/room/data/datasources/cloud_relay_datasource.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  const worker = CloudConfig('https://join.frecu.app');

  test('AC1: the Worker is reachable when its host resolves', () async {
    String? asked;
    final reach = CloudReach(
      worker,
      lookup: (host) async {
        asked = host;
        return [InternetAddress('104.21.1.1')];
      },
    );
    expect(await reach.reachable(), isTrue);
    expect(asked, 'join.frecu.app');
  });

  test('AC1: without network the lookup fails and the Worker is not '
      'reachable', () async {
    final reach = CloudReach(
      worker,
      lookup: (host) async =>
          throw const SocketException('Failed host lookup: join.frecu.app'),
    );
    expect(await reach.reachable(), isFalse);
  });

  test('AC1: a lookup that hangs counts as unreachable after the '
      'timeout', () async {
    final reach = CloudReach(
      worker,
      timeout: const Duration(milliseconds: 50),
      lookup: (host) => Completer<List<InternetAddress>>().future,
    );
    expect(await reach.reachable(), isFalse);
  });

  test('AC1: an IP literal needs no lookup; without a Worker it is not '
      'reachable', () async {
    final literal = CloudReach(
      const CloudConfig('http://127.0.0.1:8787'),
      lookup: (host) async => throw StateError('no lookup expected'),
    );
    expect(await literal.reachable(), isTrue);
    expect(await CloudReach(CloudConfig.disabled).reachable(), isFalse);
  });

  test('AC2: network failures opening the relay are unreachable, a cloud '
      'refusal is not', () {
    expect(
      CloudRelayDataSource.isUnreachable(
        WebSocketChannelException.from(
          const SocketException('Failed host lookup: join.frecu.app'),
        ),
      ),
      isTrue,
    );
    expect(CloudRelayDataSource.isUnreachable(TimeoutException('x')), isTrue);
    expect(
      CloudRelayDataSource.isUnreachable(const HttpException('closed')),
      isTrue,
    );
    expect(
      CloudRelayDataSource.isUnreachable(
        WebSocketChannelException.from(
          const WebSocketException('not upgraded', 503),
        ),
      ),
      isFalse,
    );
    expect(CloudRelayDataSource.isUnreachable(StateError('x')), isFalse);
  });
}
