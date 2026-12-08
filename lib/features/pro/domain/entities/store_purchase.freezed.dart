// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'store_purchase.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$StorePurchase {

 String get productId;
/// Create a copy of StorePurchase
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StorePurchaseCopyWith<StorePurchase> get copyWith => _$StorePurchaseCopyWithImpl<StorePurchase>(this as StorePurchase, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as StorePurchase;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StorePurchase&&(identical(other.productId, _this.productId) || other.productId == _this.productId));
}


@override
int get hashCode {
  final _this = this as StorePurchase;
  return Object.hash(runtimeType,_this.productId);
}

@override
String toString() {
  final _this = this as StorePurchase;
  return 'StorePurchase(productId: ${_this.productId})';
}


}

/// @nodoc
abstract mixin class $StorePurchaseCopyWith<$Res>  {
  factory $StorePurchaseCopyWith(StorePurchase value, $Res Function(StorePurchase) _then) = _$StorePurchaseCopyWithImpl;
@useResult
$Res call({
 String productId
});




}
/// @nodoc
class _$StorePurchaseCopyWithImpl<$Res>
    implements $StorePurchaseCopyWith<$Res> {
  _$StorePurchaseCopyWithImpl(this._self, this._then);

  final StorePurchase _self;
  final $Res Function(StorePurchase) _then;

/// Create a copy of StorePurchase
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? productId = null,}) {
  return _then(_self.copyWith(
productId: null == productId ? _self.productId : productId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [StorePurchase].
extension StorePurchasePatterns on StorePurchase {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( AppStorePurchase value)?  appStore,TResult Function( PlayPurchase value)?  play,required TResult orElse(),}){
final _that = this;
switch (_that) {
case AppStorePurchase() when appStore != null:
return appStore(_that);case PlayPurchase() when play != null:
return play(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( AppStorePurchase value)  appStore,required TResult Function( PlayPurchase value)  play,}){
final _that = this;
switch (_that) {
case AppStorePurchase():
return appStore(_that);case PlayPurchase():
return play(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( AppStorePurchase value)?  appStore,TResult? Function( PlayPurchase value)?  play,}){
final _that = this;
switch (_that) {
case AppStorePurchase() when appStore != null:
return appStore(_that);case PlayPurchase() when play != null:
return play(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String productId,  String transactionId)?  appStore,TResult Function( String productId,  String purchaseToken)?  play,required TResult orElse(),}) {final _that = this;
switch (_that) {
case AppStorePurchase() when appStore != null:
return appStore(_that.productId,_that.transactionId);case PlayPurchase() when play != null:
return play(_that.productId,_that.purchaseToken);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String productId,  String transactionId)  appStore,required TResult Function( String productId,  String purchaseToken)  play,}) {final _that = this;
switch (_that) {
case AppStorePurchase():
return appStore(_that.productId,_that.transactionId);case PlayPurchase():
return play(_that.productId,_that.purchaseToken);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String productId,  String transactionId)?  appStore,TResult? Function( String productId,  String purchaseToken)?  play,}) {final _that = this;
switch (_that) {
case AppStorePurchase() when appStore != null:
return appStore(_that.productId,_that.transactionId);case PlayPurchase() when play != null:
return play(_that.productId,_that.purchaseToken);case _:
  return null;

}
}

}

/// @nodoc


class AppStorePurchase implements StorePurchase {
  const AppStorePurchase({required this.productId, required this.transactionId});
  

@override final  String productId;
 final  String transactionId;

/// Create a copy of StorePurchase
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppStorePurchaseCopyWith<AppStorePurchase> get copyWith => _$AppStorePurchaseCopyWithImpl<AppStorePurchase>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is AppStorePurchase&&(identical(other.productId, productId) || other.productId == productId)&&(identical(other.transactionId, transactionId) || other.transactionId == transactionId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,productId,transactionId);
}

@override
String toString() {
    return 'StorePurchase.appStore(productId: $productId, transactionId: $transactionId)';
}


}

/// @nodoc
abstract mixin class $AppStorePurchaseCopyWith<$Res> implements $StorePurchaseCopyWith<$Res> {
  factory $AppStorePurchaseCopyWith(AppStorePurchase value, $Res Function(AppStorePurchase) _then) = _$AppStorePurchaseCopyWithImpl;
@override @useResult
$Res call({
 String productId, String transactionId
});




}
/// @nodoc
class _$AppStorePurchaseCopyWithImpl<$Res>
    implements $AppStorePurchaseCopyWith<$Res> {
  _$AppStorePurchaseCopyWithImpl(this._self, this._then);

  final AppStorePurchase _self;
  final $Res Function(AppStorePurchase) _then;

/// Create a copy of StorePurchase
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? productId = null,Object? transactionId = null,}) {
  return _then(AppStorePurchase(
productId: null == productId ? _self.productId : productId // ignore: cast_nullable_to_non_nullable
as String,transactionId: null == transactionId ? _self.transactionId : transactionId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PlayPurchase implements StorePurchase {
  const PlayPurchase({required this.productId, required this.purchaseToken});
  

@override final  String productId;
 final  String purchaseToken;

/// Create a copy of StorePurchase
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PlayPurchaseCopyWith<PlayPurchase> get copyWith => _$PlayPurchaseCopyWithImpl<PlayPurchase>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PlayPurchase&&(identical(other.productId, productId) || other.productId == productId)&&(identical(other.purchaseToken, purchaseToken) || other.purchaseToken == purchaseToken));
}


@override
int get hashCode {
    return Object.hash(runtimeType,productId,purchaseToken);
}

@override
String toString() {
    return 'StorePurchase.play(productId: $productId, purchaseToken: $purchaseToken)';
}


}

/// @nodoc
abstract mixin class $PlayPurchaseCopyWith<$Res> implements $StorePurchaseCopyWith<$Res> {
  factory $PlayPurchaseCopyWith(PlayPurchase value, $Res Function(PlayPurchase) _then) = _$PlayPurchaseCopyWithImpl;
@override @useResult
$Res call({
 String productId, String purchaseToken
});




}
/// @nodoc
class _$PlayPurchaseCopyWithImpl<$Res>
    implements $PlayPurchaseCopyWith<$Res> {
  _$PlayPurchaseCopyWithImpl(this._self, this._then);

  final PlayPurchase _self;
  final $Res Function(PlayPurchase) _then;

/// Create a copy of StorePurchase
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? productId = null,Object? purchaseToken = null,}) {
  return _then(PlayPurchase(
productId: null == productId ? _self.productId : productId // ignore: cast_nullable_to_non_nullable
as String,purchaseToken: null == purchaseToken ? _self.purchaseToken : purchaseToken // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
