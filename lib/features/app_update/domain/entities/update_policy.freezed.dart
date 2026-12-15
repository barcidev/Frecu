// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'update_policy.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$UpdatePolicy {

/// Si se ofrecen las versiones nuevas.
 bool get promptEnabled;/// `true`: actualización inmediata, que bloquea la app hasta instalarla;
/// `false`: flexible, que se puede cerrar.
 bool get forced;
/// Create a copy of UpdatePolicy
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UpdatePolicyCopyWith<UpdatePolicy> get copyWith => _$UpdatePolicyCopyWithImpl<UpdatePolicy>(this as UpdatePolicy, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as UpdatePolicy;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UpdatePolicy&&(identical(other.promptEnabled, _this.promptEnabled) || other.promptEnabled == _this.promptEnabled)&&(identical(other.forced, _this.forced) || other.forced == _this.forced));
}


@override
int get hashCode {
  final _this = this as UpdatePolicy;
  return Object.hash(runtimeType,_this.promptEnabled,_this.forced);
}

@override
String toString() {
  final _this = this as UpdatePolicy;
  return 'UpdatePolicy(promptEnabled: ${_this.promptEnabled}, forced: ${_this.forced})';
}


}

/// @nodoc
abstract mixin class $UpdatePolicyCopyWith<$Res>  {
  factory $UpdatePolicyCopyWith(UpdatePolicy value, $Res Function(UpdatePolicy) _then) = _$UpdatePolicyCopyWithImpl;
@useResult
$Res call({
 bool promptEnabled, bool forced
});




}
/// @nodoc
class _$UpdatePolicyCopyWithImpl<$Res>
    implements $UpdatePolicyCopyWith<$Res> {
  _$UpdatePolicyCopyWithImpl(this._self, this._then);

  final UpdatePolicy _self;
  final $Res Function(UpdatePolicy) _then;

/// Create a copy of UpdatePolicy
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? promptEnabled = null,Object? forced = null,}) {
  return _then(UpdatePolicy(
promptEnabled: null == promptEnabled ? _self.promptEnabled : promptEnabled // ignore: cast_nullable_to_non_nullable
as bool,forced: null == forced ? _self.forced : forced // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [UpdatePolicy].
extension UpdatePolicyPatterns on UpdatePolicy {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _UpdatePolicy value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _UpdatePolicy() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _UpdatePolicy value)  $default,){
final _that = this;
switch (_that) {
case _UpdatePolicy():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _UpdatePolicy value)?  $default,){
final _that = this;
switch (_that) {
case _UpdatePolicy() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool promptEnabled,  bool forced)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _UpdatePolicy() when $default != null:
return $default(_that.promptEnabled,_that.forced);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool promptEnabled,  bool forced)  $default,) {final _that = this;
switch (_that) {
case _UpdatePolicy():
return $default(_that.promptEnabled,_that.forced);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool promptEnabled,  bool forced)?  $default,) {final _that = this;
switch (_that) {
case _UpdatePolicy() when $default != null:
return $default(_that.promptEnabled,_that.forced);case _:
  return null;

}
}

}

/// @nodoc


class _UpdatePolicy implements UpdatePolicy {
  const _UpdatePolicy({this.promptEnabled = true, this.forced = false});
  

/// Si se ofrecen las versiones nuevas.
@override@JsonKey() final  bool promptEnabled;
/// `true`: actualización inmediata, que bloquea la app hasta instalarla;
/// `false`: flexible, que se puede cerrar.
@override@JsonKey() final  bool forced;

/// Create a copy of UpdatePolicy
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UpdatePolicyCopyWith<_UpdatePolicy> get copyWith => __$UpdatePolicyCopyWithImpl<_UpdatePolicy>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _UpdatePolicy&&(identical(other.promptEnabled, promptEnabled) || other.promptEnabled == promptEnabled)&&(identical(other.forced, forced) || other.forced == forced));
}


@override
int get hashCode {
    return Object.hash(runtimeType,promptEnabled,forced);
}

@override
String toString() {
    return 'UpdatePolicy(promptEnabled: $promptEnabled, forced: $forced)';
}


}

/// @nodoc
abstract mixin class _$UpdatePolicyCopyWith<$Res> implements $UpdatePolicyCopyWith<$Res> {
  factory _$UpdatePolicyCopyWith(_UpdatePolicy value, $Res Function(_UpdatePolicy) _then) = __$UpdatePolicyCopyWithImpl;
@override @useResult
$Res call({
 bool promptEnabled, bool forced
});




}
/// @nodoc
class __$UpdatePolicyCopyWithImpl<$Res>
    implements _$UpdatePolicyCopyWith<$Res> {
  __$UpdatePolicyCopyWithImpl(this._self, this._then);

  final _UpdatePolicy _self;
  final $Res Function(_UpdatePolicy) _then;

/// Create a copy of UpdatePolicy
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? promptEnabled = null,Object? forced = null,}) {
  return _then(_UpdatePolicy(
promptEnabled: null == promptEnabled ? _self.promptEnabled : promptEnabled // ignore: cast_nullable_to_non_nullable
as bool,forced: null == forced ? _self.forced : forced // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
