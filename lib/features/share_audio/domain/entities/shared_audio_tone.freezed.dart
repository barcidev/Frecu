// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'shared_audio_tone.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ToneBand {

 ToneFilter get filter; double get hz; double get q; double get db;
/// Create a copy of ToneBand
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ToneBandCopyWith<ToneBand> get copyWith => _$ToneBandCopyWithImpl<ToneBand>(this as ToneBand, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ToneBand;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ToneBand&&(identical(other.filter, _this.filter) || other.filter == _this.filter)&&(identical(other.hz, _this.hz) || other.hz == _this.hz)&&(identical(other.q, _this.q) || other.q == _this.q)&&(identical(other.db, _this.db) || other.db == _this.db));
}


@override
int get hashCode {
  final _this = this as ToneBand;
  return Object.hash(runtimeType,_this.filter,_this.hz,_this.q,_this.db);
}

@override
String toString() {
  final _this = this as ToneBand;
  return 'ToneBand(filter: ${_this.filter}, hz: ${_this.hz}, q: ${_this.q}, db: ${_this.db})';
}


}

/// @nodoc
abstract mixin class $ToneBandCopyWith<$Res>  {
  factory $ToneBandCopyWith(ToneBand value, $Res Function(ToneBand) _then) = _$ToneBandCopyWithImpl;
@useResult
$Res call({
 ToneFilter filter, double hz, double q, double db
});




}
/// @nodoc
class _$ToneBandCopyWithImpl<$Res>
    implements $ToneBandCopyWith<$Res> {
  _$ToneBandCopyWithImpl(this._self, this._then);

  final ToneBand _self;
  final $Res Function(ToneBand) _then;

/// Create a copy of ToneBand
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? filter = null,Object? hz = null,Object? q = null,Object? db = null,}) {
  return _then(ToneBand(
filter: null == filter ? _self.filter : filter // ignore: cast_nullable_to_non_nullable
as ToneFilter,hz: null == hz ? _self.hz : hz // ignore: cast_nullable_to_non_nullable
as double,q: null == q ? _self.q : q // ignore: cast_nullable_to_non_nullable
as double,db: null == db ? _self.db : db // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [ToneBand].
extension ToneBandPatterns on ToneBand {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ToneBand value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ToneBand() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ToneBand value)  $default,){
final _that = this;
switch (_that) {
case _ToneBand():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ToneBand value)?  $default,){
final _that = this;
switch (_that) {
case _ToneBand() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ToneFilter filter,  double hz,  double q,  double db)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ToneBand() when $default != null:
return $default(_that.filter,_that.hz,_that.q,_that.db);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ToneFilter filter,  double hz,  double q,  double db)  $default,) {final _that = this;
switch (_that) {
case _ToneBand():
return $default(_that.filter,_that.hz,_that.q,_that.db);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ToneFilter filter,  double hz,  double q,  double db)?  $default,) {final _that = this;
switch (_that) {
case _ToneBand() when $default != null:
return $default(_that.filter,_that.hz,_that.q,_that.db);case _:
  return null;

}
}

}

/// @nodoc


class _ToneBand implements ToneBand {
  const _ToneBand({required this.filter, required this.hz, required this.q, required this.db});
  

@override final  ToneFilter filter;
@override final  double hz;
@override final  double q;
@override final  double db;

/// Create a copy of ToneBand
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ToneBandCopyWith<_ToneBand> get copyWith => __$ToneBandCopyWithImpl<_ToneBand>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ToneBand&&(identical(other.filter, filter) || other.filter == filter)&&(identical(other.hz, hz) || other.hz == hz)&&(identical(other.q, q) || other.q == q)&&(identical(other.db, db) || other.db == db));
}


@override
int get hashCode {
    return Object.hash(runtimeType,filter,hz,q,db);
}

@override
String toString() {
    return 'ToneBand(filter: $filter, hz: $hz, q: $q, db: $db)';
}


}

/// @nodoc
abstract mixin class _$ToneBandCopyWith<$Res> implements $ToneBandCopyWith<$Res> {
  factory _$ToneBandCopyWith(_ToneBand value, $Res Function(_ToneBand) _then) = __$ToneBandCopyWithImpl;
@override @useResult
$Res call({
 ToneFilter filter, double hz, double q, double db
});




}
/// @nodoc
class __$ToneBandCopyWithImpl<$Res>
    implements _$ToneBandCopyWith<$Res> {
  __$ToneBandCopyWithImpl(this._self, this._then);

  final _ToneBand _self;
  final $Res Function(_ToneBand) _then;

/// Create a copy of ToneBand
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? filter = null,Object? hz = null,Object? q = null,Object? db = null,}) {
  return _then(_ToneBand(
filter: null == filter ? _self.filter : filter // ignore: cast_nullable_to_non_nullable
as ToneFilter,hz: null == hz ? _self.hz : hz // ignore: cast_nullable_to_non_nullable
as double,q: null == q ? _self.q : q // ignore: cast_nullable_to_non_nullable
as double,db: null == db ? _self.db : db // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

/// @nodoc
mixin _$SharedAudioTone {

 double get preGainDb; List<ToneBand> get bands;
/// Create a copy of SharedAudioTone
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SharedAudioToneCopyWith<SharedAudioTone> get copyWith => _$SharedAudioToneCopyWithImpl<SharedAudioTone>(this as SharedAudioTone, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as SharedAudioTone;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SharedAudioTone&&(identical(other.preGainDb, _this.preGainDb) || other.preGainDb == _this.preGainDb)&&const DeepCollectionEquality().equals(other.bands, _this.bands));
}


@override
int get hashCode {
  final _this = this as SharedAudioTone;
  return Object.hash(runtimeType,_this.preGainDb,const DeepCollectionEquality().hash(_this.bands));
}

@override
String toString() {
  final _this = this as SharedAudioTone;
  return 'SharedAudioTone(preGainDb: ${_this.preGainDb}, bands: ${_this.bands})';
}


}

/// @nodoc
abstract mixin class $SharedAudioToneCopyWith<$Res>  {
  factory $SharedAudioToneCopyWith(SharedAudioTone value, $Res Function(SharedAudioTone) _then) = _$SharedAudioToneCopyWithImpl;
@useResult
$Res call({
 double preGainDb, List<ToneBand> bands
});




}
/// @nodoc
class _$SharedAudioToneCopyWithImpl<$Res>
    implements $SharedAudioToneCopyWith<$Res> {
  _$SharedAudioToneCopyWithImpl(this._self, this._then);

  final SharedAudioTone _self;
  final $Res Function(SharedAudioTone) _then;

/// Create a copy of SharedAudioTone
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? preGainDb = null,Object? bands = null,}) {
  return _then(SharedAudioTone(
preGainDb: null == preGainDb ? _self.preGainDb : preGainDb // ignore: cast_nullable_to_non_nullable
as double,bands: null == bands ? _self.bands : bands // ignore: cast_nullable_to_non_nullable
as List<ToneBand>,
  ));
}

}


/// Adds pattern-matching-related methods to [SharedAudioTone].
extension SharedAudioTonePatterns on SharedAudioTone {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SharedAudioTone value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SharedAudioTone() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SharedAudioTone value)  $default,){
final _that = this;
switch (_that) {
case _SharedAudioTone():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SharedAudioTone value)?  $default,){
final _that = this;
switch (_that) {
case _SharedAudioTone() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( double preGainDb,  List<ToneBand> bands)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SharedAudioTone() when $default != null:
return $default(_that.preGainDb,_that.bands);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( double preGainDb,  List<ToneBand> bands)  $default,) {final _that = this;
switch (_that) {
case _SharedAudioTone():
return $default(_that.preGainDb,_that.bands);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( double preGainDb,  List<ToneBand> bands)?  $default,) {final _that = this;
switch (_that) {
case _SharedAudioTone() when $default != null:
return $default(_that.preGainDb,_that.bands);case _:
  return null;

}
}

}

/// @nodoc


class _SharedAudioTone implements SharedAudioTone {
  const _SharedAudioTone({required this.preGainDb, required this.bands});
  

@override final  double preGainDb;
@override final  List<ToneBand> bands;

/// Create a copy of SharedAudioTone
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SharedAudioToneCopyWith<_SharedAudioTone> get copyWith => __$SharedAudioToneCopyWithImpl<_SharedAudioTone>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SharedAudioTone&&(identical(other.preGainDb, preGainDb) || other.preGainDb == preGainDb)&&const DeepCollectionEquality().equals(other.bands, bands));
}


@override
int get hashCode {
    return Object.hash(runtimeType,preGainDb,const DeepCollectionEquality().hash(bands));
}

@override
String toString() {
    return 'SharedAudioTone(preGainDb: $preGainDb, bands: $bands)';
}


}

/// @nodoc
abstract mixin class _$SharedAudioToneCopyWith<$Res> implements $SharedAudioToneCopyWith<$Res> {
  factory _$SharedAudioToneCopyWith(_SharedAudioTone value, $Res Function(_SharedAudioTone) _then) = __$SharedAudioToneCopyWithImpl;
@override @useResult
$Res call({
 double preGainDb, List<ToneBand> bands
});




}
/// @nodoc
class __$SharedAudioToneCopyWithImpl<$Res>
    implements _$SharedAudioToneCopyWith<$Res> {
  __$SharedAudioToneCopyWithImpl(this._self, this._then);

  final _SharedAudioTone _self;
  final $Res Function(_SharedAudioTone) _then;

/// Create a copy of SharedAudioTone
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? preGainDb = null,Object? bands = null,}) {
  return _then(_SharedAudioTone(
preGainDb: null == preGainDb ? _self.preGainDb : preGainDb // ignore: cast_nullable_to_non_nullable
as double,bands: null == bands ? _self.bands : bands // ignore: cast_nullable_to_non_nullable
as List<ToneBand>,
  ));
}


}

// dart format on
