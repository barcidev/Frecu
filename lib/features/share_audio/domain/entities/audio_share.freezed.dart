// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'audio_share.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AudioShare {

 String get sharerId; bool get mine; DateTime get startedAt; DateTime? get endsAt;
/// Create a copy of AudioShare
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AudioShareCopyWith<AudioShare> get copyWith => _$AudioShareCopyWithImpl<AudioShare>(this as AudioShare, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AudioShare;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AudioShare&&(identical(other.sharerId, _this.sharerId) || other.sharerId == _this.sharerId)&&(identical(other.mine, _this.mine) || other.mine == _this.mine)&&(identical(other.startedAt, _this.startedAt) || other.startedAt == _this.startedAt)&&(identical(other.endsAt, _this.endsAt) || other.endsAt == _this.endsAt));
}


@override
int get hashCode {
  final _this = this as AudioShare;
  return Object.hash(runtimeType,_this.sharerId,_this.mine,_this.startedAt,_this.endsAt);
}

@override
String toString() {
  final _this = this as AudioShare;
  return 'AudioShare(sharerId: ${_this.sharerId}, mine: ${_this.mine}, startedAt: ${_this.startedAt}, endsAt: ${_this.endsAt})';
}


}

/// @nodoc
abstract mixin class $AudioShareCopyWith<$Res>  {
  factory $AudioShareCopyWith(AudioShare value, $Res Function(AudioShare) _then) = _$AudioShareCopyWithImpl;
@useResult
$Res call({
 String sharerId, bool mine, DateTime startedAt, DateTime? endsAt
});




}
/// @nodoc
class _$AudioShareCopyWithImpl<$Res>
    implements $AudioShareCopyWith<$Res> {
  _$AudioShareCopyWithImpl(this._self, this._then);

  final AudioShare _self;
  final $Res Function(AudioShare) _then;

/// Create a copy of AudioShare
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? sharerId = null,Object? mine = null,Object? startedAt = null,Object? endsAt = freezed,}) {
  return _then(AudioShare(
sharerId: null == sharerId ? _self.sharerId : sharerId // ignore: cast_nullable_to_non_nullable
as String,mine: null == mine ? _self.mine : mine // ignore: cast_nullable_to_non_nullable
as bool,startedAt: null == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime,endsAt: freezed == endsAt ? _self.endsAt : endsAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [AudioShare].
extension AudioSharePatterns on AudioShare {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AudioShare value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AudioShare() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AudioShare value)  $default,){
final _that = this;
switch (_that) {
case _AudioShare():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AudioShare value)?  $default,){
final _that = this;
switch (_that) {
case _AudioShare() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String sharerId,  bool mine,  DateTime startedAt,  DateTime? endsAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AudioShare() when $default != null:
return $default(_that.sharerId,_that.mine,_that.startedAt,_that.endsAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String sharerId,  bool mine,  DateTime startedAt,  DateTime? endsAt)  $default,) {final _that = this;
switch (_that) {
case _AudioShare():
return $default(_that.sharerId,_that.mine,_that.startedAt,_that.endsAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String sharerId,  bool mine,  DateTime startedAt,  DateTime? endsAt)?  $default,) {final _that = this;
switch (_that) {
case _AudioShare() when $default != null:
return $default(_that.sharerId,_that.mine,_that.startedAt,_that.endsAt);case _:
  return null;

}
}

}

/// @nodoc


class _AudioShare implements AudioShare {
  const _AudioShare({required this.sharerId, required this.mine, required this.startedAt, this.endsAt});
  

@override final  String sharerId;
@override final  bool mine;
@override final  DateTime startedAt;
@override final  DateTime? endsAt;

/// Create a copy of AudioShare
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AudioShareCopyWith<_AudioShare> get copyWith => __$AudioShareCopyWithImpl<_AudioShare>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AudioShare&&(identical(other.sharerId, sharerId) || other.sharerId == sharerId)&&(identical(other.mine, mine) || other.mine == mine)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.endsAt, endsAt) || other.endsAt == endsAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,sharerId,mine,startedAt,endsAt);
}

@override
String toString() {
    return 'AudioShare(sharerId: $sharerId, mine: $mine, startedAt: $startedAt, endsAt: $endsAt)';
}


}

/// @nodoc
abstract mixin class _$AudioShareCopyWith<$Res> implements $AudioShareCopyWith<$Res> {
  factory _$AudioShareCopyWith(_AudioShare value, $Res Function(_AudioShare) _then) = __$AudioShareCopyWithImpl;
@override @useResult
$Res call({
 String sharerId, bool mine, DateTime startedAt, DateTime? endsAt
});




}
/// @nodoc
class __$AudioShareCopyWithImpl<$Res>
    implements _$AudioShareCopyWith<$Res> {
  __$AudioShareCopyWithImpl(this._self, this._then);

  final _AudioShare _self;
  final $Res Function(_AudioShare) _then;

/// Create a copy of AudioShare
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? sharerId = null,Object? mine = null,Object? startedAt = null,Object? endsAt = freezed,}) {
  return _then(_AudioShare(
sharerId: null == sharerId ? _self.sharerId : sharerId // ignore: cast_nullable_to_non_nullable
as String,mine: null == mine ? _self.mine : mine // ignore: cast_nullable_to_non_nullable
as bool,startedAt: null == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as DateTime,endsAt: freezed == endsAt ? _self.endsAt : endsAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
