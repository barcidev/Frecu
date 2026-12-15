// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'store_update.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$StoreUpdate {

/// Hay una versión nueva (o una inmediata a medias).
 bool get available;/// La tienda permite la actualización inmediata.
 bool get immediateAllowed;/// La tienda permite la actualización flexible.
 bool get flexibleAllowed;/// Una actualización flexible ya se descargó y espera instalarse.
 bool get downloaded;
/// Create a copy of StoreUpdate
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StoreUpdateCopyWith<StoreUpdate> get copyWith => _$StoreUpdateCopyWithImpl<StoreUpdate>(this as StoreUpdate, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as StoreUpdate;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StoreUpdate&&(identical(other.available, _this.available) || other.available == _this.available)&&(identical(other.immediateAllowed, _this.immediateAllowed) || other.immediateAllowed == _this.immediateAllowed)&&(identical(other.flexibleAllowed, _this.flexibleAllowed) || other.flexibleAllowed == _this.flexibleAllowed)&&(identical(other.downloaded, _this.downloaded) || other.downloaded == _this.downloaded));
}


@override
int get hashCode {
  final _this = this as StoreUpdate;
  return Object.hash(runtimeType,_this.available,_this.immediateAllowed,_this.flexibleAllowed,_this.downloaded);
}

@override
String toString() {
  final _this = this as StoreUpdate;
  return 'StoreUpdate(available: ${_this.available}, immediateAllowed: ${_this.immediateAllowed}, flexibleAllowed: ${_this.flexibleAllowed}, downloaded: ${_this.downloaded})';
}


}

/// @nodoc
abstract mixin class $StoreUpdateCopyWith<$Res>  {
  factory $StoreUpdateCopyWith(StoreUpdate value, $Res Function(StoreUpdate) _then) = _$StoreUpdateCopyWithImpl;
@useResult
$Res call({
 bool available, bool immediateAllowed, bool flexibleAllowed, bool downloaded
});




}
/// @nodoc
class _$StoreUpdateCopyWithImpl<$Res>
    implements $StoreUpdateCopyWith<$Res> {
  _$StoreUpdateCopyWithImpl(this._self, this._then);

  final StoreUpdate _self;
  final $Res Function(StoreUpdate) _then;

/// Create a copy of StoreUpdate
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? available = null,Object? immediateAllowed = null,Object? flexibleAllowed = null,Object? downloaded = null,}) {
  return _then(StoreUpdate(
available: null == available ? _self.available : available // ignore: cast_nullable_to_non_nullable
as bool,immediateAllowed: null == immediateAllowed ? _self.immediateAllowed : immediateAllowed // ignore: cast_nullable_to_non_nullable
as bool,flexibleAllowed: null == flexibleAllowed ? _self.flexibleAllowed : flexibleAllowed // ignore: cast_nullable_to_non_nullable
as bool,downloaded: null == downloaded ? _self.downloaded : downloaded // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [StoreUpdate].
extension StoreUpdatePatterns on StoreUpdate {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StoreUpdate value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StoreUpdate() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StoreUpdate value)  $default,){
final _that = this;
switch (_that) {
case _StoreUpdate():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StoreUpdate value)?  $default,){
final _that = this;
switch (_that) {
case _StoreUpdate() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool available,  bool immediateAllowed,  bool flexibleAllowed,  bool downloaded)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StoreUpdate() when $default != null:
return $default(_that.available,_that.immediateAllowed,_that.flexibleAllowed,_that.downloaded);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool available,  bool immediateAllowed,  bool flexibleAllowed,  bool downloaded)  $default,) {final _that = this;
switch (_that) {
case _StoreUpdate():
return $default(_that.available,_that.immediateAllowed,_that.flexibleAllowed,_that.downloaded);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool available,  bool immediateAllowed,  bool flexibleAllowed,  bool downloaded)?  $default,) {final _that = this;
switch (_that) {
case _StoreUpdate() when $default != null:
return $default(_that.available,_that.immediateAllowed,_that.flexibleAllowed,_that.downloaded);case _:
  return null;

}
}

}

/// @nodoc


class _StoreUpdate implements StoreUpdate {
  const _StoreUpdate({this.available = false, this.immediateAllowed = false, this.flexibleAllowed = false, this.downloaded = false});
  

/// Hay una versión nueva (o una inmediata a medias).
@override@JsonKey() final  bool available;
/// La tienda permite la actualización inmediata.
@override@JsonKey() final  bool immediateAllowed;
/// La tienda permite la actualización flexible.
@override@JsonKey() final  bool flexibleAllowed;
/// Una actualización flexible ya se descargó y espera instalarse.
@override@JsonKey() final  bool downloaded;

/// Create a copy of StoreUpdate
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StoreUpdateCopyWith<_StoreUpdate> get copyWith => __$StoreUpdateCopyWithImpl<_StoreUpdate>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _StoreUpdate&&(identical(other.available, available) || other.available == available)&&(identical(other.immediateAllowed, immediateAllowed) || other.immediateAllowed == immediateAllowed)&&(identical(other.flexibleAllowed, flexibleAllowed) || other.flexibleAllowed == flexibleAllowed)&&(identical(other.downloaded, downloaded) || other.downloaded == downloaded));
}


@override
int get hashCode {
    return Object.hash(runtimeType,available,immediateAllowed,flexibleAllowed,downloaded);
}

@override
String toString() {
    return 'StoreUpdate(available: $available, immediateAllowed: $immediateAllowed, flexibleAllowed: $flexibleAllowed, downloaded: $downloaded)';
}


}

/// @nodoc
abstract mixin class _$StoreUpdateCopyWith<$Res> implements $StoreUpdateCopyWith<$Res> {
  factory _$StoreUpdateCopyWith(_StoreUpdate value, $Res Function(_StoreUpdate) _then) = __$StoreUpdateCopyWithImpl;
@override @useResult
$Res call({
 bool available, bool immediateAllowed, bool flexibleAllowed, bool downloaded
});




}
/// @nodoc
class __$StoreUpdateCopyWithImpl<$Res>
    implements _$StoreUpdateCopyWith<$Res> {
  __$StoreUpdateCopyWithImpl(this._self, this._then);

  final _StoreUpdate _self;
  final $Res Function(_StoreUpdate) _then;

/// Create a copy of StoreUpdate
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? available = null,Object? immediateAllowed = null,Object? flexibleAllowed = null,Object? downloaded = null,}) {
  return _then(_StoreUpdate(
available: null == available ? _self.available : available // ignore: cast_nullable_to_non_nullable
as bool,immediateAllowed: null == immediateAllowed ? _self.immediateAllowed : immediateAllowed // ignore: cast_nullable_to_non_nullable
as bool,flexibleAllowed: null == flexibleAllowed ? _self.flexibleAllowed : flexibleAllowed // ignore: cast_nullable_to_non_nullable
as bool,downloaded: null == downloaded ? _self.downloaded : downloaded // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
