// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'account.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AccountPro {

 ProPlan get plan; ProStore get store; DateTime get expiresAt;
/// Create a copy of AccountPro
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AccountProCopyWith<AccountPro> get copyWith => _$AccountProCopyWithImpl<AccountPro>(this as AccountPro, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AccountPro;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AccountPro&&(identical(other.plan, _this.plan) || other.plan == _this.plan)&&(identical(other.store, _this.store) || other.store == _this.store)&&(identical(other.expiresAt, _this.expiresAt) || other.expiresAt == _this.expiresAt));
}


@override
int get hashCode {
  final _this = this as AccountPro;
  return Object.hash(runtimeType,_this.plan,_this.store,_this.expiresAt);
}

@override
String toString() {
  final _this = this as AccountPro;
  return 'AccountPro(plan: ${_this.plan}, store: ${_this.store}, expiresAt: ${_this.expiresAt})';
}


}

/// @nodoc
abstract mixin class $AccountProCopyWith<$Res>  {
  factory $AccountProCopyWith(AccountPro value, $Res Function(AccountPro) _then) = _$AccountProCopyWithImpl;
@useResult
$Res call({
 ProPlan plan, ProStore store, DateTime expiresAt
});




}
/// @nodoc
class _$AccountProCopyWithImpl<$Res>
    implements $AccountProCopyWith<$Res> {
  _$AccountProCopyWithImpl(this._self, this._then);

  final AccountPro _self;
  final $Res Function(AccountPro) _then;

/// Create a copy of AccountPro
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? plan = null,Object? store = null,Object? expiresAt = null,}) {
  return _then(AccountPro(
plan: null == plan ? _self.plan : plan // ignore: cast_nullable_to_non_nullable
as ProPlan,store: null == store ? _self.store : store // ignore: cast_nullable_to_non_nullable
as ProStore,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [AccountPro].
extension AccountProPatterns on AccountPro {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AccountPro value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AccountPro() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AccountPro value)  $default,){
final _that = this;
switch (_that) {
case _AccountPro():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AccountPro value)?  $default,){
final _that = this;
switch (_that) {
case _AccountPro() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ProPlan plan,  ProStore store,  DateTime expiresAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AccountPro() when $default != null:
return $default(_that.plan,_that.store,_that.expiresAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ProPlan plan,  ProStore store,  DateTime expiresAt)  $default,) {final _that = this;
switch (_that) {
case _AccountPro():
return $default(_that.plan,_that.store,_that.expiresAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ProPlan plan,  ProStore store,  DateTime expiresAt)?  $default,) {final _that = this;
switch (_that) {
case _AccountPro() when $default != null:
return $default(_that.plan,_that.store,_that.expiresAt);case _:
  return null;

}
}

}

/// @nodoc


class _AccountPro extends AccountPro {
  const _AccountPro({required this.plan, required this.store, required this.expiresAt}): super._();
  

@override final  ProPlan plan;
@override final  ProStore store;
@override final  DateTime expiresAt;

/// Create a copy of AccountPro
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AccountProCopyWith<_AccountPro> get copyWith => __$AccountProCopyWithImpl<_AccountPro>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AccountPro&&(identical(other.plan, plan) || other.plan == plan)&&(identical(other.store, store) || other.store == store)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,plan,store,expiresAt);
}

@override
String toString() {
    return 'AccountPro(plan: $plan, store: $store, expiresAt: $expiresAt)';
}


}

/// @nodoc
abstract mixin class _$AccountProCopyWith<$Res> implements $AccountProCopyWith<$Res> {
  factory _$AccountProCopyWith(_AccountPro value, $Res Function(_AccountPro) _then) = __$AccountProCopyWithImpl;
@override @useResult
$Res call({
 ProPlan plan, ProStore store, DateTime expiresAt
});




}
/// @nodoc
class __$AccountProCopyWithImpl<$Res>
    implements _$AccountProCopyWith<$Res> {
  __$AccountProCopyWithImpl(this._self, this._then);

  final _AccountPro _self;
  final $Res Function(_AccountPro) _then;

/// Create a copy of AccountPro
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? plan = null,Object? store = null,Object? expiresAt = null,}) {
  return _then(_AccountPro(
plan: null == plan ? _self.plan : plan // ignore: cast_nullable_to_non_nullable
as ProPlan,store: null == store ? _self.store : store // ignore: cast_nullable_to_non_nullable
as ProStore,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

/// @nodoc
mixin _$Account {

 String get id; AuthProvider get provider; String? get email; String? get name; AccountPro? get pro;/// UUID que liga las compras a esta cuenta: va como `appAccountToken`
/// (App Store) y `obfuscatedAccountId` (Google Play) al comprar. Nulo en
/// la copia guardada por versiones anteriores, hasta leer la cuenta.
 String? get storeToken;
/// Create a copy of Account
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AccountCopyWith<Account> get copyWith => _$AccountCopyWithImpl<Account>(this as Account, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Account;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Account&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.provider, _this.provider) || other.provider == _this.provider)&&(identical(other.email, _this.email) || other.email == _this.email)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.pro, _this.pro) || other.pro == _this.pro)&&(identical(other.storeToken, _this.storeToken) || other.storeToken == _this.storeToken));
}


@override
int get hashCode {
  final _this = this as Account;
  return Object.hash(runtimeType,_this.id,_this.provider,_this.email,_this.name,_this.pro,_this.storeToken);
}

@override
String toString() {
  final _this = this as Account;
  return 'Account(id: ${_this.id}, provider: ${_this.provider}, email: ${_this.email}, name: ${_this.name}, pro: ${_this.pro}, storeToken: ${_this.storeToken})';
}


}

/// @nodoc
abstract mixin class $AccountCopyWith<$Res>  {
  factory $AccountCopyWith(Account value, $Res Function(Account) _then) = _$AccountCopyWithImpl;
@useResult
$Res call({
 String id, AuthProvider provider, String? email, String? name, AccountPro? pro, String? storeToken
});


$AccountProCopyWith<$Res>? get pro;

}
/// @nodoc
class _$AccountCopyWithImpl<$Res>
    implements $AccountCopyWith<$Res> {
  _$AccountCopyWithImpl(this._self, this._then);

  final Account _self;
  final $Res Function(Account) _then;

/// Create a copy of Account
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? provider = null,Object? email = freezed,Object? name = freezed,Object? pro = freezed,Object? storeToken = freezed,}) {
  return _then(Account(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,provider: null == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as AuthProvider,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,pro: freezed == pro ? _self.pro : pro // ignore: cast_nullable_to_non_nullable
as AccountPro?,storeToken: freezed == storeToken ? _self.storeToken : storeToken // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}
/// Create a copy of Account
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AccountProCopyWith<$Res>? get pro {
    if (_self.pro == null) {
    return null;
  }

  return $AccountProCopyWith<$Res>(_self.pro!, (value) {
    return _then(_self.copyWith(pro: value));
  });
}
}


/// Adds pattern-matching-related methods to [Account].
extension AccountPatterns on Account {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Account value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Account() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Account value)  $default,){
final _that = this;
switch (_that) {
case _Account():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Account value)?  $default,){
final _that = this;
switch (_that) {
case _Account() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  AuthProvider provider,  String? email,  String? name,  AccountPro? pro,  String? storeToken)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Account() when $default != null:
return $default(_that.id,_that.provider,_that.email,_that.name,_that.pro,_that.storeToken);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  AuthProvider provider,  String? email,  String? name,  AccountPro? pro,  String? storeToken)  $default,) {final _that = this;
switch (_that) {
case _Account():
return $default(_that.id,_that.provider,_that.email,_that.name,_that.pro,_that.storeToken);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  AuthProvider provider,  String? email,  String? name,  AccountPro? pro,  String? storeToken)?  $default,) {final _that = this;
switch (_that) {
case _Account() when $default != null:
return $default(_that.id,_that.provider,_that.email,_that.name,_that.pro,_that.storeToken);case _:
  return null;

}
}

}

/// @nodoc


class _Account extends Account {
  const _Account({required this.id, required this.provider, this.email, this.name, this.pro, this.storeToken}): super._();
  

@override final  String id;
@override final  AuthProvider provider;
@override final  String? email;
@override final  String? name;
@override final  AccountPro? pro;
/// UUID que liga las compras a esta cuenta: va como `appAccountToken`
/// (App Store) y `obfuscatedAccountId` (Google Play) al comprar. Nulo en
/// la copia guardada por versiones anteriores, hasta leer la cuenta.
@override final  String? storeToken;

/// Create a copy of Account
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AccountCopyWith<_Account> get copyWith => __$AccountCopyWithImpl<_Account>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Account&&(identical(other.id, id) || other.id == id)&&(identical(other.provider, provider) || other.provider == provider)&&(identical(other.email, email) || other.email == email)&&(identical(other.name, name) || other.name == name)&&(identical(other.pro, pro) || other.pro == pro)&&(identical(other.storeToken, storeToken) || other.storeToken == storeToken));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,provider,email,name,pro,storeToken);
}

@override
String toString() {
    return 'Account(id: $id, provider: $provider, email: $email, name: $name, pro: $pro, storeToken: $storeToken)';
}


}

/// @nodoc
abstract mixin class _$AccountCopyWith<$Res> implements $AccountCopyWith<$Res> {
  factory _$AccountCopyWith(_Account value, $Res Function(_Account) _then) = __$AccountCopyWithImpl;
@override @useResult
$Res call({
 String id, AuthProvider provider, String? email, String? name, AccountPro? pro, String? storeToken
});


@override $AccountProCopyWith<$Res>? get pro;

}
/// @nodoc
class __$AccountCopyWithImpl<$Res>
    implements _$AccountCopyWith<$Res> {
  __$AccountCopyWithImpl(this._self, this._then);

  final _Account _self;
  final $Res Function(_Account) _then;

/// Create a copy of Account
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? provider = null,Object? email = freezed,Object? name = freezed,Object? pro = freezed,Object? storeToken = freezed,}) {
  return _then(_Account(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,provider: null == provider ? _self.provider : provider // ignore: cast_nullable_to_non_nullable
as AuthProvider,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,name: freezed == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String?,pro: freezed == pro ? _self.pro : pro // ignore: cast_nullable_to_non_nullable
as AccountPro?,storeToken: freezed == storeToken ? _self.storeToken : storeToken // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

/// Create a copy of Account
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AccountProCopyWith<$Res>? get pro {
    if (_self.pro == null) {
    return null;
  }

  return $AccountProCopyWith<$Res>(_self.pro!, (value) {
    return _then(_self.copyWith(pro: value));
  });
}
}

// dart format on
