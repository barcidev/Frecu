// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'pro_entitlement.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ProEntitlement {

 ProPlan get plan; DateTime get validUntil;
/// Create a copy of ProEntitlement
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProEntitlementCopyWith<ProEntitlement> get copyWith => _$ProEntitlementCopyWithImpl<ProEntitlement>(this as ProEntitlement, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ProEntitlement;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProEntitlement&&(identical(other.plan, _this.plan) || other.plan == _this.plan)&&(identical(other.validUntil, _this.validUntil) || other.validUntil == _this.validUntil));
}


@override
int get hashCode {
  final _this = this as ProEntitlement;
  return Object.hash(runtimeType,_this.plan,_this.validUntil);
}

@override
String toString() {
  final _this = this as ProEntitlement;
  return 'ProEntitlement(plan: ${_this.plan}, validUntil: ${_this.validUntil})';
}


}

/// @nodoc
abstract mixin class $ProEntitlementCopyWith<$Res>  {
  factory $ProEntitlementCopyWith(ProEntitlement value, $Res Function(ProEntitlement) _then) = _$ProEntitlementCopyWithImpl;
@useResult
$Res call({
 ProPlan plan, DateTime validUntil
});




}
/// @nodoc
class _$ProEntitlementCopyWithImpl<$Res>
    implements $ProEntitlementCopyWith<$Res> {
  _$ProEntitlementCopyWithImpl(this._self, this._then);

  final ProEntitlement _self;
  final $Res Function(ProEntitlement) _then;

/// Create a copy of ProEntitlement
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? plan = null,Object? validUntil = null,}) {
  return _then(ProEntitlement(
plan: null == plan ? _self.plan : plan // ignore: cast_nullable_to_non_nullable
as ProPlan,validUntil: null == validUntil ? _self.validUntil : validUntil // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [ProEntitlement].
extension ProEntitlementPatterns on ProEntitlement {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProEntitlement value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProEntitlement() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProEntitlement value)  $default,){
final _that = this;
switch (_that) {
case _ProEntitlement():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProEntitlement value)?  $default,){
final _that = this;
switch (_that) {
case _ProEntitlement() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ProPlan plan,  DateTime validUntil)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProEntitlement() when $default != null:
return $default(_that.plan,_that.validUntil);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ProPlan plan,  DateTime validUntil)  $default,) {final _that = this;
switch (_that) {
case _ProEntitlement():
return $default(_that.plan,_that.validUntil);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ProPlan plan,  DateTime validUntil)?  $default,) {final _that = this;
switch (_that) {
case _ProEntitlement() when $default != null:
return $default(_that.plan,_that.validUntil);case _:
  return null;

}
}

}

/// @nodoc


class _ProEntitlement extends ProEntitlement {
  const _ProEntitlement({required this.plan, required this.validUntil}): super._();
  

@override final  ProPlan plan;
@override final  DateTime validUntil;

/// Create a copy of ProEntitlement
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProEntitlementCopyWith<_ProEntitlement> get copyWith => __$ProEntitlementCopyWithImpl<_ProEntitlement>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProEntitlement&&(identical(other.plan, plan) || other.plan == plan)&&(identical(other.validUntil, validUntil) || other.validUntil == validUntil));
}


@override
int get hashCode {
    return Object.hash(runtimeType,plan,validUntil);
}

@override
String toString() {
    return 'ProEntitlement(plan: $plan, validUntil: $validUntil)';
}


}

/// @nodoc
abstract mixin class _$ProEntitlementCopyWith<$Res> implements $ProEntitlementCopyWith<$Res> {
  factory _$ProEntitlementCopyWith(_ProEntitlement value, $Res Function(_ProEntitlement) _then) = __$ProEntitlementCopyWithImpl;
@override @useResult
$Res call({
 ProPlan plan, DateTime validUntil
});




}
/// @nodoc
class __$ProEntitlementCopyWithImpl<$Res>
    implements _$ProEntitlementCopyWith<$Res> {
  __$ProEntitlementCopyWithImpl(this._self, this._then);

  final _ProEntitlement _self;
  final $Res Function(_ProEntitlement) _then;

/// Create a copy of ProEntitlement
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? plan = null,Object? validUntil = null,}) {
  return _then(_ProEntitlement(
plan: null == plan ? _self.plan : plan // ignore: cast_nullable_to_non_nullable
as ProPlan,validUntil: null == validUntil ? _self.validUntil : validUntil // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
