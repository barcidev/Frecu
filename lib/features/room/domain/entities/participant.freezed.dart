// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'participant.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Participant {

 String get id; String get displayName; bool get isHost; bool get isSpeaking; bool get isMuted; PeerConnectionState get connectionState;/// Entró por internet (por el punto de encuentro), no por la red local.
/// Lo pone el anfitrión; una app anterior no lo manda y vale `false`.
 bool get remote;/// Su teléfono es la red de la frecu (la red de Frecu o su zona Wi-Fi):
/// solo el anfitrión, y entonces la frecu no admite traspaso. Lo pone el
/// anfitrión; una app anterior no lo manda y vale `false`.
 bool get ownsNetwork;/// Entró desde el navegador (el invitado web): no entra en la sucesión,
/// así que nunca recibe la frecu. Lo pone el anfitrión según el `client`
/// de su `join`; una app anterior no lo manda y vale `false`.
 bool get web;/// Calidad del enlace de voz que mide este teléfono; es local, así que
/// no viaja en la señalización.
@JsonKey(includeFromJson: false, includeToJson: false) LinkQuality get linkQuality;
/// Create a copy of Participant
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ParticipantCopyWith<Participant> get copyWith => _$ParticipantCopyWithImpl<Participant>(this as Participant, _$identity);

  /// Serializes this Participant to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Participant;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Participant&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.isHost, _this.isHost) || other.isHost == _this.isHost)&&(identical(other.isSpeaking, _this.isSpeaking) || other.isSpeaking == _this.isSpeaking)&&(identical(other.isMuted, _this.isMuted) || other.isMuted == _this.isMuted)&&(identical(other.connectionState, _this.connectionState) || other.connectionState == _this.connectionState)&&(identical(other.remote, _this.remote) || other.remote == _this.remote)&&(identical(other.ownsNetwork, _this.ownsNetwork) || other.ownsNetwork == _this.ownsNetwork)&&(identical(other.web, _this.web) || other.web == _this.web)&&(identical(other.linkQuality, _this.linkQuality) || other.linkQuality == _this.linkQuality));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Participant;
  return Object.hash(runtimeType,_this.id,_this.displayName,_this.isHost,_this.isSpeaking,_this.isMuted,_this.connectionState,_this.remote,_this.ownsNetwork,_this.web,_this.linkQuality);
}

@override
String toString() {
  final _this = this as Participant;
  return 'Participant(id: ${_this.id}, displayName: ${_this.displayName}, isHost: ${_this.isHost}, isSpeaking: ${_this.isSpeaking}, isMuted: ${_this.isMuted}, connectionState: ${_this.connectionState}, remote: ${_this.remote}, ownsNetwork: ${_this.ownsNetwork}, web: ${_this.web}, linkQuality: ${_this.linkQuality})';
}


}

/// @nodoc
abstract mixin class $ParticipantCopyWith<$Res>  {
  factory $ParticipantCopyWith(Participant value, $Res Function(Participant) _then) = _$ParticipantCopyWithImpl;
@useResult
$Res call({
 String id, String displayName, bool isHost, bool isSpeaking, bool isMuted, PeerConnectionState connectionState, bool remote, bool ownsNetwork, bool web,@JsonKey(includeFromJson: false, includeToJson: false) LinkQuality linkQuality
});




}
/// @nodoc
class _$ParticipantCopyWithImpl<$Res>
    implements $ParticipantCopyWith<$Res> {
  _$ParticipantCopyWithImpl(this._self, this._then);

  final Participant _self;
  final $Res Function(Participant) _then;

/// Create a copy of Participant
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? displayName = null,Object? isHost = null,Object? isSpeaking = null,Object? isMuted = null,Object? connectionState = null,Object? remote = null,Object? ownsNetwork = null,Object? web = null,Object? linkQuality = null,}) {
  return _then(Participant(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,isHost: null == isHost ? _self.isHost : isHost // ignore: cast_nullable_to_non_nullable
as bool,isSpeaking: null == isSpeaking ? _self.isSpeaking : isSpeaking // ignore: cast_nullable_to_non_nullable
as bool,isMuted: null == isMuted ? _self.isMuted : isMuted // ignore: cast_nullable_to_non_nullable
as bool,connectionState: null == connectionState ? _self.connectionState : connectionState // ignore: cast_nullable_to_non_nullable
as PeerConnectionState,remote: null == remote ? _self.remote : remote // ignore: cast_nullable_to_non_nullable
as bool,ownsNetwork: null == ownsNetwork ? _self.ownsNetwork : ownsNetwork // ignore: cast_nullable_to_non_nullable
as bool,web: null == web ? _self.web : web // ignore: cast_nullable_to_non_nullable
as bool,linkQuality: null == linkQuality ? _self.linkQuality : linkQuality // ignore: cast_nullable_to_non_nullable
as LinkQuality,
  ));
}

}


/// Adds pattern-matching-related methods to [Participant].
extension ParticipantPatterns on Participant {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Participant value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Participant() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Participant value)  $default,){
final _that = this;
switch (_that) {
case _Participant():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Participant value)?  $default,){
final _that = this;
switch (_that) {
case _Participant() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String displayName,  bool isHost,  bool isSpeaking,  bool isMuted,  PeerConnectionState connectionState,  bool remote,  bool ownsNetwork,  bool web, @JsonKey(includeFromJson: false, includeToJson: false)  LinkQuality linkQuality)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Participant() when $default != null:
return $default(_that.id,_that.displayName,_that.isHost,_that.isSpeaking,_that.isMuted,_that.connectionState,_that.remote,_that.ownsNetwork,_that.web,_that.linkQuality);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String displayName,  bool isHost,  bool isSpeaking,  bool isMuted,  PeerConnectionState connectionState,  bool remote,  bool ownsNetwork,  bool web, @JsonKey(includeFromJson: false, includeToJson: false)  LinkQuality linkQuality)  $default,) {final _that = this;
switch (_that) {
case _Participant():
return $default(_that.id,_that.displayName,_that.isHost,_that.isSpeaking,_that.isMuted,_that.connectionState,_that.remote,_that.ownsNetwork,_that.web,_that.linkQuality);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String displayName,  bool isHost,  bool isSpeaking,  bool isMuted,  PeerConnectionState connectionState,  bool remote,  bool ownsNetwork,  bool web, @JsonKey(includeFromJson: false, includeToJson: false)  LinkQuality linkQuality)?  $default,) {final _that = this;
switch (_that) {
case _Participant() when $default != null:
return $default(_that.id,_that.displayName,_that.isHost,_that.isSpeaking,_that.isMuted,_that.connectionState,_that.remote,_that.ownsNetwork,_that.web,_that.linkQuality);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Participant implements Participant {
  const _Participant({required this.id, required this.displayName, this.isHost = false, this.isSpeaking = false, this.isMuted = false, this.connectionState = PeerConnectionState.connected, this.remote = false, this.ownsNetwork = false, this.web = false, @JsonKey(includeFromJson: false, includeToJson: false) this.linkQuality = LinkQuality.good});
  factory _Participant.fromJson(Map<String, dynamic> json) => _$ParticipantFromJson(json);

@override final  String id;
@override final  String displayName;
@override@JsonKey() final  bool isHost;
@override@JsonKey() final  bool isSpeaking;
@override@JsonKey() final  bool isMuted;
@override@JsonKey() final  PeerConnectionState connectionState;
/// Entró por internet (por el punto de encuentro), no por la red local.
/// Lo pone el anfitrión; una app anterior no lo manda y vale `false`.
@override@JsonKey() final  bool remote;
/// Su teléfono es la red de la frecu (la red de Frecu o su zona Wi-Fi):
/// solo el anfitrión, y entonces la frecu no admite traspaso. Lo pone el
/// anfitrión; una app anterior no lo manda y vale `false`.
@override@JsonKey() final  bool ownsNetwork;
/// Entró desde el navegador (el invitado web): no entra en la sucesión,
/// así que nunca recibe la frecu. Lo pone el anfitrión según el `client`
/// de su `join`; una app anterior no lo manda y vale `false`.
@override@JsonKey() final  bool web;
/// Calidad del enlace de voz que mide este teléfono; es local, así que
/// no viaja en la señalización.
@override@JsonKey(includeFromJson: false, includeToJson: false) final  LinkQuality linkQuality;

/// Create a copy of Participant
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ParticipantCopyWith<_Participant> get copyWith => __$ParticipantCopyWithImpl<_Participant>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ParticipantToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Participant&&(identical(other.id, id) || other.id == id)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.isHost, isHost) || other.isHost == isHost)&&(identical(other.isSpeaking, isSpeaking) || other.isSpeaking == isSpeaking)&&(identical(other.isMuted, isMuted) || other.isMuted == isMuted)&&(identical(other.connectionState, connectionState) || other.connectionState == connectionState)&&(identical(other.remote, remote) || other.remote == remote)&&(identical(other.ownsNetwork, ownsNetwork) || other.ownsNetwork == ownsNetwork)&&(identical(other.web, web) || other.web == web)&&(identical(other.linkQuality, linkQuality) || other.linkQuality == linkQuality));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,displayName,isHost,isSpeaking,isMuted,connectionState,remote,ownsNetwork,web,linkQuality);
}

@override
String toString() {
    return 'Participant(id: $id, displayName: $displayName, isHost: $isHost, isSpeaking: $isSpeaking, isMuted: $isMuted, connectionState: $connectionState, remote: $remote, ownsNetwork: $ownsNetwork, web: $web, linkQuality: $linkQuality)';
}


}

/// @nodoc
abstract mixin class _$ParticipantCopyWith<$Res> implements $ParticipantCopyWith<$Res> {
  factory _$ParticipantCopyWith(_Participant value, $Res Function(_Participant) _then) = __$ParticipantCopyWithImpl;
@override @useResult
$Res call({
 String id, String displayName, bool isHost, bool isSpeaking, bool isMuted, PeerConnectionState connectionState, bool remote, bool ownsNetwork, bool web,@JsonKey(includeFromJson: false, includeToJson: false) LinkQuality linkQuality
});




}
/// @nodoc
class __$ParticipantCopyWithImpl<$Res>
    implements _$ParticipantCopyWith<$Res> {
  __$ParticipantCopyWithImpl(this._self, this._then);

  final _Participant _self;
  final $Res Function(_Participant) _then;

/// Create a copy of Participant
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? displayName = null,Object? isHost = null,Object? isSpeaking = null,Object? isMuted = null,Object? connectionState = null,Object? remote = null,Object? ownsNetwork = null,Object? web = null,Object? linkQuality = null,}) {
  return _then(_Participant(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,isHost: null == isHost ? _self.isHost : isHost // ignore: cast_nullable_to_non_nullable
as bool,isSpeaking: null == isSpeaking ? _self.isSpeaking : isSpeaking // ignore: cast_nullable_to_non_nullable
as bool,isMuted: null == isMuted ? _self.isMuted : isMuted // ignore: cast_nullable_to_non_nullable
as bool,connectionState: null == connectionState ? _self.connectionState : connectionState // ignore: cast_nullable_to_non_nullable
as PeerConnectionState,remote: null == remote ? _self.remote : remote // ignore: cast_nullable_to_non_nullable
as bool,ownsNetwork: null == ownsNetwork ? _self.ownsNetwork : ownsNetwork // ignore: cast_nullable_to_non_nullable
as bool,web: null == web ? _self.web : web // ignore: cast_nullable_to_non_nullable
as bool,linkQuality: null == linkQuality ? _self.linkQuality : linkQuality // ignore: cast_nullable_to_non_nullable
as LinkQuality,
  ));
}


}

// dart format on
