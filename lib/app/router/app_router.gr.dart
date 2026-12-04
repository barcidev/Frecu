// dart format width=80
// GENERATED CODE - DO NOT MODIFY BY HAND

// **************************************************************************
// AutoRouterGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i13;

import 'package:auto_route/auto_route.dart' as _i9;
import 'package:flutter/foundation.dart' as _i11;
import 'package:flutter/material.dart' as _i12;
import 'package:flutter/widgets.dart' as _i10;
import 'package:frecu/features/lobby/presentation/pages/create_room_page.dart'
    as _i1;
import 'package:frecu/features/lobby/presentation/pages/lobby_page.dart' as _i3;
import 'package:frecu/features/lobby/presentation/pages/scan_qr_page.dart'
    as _i7;
import 'package:frecu/features/permissions/presentation/pages/permissions_page.dart'
    as _i4;
import 'package:frecu/features/pro/presentation/pages/pro_page.dart' as _i5;
import 'package:frecu/features/room/presentation/pages/room_page.dart' as _i6;
import 'package:frecu/features/settings/presentation/pages/hotspot_guide_page.dart'
    as _i2;
import 'package:frecu/features/settings/presentation/pages/settings_page.dart'
    as _i8;
import 'package:mobile_scanner/mobile_scanner.dart' as _i14;

/// generated route for
/// [_i1.CreateRoomPage]
class CreateRoomRoute extends _i9.PageRouteInfo<void> {
  const CreateRoomRoute({List<_i9.PageRouteInfo>? children})
    : super(CreateRoomRoute.name, initialChildren: children);

  static const String name = 'CreateRoomRoute';

  static _i9.PageInfo page = _i9.PageInfo(
    name,
    builder: (data) {
      return const _i1.CreateRoomPage();
    },
  );
}

/// generated route for
/// [_i2.HotspotGuidePage]
class HotspotGuideRoute extends _i9.PageRouteInfo<void> {
  const HotspotGuideRoute({List<_i9.PageRouteInfo>? children})
    : super(HotspotGuideRoute.name, initialChildren: children);

  static const String name = 'HotspotGuideRoute';

  static _i9.PageInfo page = _i9.PageInfo(
    name,
    builder: (data) {
      return const _i2.HotspotGuidePage();
    },
  );
}

/// generated route for
/// [_i3.LobbyPage]
class LobbyRoute extends _i9.PageRouteInfo<void> {
  const LobbyRoute({List<_i9.PageRouteInfo>? children})
    : super(LobbyRoute.name, initialChildren: children);

  static const String name = 'LobbyRoute';

  static _i9.PageInfo page = _i9.PageInfo(
    name,
    builder: (data) {
      return const _i3.LobbyPage();
    },
  );
}

/// generated route for
/// [_i4.PermissionsPage]
class PermissionsRoute extends _i9.PageRouteInfo<PermissionsRouteArgs> {
  PermissionsRoute({
    _i4.OnboardingStep initialStep = _i4.OnboardingStep.welcome,
    _i10.Key? key,
    List<_i9.PageRouteInfo>? children,
  }) : super(
         PermissionsRoute.name,
         args: PermissionsRouteArgs(initialStep: initialStep, key: key),
         initialChildren: children,
       );

  static const String name = 'PermissionsRoute';

  static _i9.PageInfo page = _i9.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<PermissionsRouteArgs>(
        orElse: () => const PermissionsRouteArgs(),
      );
      return _i4.PermissionsPage(initialStep: args.initialStep, key: args.key);
    },
  );
}

class PermissionsRouteArgs {
  const PermissionsRouteArgs({
    this.initialStep = _i4.OnboardingStep.welcome,
    this.key,
  });

  final _i4.OnboardingStep initialStep;

  final _i10.Key? key;

  @override
  String toString() {
    return 'PermissionsRouteArgs{initialStep: $initialStep, key: $key}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! PermissionsRouteArgs) return false;
    return initialStep == other.initialStep && key == other.key;
  }

  @override
  int get hashCode => initialStep.hashCode ^ key.hashCode;
}

/// generated route for
/// [_i5.ProPage]
class ProRoute extends _i9.PageRouteInfo<void> {
  const ProRoute({List<_i9.PageRouteInfo>? children})
    : super(ProRoute.name, initialChildren: children);

  static const String name = 'ProRoute';

  static _i9.PageInfo page = _i9.PageInfo(
    name,
    builder: (data) {
      return const _i5.ProPage();
    },
  );
}

/// generated route for
/// [_i6.RoomPage]
class RoomRoute extends _i9.PageRouteInfo<RoomRouteArgs> {
  RoomRoute({
    required String roomId,
    _i11.Key? key,
    List<_i9.PageRouteInfo>? children,
  }) : super(
         RoomRoute.name,
         args: RoomRouteArgs(roomId: roomId, key: key),
         rawPathParams: {'roomId': roomId},
         initialChildren: children,
       );

  static const String name = 'RoomRoute';

  static _i9.PageInfo page = _i9.PageInfo(
    name,
    builder: (data) {
      final pathParams = data.inheritedPathParams;
      final args = data.argsAs<RoomRouteArgs>(
        orElse: () => RoomRouteArgs(roomId: pathParams.getString('roomId')),
      );
      return _i6.RoomPage(roomId: args.roomId, key: args.key);
    },
  );
}

class RoomRouteArgs {
  const RoomRouteArgs({required this.roomId, this.key});

  final String roomId;

  final _i11.Key? key;

  @override
  String toString() {
    return 'RoomRouteArgs{roomId: $roomId, key: $key}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! RoomRouteArgs) return false;
    return roomId == other.roomId && key == other.key;
  }

  @override
  int get hashCode => roomId.hashCode ^ key.hashCode;
}

/// generated route for
/// [_i7.ScanQrPage]
class ScanQrRoute extends _i9.PageRouteInfo<ScanQrRouteArgs> {
  ScanQrRoute({
    _i12.Key? key,
    _i7.ScannerWidgetBuilder? scannerBuilder,
    String? invite,
    _i13.Future<_i14.BarcodeCapture?> Function(String)? imageAnalyzer,
    List<_i9.PageRouteInfo>? children,
  }) : super(
         ScanQrRoute.name,
         args: ScanQrRouteArgs(
           key: key,
           scannerBuilder: scannerBuilder,
           invite: invite,
           imageAnalyzer: imageAnalyzer,
         ),
         initialChildren: children,
       );

  static const String name = 'ScanQrRoute';

  static _i9.PageInfo page = _i9.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<ScanQrRouteArgs>(
        orElse: () => const ScanQrRouteArgs(),
      );
      return _i7.ScanQrPage(
        key: args.key,
        scannerBuilder: args.scannerBuilder,
        invite: args.invite,
        imageAnalyzer: args.imageAnalyzer,
      );
    },
  );
}

class ScanQrRouteArgs {
  const ScanQrRouteArgs({
    this.key,
    this.scannerBuilder,
    this.invite,
    this.imageAnalyzer,
  });

  final _i12.Key? key;

  final _i7.ScannerWidgetBuilder? scannerBuilder;

  final String? invite;

  final _i13.Future<_i14.BarcodeCapture?> Function(String)? imageAnalyzer;

  @override
  String toString() {
    return 'ScanQrRouteArgs{key: $key, scannerBuilder: $scannerBuilder, invite: $invite, imageAnalyzer: $imageAnalyzer}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ScanQrRouteArgs) return false;
    return key == other.key &&
        scannerBuilder == other.scannerBuilder &&
        invite == other.invite;
  }

  @override
  int get hashCode => key.hashCode ^ scannerBuilder.hashCode ^ invite.hashCode;
}

/// generated route for
/// [_i8.SettingsPage]
class SettingsRoute extends _i9.PageRouteInfo<void> {
  const SettingsRoute({List<_i9.PageRouteInfo>? children})
    : super(SettingsRoute.name, initialChildren: children);

  static const String name = 'SettingsRoute';

  static _i9.PageInfo page = _i9.PageInfo(
    name,
    builder: (data) {
      return const _i8.SettingsPage();
    },
  );
}
