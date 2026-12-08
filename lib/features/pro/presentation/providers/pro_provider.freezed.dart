// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'pro_provider.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ProState {

/// El derecho que conoce el teléfono, vigente o no.
 ProEntitlement? get entitlement;/// Planes a la venta; vacío hasta que responda la tienda.
 List<ProOffer> get offers;/// La tienda no respondió con los planes.
 bool get offersFailed;/// Hay una compra o restauración en curso.
 bool get busy;
/// Create a copy of ProState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProStateCopyWith<ProState> get copyWith => _$ProStateCopyWithImpl<ProState>(this as ProState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ProState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProState&&(identical(other.entitlement, _this.entitlement) || other.entitlement == _this.entitlement)&&const DeepCollectionEquality().equals(other.offers, _this.offers)&&(identical(other.offersFailed, _this.offersFailed) || other.offersFailed == _this.offersFailed)&&(identical(other.busy, _this.busy) || other.busy == _this.busy));
}


@override
int get hashCode {
  final _this = this as ProState;
  return Object.hash(runtimeType,_this.entitlement,const DeepCollectionEquality().hash(_this.offers),_this.offersFailed,_this.busy);
}

@override
String toString() {
  final _this = this as ProState;
  return 'ProState(entitlement: ${_this.entitlement}, offers: ${_this.offers}, offersFailed: ${_this.offersFailed}, busy: ${_this.busy})';
}


}

/// @nodoc
abstract mixin class $ProStateCopyWith<$Res>  {
  factory $ProStateCopyWith(ProState value, $Res Function(ProState) _then) = _$ProStateCopyWithImpl;
@useResult
$Res call({
 ProEntitlement? entitlement, List<ProOffer> offers, bool offersFailed, bool busy
});


$ProEntitlementCopyWith<$Res>? get entitlement;

}
/// @nodoc
class _$ProStateCopyWithImpl<$Res>
    implements $ProStateCopyWith<$Res> {
  _$ProStateCopyWithImpl(this._self, this._then);

  final ProState _self;
  final $Res Function(ProState) _then;

/// Create a copy of ProState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? entitlement = freezed,Object? offers = null,Object? offersFailed = null,Object? busy = null,}) {
  return _then(ProState(
entitlement: freezed == entitlement ? _self.entitlement : entitlement // ignore: cast_nullable_to_non_nullable
as ProEntitlement?,offers: null == offers ? _self.offers : offers // ignore: cast_nullable_to_non_nullable
as List<ProOffer>,offersFailed: null == offersFailed ? _self.offersFailed : offersFailed // ignore: cast_nullable_to_non_nullable
as bool,busy: null == busy ? _self.busy : busy // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of ProState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProEntitlementCopyWith<$Res>? get entitlement {
    if (_self.entitlement == null) {
    return null;
  }

  return $ProEntitlementCopyWith<$Res>(_self.entitlement!, (value) {
    return _then(_self.copyWith(entitlement: value));
  });
}
}


/// Adds pattern-matching-related methods to [ProState].
extension ProStatePatterns on ProState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProState value)  $default,){
final _that = this;
switch (_that) {
case _ProState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProState value)?  $default,){
final _that = this;
switch (_that) {
case _ProState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ProEntitlement? entitlement,  List<ProOffer> offers,  bool offersFailed,  bool busy)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProState() when $default != null:
return $default(_that.entitlement,_that.offers,_that.offersFailed,_that.busy);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ProEntitlement? entitlement,  List<ProOffer> offers,  bool offersFailed,  bool busy)  $default,) {final _that = this;
switch (_that) {
case _ProState():
return $default(_that.entitlement,_that.offers,_that.offersFailed,_that.busy);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ProEntitlement? entitlement,  List<ProOffer> offers,  bool offersFailed,  bool busy)?  $default,) {final _that = this;
switch (_that) {
case _ProState() when $default != null:
return $default(_that.entitlement,_that.offers,_that.offersFailed,_that.busy);case _:
  return null;

}
}

}

/// @nodoc


class _ProState extends ProState {
  const _ProState({this.entitlement, this.offers = const <ProOffer>[], this.offersFailed = false, this.busy = false}): super._();
  

/// El derecho que conoce el teléfono, vigente o no.
@override final  ProEntitlement? entitlement;
/// Planes a la venta; vacío hasta que responda la tienda.
@override@JsonKey() final  List<ProOffer> offers;
/// La tienda no respondió con los planes.
@override@JsonKey() final  bool offersFailed;
/// Hay una compra o restauración en curso.
@override@JsonKey() final  bool busy;

/// Create a copy of ProState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProStateCopyWith<_ProState> get copyWith => __$ProStateCopyWithImpl<_ProState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProState&&(identical(other.entitlement, entitlement) || other.entitlement == entitlement)&&const DeepCollectionEquality().equals(other.offers, offers)&&(identical(other.offersFailed, offersFailed) || other.offersFailed == offersFailed)&&(identical(other.busy, busy) || other.busy == busy));
}


@override
int get hashCode {
    return Object.hash(runtimeType,entitlement,const DeepCollectionEquality().hash(offers),offersFailed,busy);
}

@override
String toString() {
    return 'ProState(entitlement: $entitlement, offers: $offers, offersFailed: $offersFailed, busy: $busy)';
}


}

/// @nodoc
abstract mixin class _$ProStateCopyWith<$Res> implements $ProStateCopyWith<$Res> {
  factory _$ProStateCopyWith(_ProState value, $Res Function(_ProState) _then) = __$ProStateCopyWithImpl;
@override @useResult
$Res call({
 ProEntitlement? entitlement, List<ProOffer> offers, bool offersFailed, bool busy
});


@override $ProEntitlementCopyWith<$Res>? get entitlement;

}
/// @nodoc
class __$ProStateCopyWithImpl<$Res>
    implements _$ProStateCopyWith<$Res> {
  __$ProStateCopyWithImpl(this._self, this._then);

  final _ProState _self;
  final $Res Function(_ProState) _then;

/// Create a copy of ProState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? entitlement = freezed,Object? offers = null,Object? offersFailed = null,Object? busy = null,}) {
  return _then(_ProState(
entitlement: freezed == entitlement ? _self.entitlement : entitlement // ignore: cast_nullable_to_non_nullable
as ProEntitlement?,offers: null == offers ? _self.offers : offers // ignore: cast_nullable_to_non_nullable
as List<ProOffer>,offersFailed: null == offersFailed ? _self.offersFailed : offersFailed // ignore: cast_nullable_to_non_nullable
as bool,busy: null == busy ? _self.busy : busy // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of ProState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProEntitlementCopyWith<$Res>? get entitlement {
    if (_self.entitlement == null) {
    return null;
  }

  return $ProEntitlementCopyWith<$Res>(_self.entitlement!, (value) {
    return _then(_self.copyWith(entitlement: value));
  });
}
}

// dart format on
