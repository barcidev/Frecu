// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'share_audio_provider.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$SharedAudioState {

/// Este teléfono puede compartir su audio (Android 10 o más).
 bool get supported;/// Quién comparte, o nulo.
 AudioShare? get share;/// Nivel de la captura propia (0..1) mientras se comparte.
 double get level;/// Personas que oyen el audio propio.
 int get listeners;/// Volumen (0..1) elegido para el audio de otra persona.
 double get volume;/// El audio de otra persona está silenciado en este teléfono.
 bool get muted;/// Se está pidiendo el permiso para compartir.
 bool get starting;
/// Create a copy of SharedAudioState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SharedAudioStateCopyWith<SharedAudioState> get copyWith => _$SharedAudioStateCopyWithImpl<SharedAudioState>(this as SharedAudioState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as SharedAudioState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SharedAudioState&&(identical(other.supported, _this.supported) || other.supported == _this.supported)&&(identical(other.share, _this.share) || other.share == _this.share)&&(identical(other.level, _this.level) || other.level == _this.level)&&(identical(other.listeners, _this.listeners) || other.listeners == _this.listeners)&&(identical(other.volume, _this.volume) || other.volume == _this.volume)&&(identical(other.muted, _this.muted) || other.muted == _this.muted)&&(identical(other.starting, _this.starting) || other.starting == _this.starting));
}


@override
int get hashCode {
  final _this = this as SharedAudioState;
  return Object.hash(runtimeType,_this.supported,_this.share,_this.level,_this.listeners,_this.volume,_this.muted,_this.starting);
}

@override
String toString() {
  final _this = this as SharedAudioState;
  return 'SharedAudioState(supported: ${_this.supported}, share: ${_this.share}, level: ${_this.level}, listeners: ${_this.listeners}, volume: ${_this.volume}, muted: ${_this.muted}, starting: ${_this.starting})';
}


}

/// @nodoc
abstract mixin class $SharedAudioStateCopyWith<$Res>  {
  factory $SharedAudioStateCopyWith(SharedAudioState value, $Res Function(SharedAudioState) _then) = _$SharedAudioStateCopyWithImpl;
@useResult
$Res call({
 bool supported, AudioShare? share, double level, int listeners, double volume, bool muted, bool starting
});


$AudioShareCopyWith<$Res>? get share;

}
/// @nodoc
class _$SharedAudioStateCopyWithImpl<$Res>
    implements $SharedAudioStateCopyWith<$Res> {
  _$SharedAudioStateCopyWithImpl(this._self, this._then);

  final SharedAudioState _self;
  final $Res Function(SharedAudioState) _then;

/// Create a copy of SharedAudioState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? supported = null,Object? share = freezed,Object? level = null,Object? listeners = null,Object? volume = null,Object? muted = null,Object? starting = null,}) {
  return _then(SharedAudioState(
supported: null == supported ? _self.supported : supported // ignore: cast_nullable_to_non_nullable
as bool,share: freezed == share ? _self.share : share // ignore: cast_nullable_to_non_nullable
as AudioShare?,level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as double,listeners: null == listeners ? _self.listeners : listeners // ignore: cast_nullable_to_non_nullable
as int,volume: null == volume ? _self.volume : volume // ignore: cast_nullable_to_non_nullable
as double,muted: null == muted ? _self.muted : muted // ignore: cast_nullable_to_non_nullable
as bool,starting: null == starting ? _self.starting : starting // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of SharedAudioState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AudioShareCopyWith<$Res>? get share {
    if (_self.share == null) {
    return null;
  }

  return $AudioShareCopyWith<$Res>(_self.share!, (value) {
    return _then(_self.copyWith(share: value));
  });
}
}


/// Adds pattern-matching-related methods to [SharedAudioState].
extension SharedAudioStatePatterns on SharedAudioState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SharedAudioState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SharedAudioState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SharedAudioState value)  $default,){
final _that = this;
switch (_that) {
case _SharedAudioState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SharedAudioState value)?  $default,){
final _that = this;
switch (_that) {
case _SharedAudioState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool supported,  AudioShare? share,  double level,  int listeners,  double volume,  bool muted,  bool starting)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SharedAudioState() when $default != null:
return $default(_that.supported,_that.share,_that.level,_that.listeners,_that.volume,_that.muted,_that.starting);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool supported,  AudioShare? share,  double level,  int listeners,  double volume,  bool muted,  bool starting)  $default,) {final _that = this;
switch (_that) {
case _SharedAudioState():
return $default(_that.supported,_that.share,_that.level,_that.listeners,_that.volume,_that.muted,_that.starting);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool supported,  AudioShare? share,  double level,  int listeners,  double volume,  bool muted,  bool starting)?  $default,) {final _that = this;
switch (_that) {
case _SharedAudioState() when $default != null:
return $default(_that.supported,_that.share,_that.level,_that.listeners,_that.volume,_that.muted,_that.starting);case _:
  return null;

}
}

}

/// @nodoc


class _SharedAudioState extends SharedAudioState {
  const _SharedAudioState({this.supported = false, this.share, this.level = 0, this.listeners = 0, this.volume = 1, this.muted = false, this.starting = false}): super._();
  

/// Este teléfono puede compartir su audio (Android 10 o más).
@override@JsonKey() final  bool supported;
/// Quién comparte, o nulo.
@override final  AudioShare? share;
/// Nivel de la captura propia (0..1) mientras se comparte.
@override@JsonKey() final  double level;
/// Personas que oyen el audio propio.
@override@JsonKey() final  int listeners;
/// Volumen (0..1) elegido para el audio de otra persona.
@override@JsonKey() final  double volume;
/// El audio de otra persona está silenciado en este teléfono.
@override@JsonKey() final  bool muted;
/// Se está pidiendo el permiso para compartir.
@override@JsonKey() final  bool starting;

/// Create a copy of SharedAudioState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SharedAudioStateCopyWith<_SharedAudioState> get copyWith => __$SharedAudioStateCopyWithImpl<_SharedAudioState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SharedAudioState&&(identical(other.supported, supported) || other.supported == supported)&&(identical(other.share, share) || other.share == share)&&(identical(other.level, level) || other.level == level)&&(identical(other.listeners, listeners) || other.listeners == listeners)&&(identical(other.volume, volume) || other.volume == volume)&&(identical(other.muted, muted) || other.muted == muted)&&(identical(other.starting, starting) || other.starting == starting));
}


@override
int get hashCode {
    return Object.hash(runtimeType,supported,share,level,listeners,volume,muted,starting);
}

@override
String toString() {
    return 'SharedAudioState(supported: $supported, share: $share, level: $level, listeners: $listeners, volume: $volume, muted: $muted, starting: $starting)';
}


}

/// @nodoc
abstract mixin class _$SharedAudioStateCopyWith<$Res> implements $SharedAudioStateCopyWith<$Res> {
  factory _$SharedAudioStateCopyWith(_SharedAudioState value, $Res Function(_SharedAudioState) _then) = __$SharedAudioStateCopyWithImpl;
@override @useResult
$Res call({
 bool supported, AudioShare? share, double level, int listeners, double volume, bool muted, bool starting
});


@override $AudioShareCopyWith<$Res>? get share;

}
/// @nodoc
class __$SharedAudioStateCopyWithImpl<$Res>
    implements _$SharedAudioStateCopyWith<$Res> {
  __$SharedAudioStateCopyWithImpl(this._self, this._then);

  final _SharedAudioState _self;
  final $Res Function(_SharedAudioState) _then;

/// Create a copy of SharedAudioState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? supported = null,Object? share = freezed,Object? level = null,Object? listeners = null,Object? volume = null,Object? muted = null,Object? starting = null,}) {
  return _then(_SharedAudioState(
supported: null == supported ? _self.supported : supported // ignore: cast_nullable_to_non_nullable
as bool,share: freezed == share ? _self.share : share // ignore: cast_nullable_to_non_nullable
as AudioShare?,level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as double,listeners: null == listeners ? _self.listeners : listeners // ignore: cast_nullable_to_non_nullable
as int,volume: null == volume ? _self.volume : volume // ignore: cast_nullable_to_non_nullable
as double,muted: null == muted ? _self.muted : muted // ignore: cast_nullable_to_non_nullable
as bool,starting: null == starting ? _self.starting : starting // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of SharedAudioState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AudioShareCopyWith<$Res>? get share {
    if (_self.share == null) {
    return null;
  }

  return $AudioShareCopyWith<$Res>(_self.share!, (value) {
    return _then(_self.copyWith(share: value));
  });
}
}

// dart format on
