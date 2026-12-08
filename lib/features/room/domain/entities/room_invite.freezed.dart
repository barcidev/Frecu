// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'room_invite.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$RoomInvite {

 String get host; int get port; String get roomId; String get accessCode;/// Nota musical de la frecu; nula si la invitación no la trae.
@RoomNoteConverter() RoomNote? get note;/// Nombre de la frecu; nulo si la invitación no lo trae (QR anteriores).
 String? get name;/// Red de la frecu que creó el anfitrión; nula si la invitación no la
/// trae (la red es la de siempre).
 WifiCredentials? get wifi;/// Id de la frecu en el punto de encuentro, si se abrió por internet
/// (`x`). Con él, [host] y [port] pueden venir vacíos: se entra por
/// internet.
 String? get internetId;/// Huella del certificado TLS del servidor del anfitrión (`f`, SHA-256
/// en base64url sin relleno): quien se une solo acepta ese certificado.
/// Nula si la invitación no la trae (por internet, o sin red local).
 String? get pin;
/// Create a copy of RoomInvite
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RoomInviteCopyWith<RoomInvite> get copyWith => _$RoomInviteCopyWithImpl<RoomInvite>(this as RoomInvite, _$identity);

  /// Serializes this RoomInvite to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as RoomInvite;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RoomInvite&&(identical(other.host, _this.host) || other.host == _this.host)&&(identical(other.port, _this.port) || other.port == _this.port)&&(identical(other.roomId, _this.roomId) || other.roomId == _this.roomId)&&(identical(other.accessCode, _this.accessCode) || other.accessCode == _this.accessCode)&&(identical(other.note, _this.note) || other.note == _this.note)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.wifi, _this.wifi) || other.wifi == _this.wifi)&&(identical(other.internetId, _this.internetId) || other.internetId == _this.internetId)&&(identical(other.pin, _this.pin) || other.pin == _this.pin));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as RoomInvite;
  return Object.hash(runtimeType,_this.host,_this.port,_this.roomId,_this.accessCode,_this.note,_this.name,_this.wifi,_this.internetId,_this.pin);
}

@override
String toString() {
  final _this = this as RoomInvite;
  return 'RoomInvite(host: ${_this.host}, port: ${_this.port}, roomId: ${_this.roomId}, accessCode: ${_this.accessCode}, note: ${_this.note}, name: ${_this.name}, wifi: ${_this.wifi}, internetId: ${_this.internetId}, pin: ${_this.pin})';
}


}

/// @nodoc
abstract mixin class $RoomInviteCopyWith<$Res>  {
  factory $RoomInviteCopyWith(RoomInvite value, $Res Function(RoomInvite) _then) = _$RoomInviteCopyWithImpl;
@useResult
$Res call({
 String host, int port, String roomId, String accessCode,@RoomNoteConverter() RoomNote? note, String? name, WifiCredentials? wifi, String? internetId, String? pin
});


$RoomNoteCopyWith<$Res>? get note;$WifiCredentialsCopyWith<$Res>? get wifi;

}
/// @nodoc
class _$RoomInviteCopyWithImpl<$Res>
    implements $RoomInviteCopyWith<$Res> {
  _$RoomInviteCopyWithImpl(this._self, this._then);

  final RoomInvite _self;
  final $Res Function(RoomInvite) _then;

/// Create a copy of RoomInvite
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? host = null,Object? port = null,Object? roomId = null,Object? accessCode = null,Object? note = freezed,Object? name = freezed,Object? wifi = freezed,Object? internetId = freezed,Object? pin = freezed,}) {
  return _then(RoomInvite(
host: null == host ? _self.host : host // ignore: cast_nullable_to_non_nullable
as String,port: null == port ? _self.port : port // ignore: cast_nullable_to_non_nullable
as int,roomId: null == roomId ? _self.roomId : roomId // ignore: cast_nullable_to_non_nullable
as String,accessCode: null == accessCode ? _self.accessCode : accessCode // ignore: cast_nullable_to_non_nullable
as String,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as RoomNote?,name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,wifi: freezed == wifi ? _self.wifi : wifi // ignore: cast_nullable_to_non_nullable
as WifiCredentials?,internetId: freezed == internetId ? _self.internetId : internetId // ignore: cast_nullable_to_non_nullable
as String?,pin: freezed == pin ? _self.pin : pin // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}
/// Create a copy of RoomInvite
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
}/// Create a copy of RoomInvite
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


/// Adds pattern-matching-related methods to [RoomInvite].
extension RoomInvitePatterns on RoomInvite {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RoomInvite value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RoomInvite() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RoomInvite value)  $default,){
final _that = this;
switch (_that) {
case _RoomInvite():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RoomInvite value)?  $default,){
final _that = this;
switch (_that) {
case _RoomInvite() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String host,  int port,  String roomId,  String accessCode, @RoomNoteConverter()  RoomNote? note,  String? name,  WifiCredentials? wifi,  String? internetId,  String? pin)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RoomInvite() when $default != null:
return $default(_that.host,_that.port,_that.roomId,_that.accessCode,_that.note,_that.name,_that.wifi,_that.internetId,_that.pin);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String host,  int port,  String roomId,  String accessCode, @RoomNoteConverter()  RoomNote? note,  String? name,  WifiCredentials? wifi,  String? internetId,  String? pin)  $default,) {final _that = this;
switch (_that) {
case _RoomInvite():
return $default(_that.host,_that.port,_that.roomId,_that.accessCode,_that.note,_that.name,_that.wifi,_that.internetId,_that.pin);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String host,  int port,  String roomId,  String accessCode, @RoomNoteConverter()  RoomNote? note,  String? name,  WifiCredentials? wifi,  String? internetId,  String? pin)?  $default,) {final _that = this;
switch (_that) {
case _RoomInvite() when $default != null:
return $default(_that.host,_that.port,_that.roomId,_that.accessCode,_that.note,_that.name,_that.wifi,_that.internetId,_that.pin);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RoomInvite implements RoomInvite {
  const _RoomInvite({required this.host, required this.port, required this.roomId, required this.accessCode, @RoomNoteConverter() this.note, this.name, this.wifi, this.internetId, this.pin});
  factory _RoomInvite.fromJson(Map<String, dynamic> json) => _$RoomInviteFromJson(json);

@override final  String host;
@override final  int port;
@override final  String roomId;
@override final  String accessCode;
/// Nota musical de la frecu; nula si la invitación no la trae.
@override@RoomNoteConverter() final  RoomNote? note;
/// Nombre de la frecu; nulo si la invitación no lo trae (QR anteriores).
@override final  String? name;
/// Red de la frecu que creó el anfitrión; nula si la invitación no la
/// trae (la red es la de siempre).
@override final  WifiCredentials? wifi;
/// Id de la frecu en el punto de encuentro, si se abrió por internet
/// (`x`). Con él, [host] y [port] pueden venir vacíos: se entra por
/// internet.
@override final  String? internetId;
/// Huella del certificado TLS del servidor del anfitrión (`f`, SHA-256
/// en base64url sin relleno): quien se une solo acepta ese certificado.
/// Nula si la invitación no la trae (por internet, o sin red local).
@override final  String? pin;

/// Create a copy of RoomInvite
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RoomInviteCopyWith<_RoomInvite> get copyWith => __$RoomInviteCopyWithImpl<_RoomInvite>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RoomInviteToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _RoomInvite&&(identical(other.host, host) || other.host == host)&&(identical(other.port, port) || other.port == port)&&(identical(other.roomId, roomId) || other.roomId == roomId)&&(identical(other.accessCode, accessCode) || other.accessCode == accessCode)&&(identical(other.note, note) || other.note == note)&&(identical(other.name, name) || other.name == name)&&(identical(other.wifi, wifi) || other.wifi == wifi)&&(identical(other.internetId, internetId) || other.internetId == internetId)&&(identical(other.pin, pin) || other.pin == pin));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,host,port,roomId,accessCode,note,name,wifi,internetId,pin);
}

@override
String toString() {
    return 'RoomInvite(host: $host, port: $port, roomId: $roomId, accessCode: $accessCode, note: $note, name: $name, wifi: $wifi, internetId: $internetId, pin: $pin)';
}


}

/// @nodoc
abstract mixin class _$RoomInviteCopyWith<$Res> implements $RoomInviteCopyWith<$Res> {
  factory _$RoomInviteCopyWith(_RoomInvite value, $Res Function(_RoomInvite) _then) = __$RoomInviteCopyWithImpl;
@override @useResult
$Res call({
 String host, int port, String roomId, String accessCode,@RoomNoteConverter() RoomNote? note, String? name, WifiCredentials? wifi, String? internetId, String? pin
});


@override $RoomNoteCopyWith<$Res>? get note;@override $WifiCredentialsCopyWith<$Res>? get wifi;

}
/// @nodoc
class __$RoomInviteCopyWithImpl<$Res>
    implements _$RoomInviteCopyWith<$Res> {
  __$RoomInviteCopyWithImpl(this._self, this._then);

  final _RoomInvite _self;
  final $Res Function(_RoomInvite) _then;

/// Create a copy of RoomInvite
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? host = null,Object? port = null,Object? roomId = null,Object? accessCode = null,Object? note = freezed,Object? name = freezed,Object? wifi = freezed,Object? internetId = freezed,Object? pin = freezed,}) {
  return _then(_RoomInvite(
host: null == host ? _self.host : host // ignore: cast_nullable_to_non_nullable
as String,port: null == port ? _self.port : port // ignore: cast_nullable_to_non_nullable
as int,roomId: null == roomId ? _self.roomId : roomId // ignore: cast_nullable_to_non_nullable
as String,accessCode: null == accessCode ? _self.accessCode : accessCode // ignore: cast_nullable_to_non_nullable
as String,note: freezed == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as RoomNote?,name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,wifi: freezed == wifi ? _self.wifi : wifi // ignore: cast_nullable_to_non_nullable
as WifiCredentials?,internetId: freezed == internetId ? _self.internetId : internetId // ignore: cast_nullable_to_non_nullable
as String?,pin: freezed == pin ? _self.pin : pin // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

/// Create a copy of RoomInvite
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
}/// Create a copy of RoomInvite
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
