// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'room.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Room {

 String get id; String get name; String get hostAddress; int get port; String get accessCode; DateTime get createdAt; int get maxParticipants;/// Nota musical de la frecu, calculada con su hora de apertura.
@RoomNoteConverter() RoomNote? get note;/// Red de la frecu, si el anfitrión la creó con Frecu: la que creó este
/// teléfono o la que traía la invitación. Va en el QR para invitar.
 WifiCredentials? get wifi;/// Id de la frecu en el punto de encuentro, si es por internet. Va en el
/// QR y en el enlace para invitar.
 String? get internetId;/// Huella del certificado TLS del servidor del anfitrión vigente: va en
/// el QR (`f`) para invitar. Nula por internet o si no se conoce.
 String? get tlsPin;/// Alias de la frecu por internet que dio el punto de encuentro
/// (`7KQ2X9`), para el enlace corto. Lo recibe el anfitrión y solo vale
/// en este teléfono: no viaja en JSON.
@JsonKey(includeFromJson: false, includeToJson: false) String? get alias;/// Si este teléfono la creó (es el anfitrión). Solo vale en este
/// teléfono: no viaja en JSON.
@JsonKey(includeFromJson: false, includeToJson: false) bool get hosting;/// La red de la frecu la crea el teléfono del anfitrión (la red de Frecu
/// o su zona Wi-Fi). Lo sabe cada teléfono por el `welcome`: no viaja en
/// JSON.
@JsonKey(includeFromJson: false, includeToJson: false) bool get hostOwnsNetwork;/// Este teléfono la lleva porque otro anfitrión se la pasó (o se cayó).
/// Solo vale en este teléfono: no viaja en JSON.
@JsonKey(includeFromJson: false, includeToJson: false) bool get inherited;
/// Create a copy of Room
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RoomCopyWith<Room> get copyWith => _$RoomCopyWithImpl<Room>(this as Room, _$identity);

  /// Serializes this Room to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Room;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Room&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.hostAddress, _this.hostAddress) || other.hostAddress == _this.hostAddress)&&(identical(other.port, _this.port) || other.port == _this.port)&&(identical(other.accessCode, _this.accessCode) || other.accessCode == _this.accessCode)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.maxParticipants, _this.maxParticipants) || other.maxParticipants == _this.maxParticipants)&&(identical(other.note, _this.note) || other.note == _this.note)&&(identical(other.wifi, _this.wifi) || other.wifi == _this.wifi)&&(identical(other.internetId, _this.internetId) || other.internetId == _this.internetId)&&(identical(other.tlsPin, _this.tlsPin) || other.tlsPin == _this.tlsPin)&&(identical(other.alias, _this.alias) || other.alias == _this.alias)&&(identical(other.hosting, _this.hosting) || other.hosting == _this.hosting)&&(identical(other.hostOwnsNetwork, _this.hostOwnsNetwork) || other.hostOwnsNetwork == _this.hostOwnsNetwork)&&(identical(other.inherited, _this.inherited) || other.inherited == _this.inherited));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Room;
  return Object.hash(runtimeType,_this.id,_this.name,_this.hostAddress,_this.port,_this.accessCode,_this.createdAt,_this.maxParticipants,_this.note,_this.wifi,_this.internetId,_this.tlsPin,_this.alias,_this.hosting,_this.hostOwnsNetwork,_this.inherited);
}

@override
String toString() {
  final _this = this as Room;
  return 'Room(id: ${_this.id}, name: ${_this.name}, hostAddress: ${_this.hostAddress}, port: ${_this.port}, accessCode: ${_this.accessCode}, createdAt: ${_this.createdAt}, maxParticipants: ${_this.maxParticipants}, note: ${_this.note}, wifi: ${_this.wifi}, internetId: ${_this.internetId}, tlsPin: ${_this.tlsPin}, alias: ${_this.alias}, hosting: ${_this.hosting}, hostOwnsNetwork: ${_this.hostOwnsNetwork}, inherited: ${_this.inherited})';
}


}

/// @nodoc
abstract mixin class $RoomCopyWith<$Res>  {
  factory $RoomCopyWith(Room value, $Res Function(Room) _then) = _$RoomCopyWithImpl;
@useResult
$Res call({
 String id, String name, String hostAddress, int port, String accessCode, DateTime createdAt, int maxParticipants,@RoomNoteConverter() RoomNote? note, WifiCredentials? wifi, String? internetId, String? tlsPin,@JsonKey(includeFromJson: false, includeToJson: false) String? alias,@JsonKey(includeFromJson: false, includeToJson: false) bool hosting,@JsonKey(includeFromJson: false, includeToJson: false) bool hostOwnsNetwork,@JsonKey(includeFromJson: false, includeToJson: false) bool inherited
});


$RoomNoteCopyWith<$Res>? get note;$WifiCredentialsCopyWith<$Res>? get wifi;

}
/// @nodoc
class _$RoomCopyWithImpl<$Res>
    implements $RoomCopyWith<$Res> {
  _$RoomCopyWithImpl(this._self, this._then);

  final Room _self;
  final $Res Function(Room) _then;

/// Create a copy of Room
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? hostAddress = null,Object? port = null,Object? accessCode = null,Object? createdAt = null,Object? maxParticipants = null,Object? note = freezed,Object? wifi = freezed,Object? internetId = freezed,Object? tlsPin = freezed,Object? alias = freezed,Object? hosting = null,Object? hostOwnsNetwork = null,Object? inherited = null,}) {
  return _then(Room(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,hostAddress: null == hostAddress ? _self.hostAddress : hostAddress // ignore: cast_nullable_to_non_nullable
as String,port: null == port ? _self.port : port // ignore: cast_nullable_to_non_nullable
as int,accessCode: null == accessCode ? _self.accessCode : accessCode // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,maxParticipants: null == maxParticipants ? _self.maxParticipants : maxParticipants // ignore: cast_nullable_to_non_nullable
as int,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as RoomNote?,wifi: freezed == wifi ? _self.wifi : wifi // ignore: cast_nullable_to_non_nullable
as WifiCredentials?,internetId: freezed == internetId ? _self.internetId : internetId // ignore: cast_nullable_to_non_nullable
as String?,tlsPin: freezed == tlsPin ? _self.tlsPin : tlsPin // ignore: cast_nullable_to_non_nullable
as String?,alias: freezed == alias ? _self.alias : alias // ignore: cast_nullable_to_non_nullable
as String?,hosting: null == hosting ? _self.hosting : hosting // ignore: cast_nullable_to_non_nullable
as bool,hostOwnsNetwork: null == hostOwnsNetwork ? _self.hostOwnsNetwork : hostOwnsNetwork // ignore: cast_nullable_to_non_nullable
as bool,inherited: null == inherited ? _self.inherited : inherited // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of Room
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RoomNoteCopyWith<$Res>? get note {
    if (_self.note == null) {
    return null;
  }

  return $RoomNoteCopyWith<$Res>(_self.note!, (value) {
    return _then(_self.copyWith(note: value));
  });
}/// Create a copy of Room
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$WifiCredentialsCopyWith<$Res>? get wifi {
    if (_self.wifi == null) {
    return null;
  }

  return $WifiCredentialsCopyWith<$Res>(_self.wifi!, (value) {
    return _then(_self.copyWith(wifi: value));
  });
}
}


/// Adds pattern-matching-related methods to [Room].
extension RoomPatterns on Room {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Room value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Room() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Room value)  $default,){
final _that = this;
switch (_that) {
case _Room():
return $default(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Room value)?  $default,){
final _that = this;
switch (_that) {
case _Room() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String hostAddress,  int port,  String accessCode,  DateTime createdAt,  int maxParticipants, @RoomNoteConverter()  RoomNote? note,  WifiCredentials? wifi,  String? internetId,  String? tlsPin, @JsonKey(includeFromJson: false, includeToJson: false)  String? alias, @JsonKey(includeFromJson: false, includeToJson: false)  bool hosting, @JsonKey(includeFromJson: false, includeToJson: false)  bool hostOwnsNetwork, @JsonKey(includeFromJson: false, includeToJson: false)  bool inherited)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Room() when $default != null:
return $default(_that.id,_that.name,_that.hostAddress,_that.port,_that.accessCode,_that.createdAt,_that.maxParticipants,_that.note,_that.wifi,_that.internetId,_that.tlsPin,_that.alias,_that.hosting,_that.hostOwnsNetwork,_that.inherited);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String hostAddress,  int port,  String accessCode,  DateTime createdAt,  int maxParticipants, @RoomNoteConverter()  RoomNote? note,  WifiCredentials? wifi,  String? internetId,  String? tlsPin, @JsonKey(includeFromJson: false, includeToJson: false)  String? alias, @JsonKey(includeFromJson: false, includeToJson: false)  bool hosting, @JsonKey(includeFromJson: false, includeToJson: false)  bool hostOwnsNetwork, @JsonKey(includeFromJson: false, includeToJson: false)  bool inherited)  $default,) {final _that = this;
switch (_that) {
case _Room():
return $default(_that.id,_that.name,_that.hostAddress,_that.port,_that.accessCode,_that.createdAt,_that.maxParticipants,_that.note,_that.wifi,_that.internetId,_that.tlsPin,_that.alias,_that.hosting,_that.hostOwnsNetwork,_that.inherited);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String hostAddress,  int port,  String accessCode,  DateTime createdAt,  int maxParticipants, @RoomNoteConverter()  RoomNote? note,  WifiCredentials? wifi,  String? internetId,  String? tlsPin, @JsonKey(includeFromJson: false, includeToJson: false)  String? alias, @JsonKey(includeFromJson: false, includeToJson: false)  bool hosting, @JsonKey(includeFromJson: false, includeToJson: false)  bool hostOwnsNetwork, @JsonKey(includeFromJson: false, includeToJson: false)  bool inherited)?  $default,) {final _that = this;
switch (_that) {
case _Room() when $default != null:
return $default(_that.id,_that.name,_that.hostAddress,_that.port,_that.accessCode,_that.createdAt,_that.maxParticipants,_that.note,_that.wifi,_that.internetId,_that.tlsPin,_that.alias,_that.hosting,_that.hostOwnsNetwork,_that.inherited);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Room extends Room {
  const _Room({required this.id, required this.name, required this.hostAddress, required this.port, required this.accessCode, required this.createdAt, this.maxParticipants = 6, @RoomNoteConverter() this.note, this.wifi, this.internetId, this.tlsPin, @JsonKey(includeFromJson: false, includeToJson: false) this.alias, @JsonKey(includeFromJson: false, includeToJson: false) this.hosting = false, @JsonKey(includeFromJson: false, includeToJson: false) this.hostOwnsNetwork = false, @JsonKey(includeFromJson: false, includeToJson: false) this.inherited = false}): super._();
  factory _Room.fromJson(Map<String, dynamic> json) => _$RoomFromJson(json);

@override final  String id;
@override final  String name;
@override final  String hostAddress;
@override final  int port;
@override final  String accessCode;
@override final  DateTime createdAt;
@override@JsonKey() final  int maxParticipants;
/// Nota musical de la frecu, calculada con su hora de apertura.
@override@RoomNoteConverter() final  RoomNote? note;
/// Red de la frecu, si el anfitrión la creó con Frecu: la que creó este
/// teléfono o la que traía la invitación. Va en el QR para invitar.
@override final  WifiCredentials? wifi;
/// Id de la frecu en el punto de encuentro, si es por internet. Va en el
/// QR y en el enlace para invitar.
@override final  String? internetId;
/// Huella del certificado TLS del servidor del anfitrión vigente: va en
/// el QR (`f`) para invitar. Nula por internet o si no se conoce.
@override final  String? tlsPin;
/// Alias de la frecu por internet que dio el punto de encuentro
/// (`7KQ2X9`), para el enlace corto. Lo recibe el anfitrión y solo vale
/// en este teléfono: no viaja en JSON.
@override@JsonKey(includeFromJson: false, includeToJson: false) final  String? alias;
/// Si este teléfono la creó (es el anfitrión). Solo vale en este
/// teléfono: no viaja en JSON.
@override@JsonKey(includeFromJson: false, includeToJson: false) final  bool hosting;
/// La red de la frecu la crea el teléfono del anfitrión (la red de Frecu
/// o su zona Wi-Fi). Lo sabe cada teléfono por el `welcome`: no viaja en
/// JSON.
@override@JsonKey(includeFromJson: false, includeToJson: false) final  bool hostOwnsNetwork;
/// Este teléfono la lleva porque otro anfitrión se la pasó (o se cayó).
/// Solo vale en este teléfono: no viaja en JSON.
@override@JsonKey(includeFromJson: false, includeToJson: false) final  bool inherited;

/// Create a copy of Room
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RoomCopyWith<_Room> get copyWith => __$RoomCopyWithImpl<_Room>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RoomToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Room&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.hostAddress, hostAddress) || other.hostAddress == hostAddress)&&(identical(other.port, port) || other.port == port)&&(identical(other.accessCode, accessCode) || other.accessCode == accessCode)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.maxParticipants, maxParticipants) || other.maxParticipants == maxParticipants)&&(identical(other.note, note) || other.note == note)&&(identical(other.wifi, wifi) || other.wifi == wifi)&&(identical(other.internetId, internetId) || other.internetId == internetId)&&(identical(other.tlsPin, tlsPin) || other.tlsPin == tlsPin)&&(identical(other.alias, alias) || other.alias == alias)&&(identical(other.hosting, hosting) || other.hosting == hosting)&&(identical(other.hostOwnsNetwork, hostOwnsNetwork) || other.hostOwnsNetwork == hostOwnsNetwork)&&(identical(other.inherited, inherited) || other.inherited == inherited));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,hostAddress,port,accessCode,createdAt,maxParticipants,note,wifi,internetId,tlsPin,alias,hosting,hostOwnsNetwork,inherited);
}

@override
String toString() {
    return 'Room(id: $id, name: $name, hostAddress: $hostAddress, port: $port, accessCode: $accessCode, createdAt: $createdAt, maxParticipants: $maxParticipants, note: $note, wifi: $wifi, internetId: $internetId, tlsPin: $tlsPin, alias: $alias, hosting: $hosting, hostOwnsNetwork: $hostOwnsNetwork, inherited: $inherited)';
}


}

/// @nodoc
abstract mixin class _$RoomCopyWith<$Res> implements $RoomCopyWith<$Res> {
  factory _$RoomCopyWith(_Room value, $Res Function(_Room) _then) = __$RoomCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String hostAddress, int port, String accessCode, DateTime createdAt, int maxParticipants,@RoomNoteConverter() RoomNote? note, WifiCredentials? wifi, String? internetId, String? tlsPin,@JsonKey(includeFromJson: false, includeToJson: false) String? alias,@JsonKey(includeFromJson: false, includeToJson: false) bool hosting,@JsonKey(includeFromJson: false, includeToJson: false) bool hostOwnsNetwork,@JsonKey(includeFromJson: false, includeToJson: false) bool inherited
});


@override $RoomNoteCopyWith<$Res>? get note;@override $WifiCredentialsCopyWith<$Res>? get wifi;

}
/// @nodoc
class __$RoomCopyWithImpl<$Res>
    implements _$RoomCopyWith<$Res> {
  __$RoomCopyWithImpl(this._self, this._then);

  final _Room _self;
  final $Res Function(_Room) _then;

/// Create a copy of Room
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? hostAddress = null,Object? port = null,Object? accessCode = null,Object? createdAt = null,Object? maxParticipants = null,Object? note = freezed,Object? wifi = freezed,Object? internetId = freezed,Object? tlsPin = freezed,Object? alias = freezed,Object? hosting = null,Object? hostOwnsNetwork = null,Object? inherited = null,}) {
  return _then(_Room(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,hostAddress: null == hostAddress ? _self.hostAddress : hostAddress // ignore: cast_nullable_to_non_nullable
as String,port: null == port ? _self.port : port // ignore: cast_nullable_to_non_nullable
as int,accessCode: null == accessCode ? _self.accessCode : accessCode // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,maxParticipants: null == maxParticipants ? _self.maxParticipants : maxParticipants // ignore: cast_nullable_to_non_nullable
as int,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as RoomNote?,wifi: freezed == wifi ? _self.wifi : wifi // ignore: cast_nullable_to_non_nullable
as WifiCredentials?,internetId: freezed == internetId ? _self.internetId : internetId // ignore: cast_nullable_to_non_nullable
as String?,tlsPin: freezed == tlsPin ? _self.tlsPin : tlsPin // ignore: cast_nullable_to_non_nullable
as String?,alias: freezed == alias ? _self.alias : alias // ignore: cast_nullable_to_non_nullable
as String?,hosting: null == hosting ? _self.hosting : hosting // ignore: cast_nullable_to_non_nullable
as bool,hostOwnsNetwork: null == hostOwnsNetwork ? _self.hostOwnsNetwork : hostOwnsNetwork // ignore: cast_nullable_to_non_nullable
as bool,inherited: null == inherited ? _self.inherited : inherited // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of Room
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$RoomNoteCopyWith<$Res>? get note {
    if (_self.note == null) {
    return null;
  }

  return $RoomNoteCopyWith<$Res>(_self.note!, (value) {
    return _then(_self.copyWith(note: value));
  });
}/// Create a copy of Room
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$WifiCredentialsCopyWith<$Res>? get wifi {
    if (_self.wifi == null) {
    return null;
  }

  return $WifiCredentialsCopyWith<$Res>(_self.wifi!, (value) {
    return _then(_self.copyWith(wifi: value));
  });
}
}

// dart format on
