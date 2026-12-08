// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'preferences.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Preferences {

/// Nombre visible en las frecus; nulo si aún no se pidió.
 String? get displayName;/// Tema de la app: Auto (sigue al sistema), Claro u Oscuro.
 ThemePreference get themePreference;/// Modo de habla con el que se entra a una frecu.
 TalkMode get defaultTalkMode;/// Idioma de la app: Auto (sigue al teléfono), español o inglés.
 LocalePreference get localePreference;/// Vibrar al transmitir, cuando alguien empieza a hablar y si se pierde
/// la conexión.
 bool get vibration;/// Hablar con el botón de volumen (solo Android), apagado por defecto.
 bool get volumePtt;/// Pasar al auricular al llevarse el teléfono a la oreja.
 bool get earpieceOnRaise;/// Quitar el retumbo grave del viento y del motor del micrófono.
 bool get windFilter;/// Permitir hablar y silenciar desde los controles en pantalla bloqueada.
 bool get lockScreenControls;/// La zona Wi-Fi de este teléfono (nombre y clave) que escribió el
/// anfitrión para invitar por Bluetooth; nula si no la guardó. Solo
/// queda en este teléfono.
 WifiCredentials? get hotspot;
/// Create a copy of Preferences
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PreferencesCopyWith<Preferences> get copyWith => _$PreferencesCopyWithImpl<Preferences>(this as Preferences, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Preferences;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Preferences&&(identical(other.displayName, _this.displayName) || other.displayName == _this.displayName)&&(identical(other.themePreference, _this.themePreference) || other.themePreference == _this.themePreference)&&(identical(other.defaultTalkMode, _this.defaultTalkMode) || other.defaultTalkMode == _this.defaultTalkMode)&&(identical(other.localePreference, _this.localePreference) || other.localePreference == _this.localePreference)&&(identical(other.vibration, _this.vibration) || other.vibration == _this.vibration)&&(identical(other.volumePtt, _this.volumePtt) || other.volumePtt == _this.volumePtt)&&(identical(other.earpieceOnRaise, _this.earpieceOnRaise) || other.earpieceOnRaise == _this.earpieceOnRaise)&&(identical(other.windFilter, _this.windFilter) || other.windFilter == _this.windFilter)&&(identical(other.lockScreenControls, _this.lockScreenControls) || other.lockScreenControls == _this.lockScreenControls)&&(identical(other.hotspot, _this.hotspot) || other.hotspot == _this.hotspot));
}


@override
int get hashCode {
  final _this = this as Preferences;
  return Object.hash(runtimeType,_this.displayName,_this.themePreference,_this.defaultTalkMode,_this.localePreference,_this.vibration,_this.volumePtt,_this.earpieceOnRaise,_this.windFilter,_this.lockScreenControls,_this.hotspot);
}

@override
String toString() {
  final _this = this as Preferences;
  return 'Preferences(displayName: ${_this.displayName}, themePreference: ${_this.themePreference}, defaultTalkMode: ${_this.defaultTalkMode}, localePreference: ${_this.localePreference}, vibration: ${_this.vibration}, volumePtt: ${_this.volumePtt}, earpieceOnRaise: ${_this.earpieceOnRaise}, windFilter: ${_this.windFilter}, lockScreenControls: ${_this.lockScreenControls}, hotspot: ${_this.hotspot})';
}


}

/// @nodoc
abstract mixin class $PreferencesCopyWith<$Res>  {
  factory $PreferencesCopyWith(Preferences value, $Res Function(Preferences) _then) = _$PreferencesCopyWithImpl;
@useResult
$Res call({
 String? displayName, ThemePreference themePreference, TalkMode defaultTalkMode, LocalePreference localePreference, bool vibration, bool volumePtt, bool earpieceOnRaise, bool windFilter, bool lockScreenControls, WifiCredentials? hotspot
});


$WifiCredentialsCopyWith<$Res>? get hotspot;

}
/// @nodoc
class _$PreferencesCopyWithImpl<$Res>
    implements $PreferencesCopyWith<$Res> {
  _$PreferencesCopyWithImpl(this._self, this._then);

  final Preferences _self;
  final $Res Function(Preferences) _then;

/// Create a copy of Preferences
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? displayName = freezed,Object? themePreference = null,Object? defaultTalkMode = null,Object? localePreference = null,Object? vibration = null,Object? volumePtt = null,Object? earpieceOnRaise = null,Object? windFilter = null,Object? lockScreenControls = null,Object? hotspot = freezed,}) {
  return _then(Preferences(
displayName: freezed == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String?,themePreference: null == themePreference ? _self.themePreference : themePreference // ignore: cast_nullable_to_non_nullable
as ThemePreference,defaultTalkMode: null == defaultTalkMode ? _self.defaultTalkMode : defaultTalkMode // ignore: cast_nullable_to_non_nullable
as TalkMode,localePreference: null == localePreference ? _self.localePreference : localePreference // ignore: cast_nullable_to_non_nullable
as LocalePreference,vibration: null == vibration ? _self.vibration : vibration // ignore: cast_nullable_to_non_nullable
as bool,volumePtt: null == volumePtt ? _self.volumePtt : volumePtt // ignore: cast_nullable_to_non_nullable
as bool,earpieceOnRaise: null == earpieceOnRaise ? _self.earpieceOnRaise : earpieceOnRaise // ignore: cast_nullable_to_non_nullable
as bool,windFilter: null == windFilter ? _self.windFilter : windFilter // ignore: cast_nullable_to_non_nullable
as bool,lockScreenControls: null == lockScreenControls ? _self.lockScreenControls : lockScreenControls // ignore: cast_nullable_to_non_nullable
as bool,hotspot: freezed == hotspot ? _self.hotspot : hotspot // ignore: cast_nullable_to_non_nullable
as WifiCredentials?,
  ));
}
/// Create a copy of Preferences
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$WifiCredentialsCopyWith<$Res>? get hotspot {
    if (_self.hotspot == null) {
    return null;
  }

  return $WifiCredentialsCopyWith<$Res>(_self.hotspot!, (value) {
    return _then(_self.copyWith(hotspot: value));
  });
}
}


/// Adds pattern-matching-related methods to [Preferences].
extension PreferencesPatterns on Preferences {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Preferences value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Preferences() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Preferences value)  $default,){
final _that = this;
switch (_that) {
case _Preferences():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Preferences value)?  $default,){
final _that = this;
switch (_that) {
case _Preferences() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? displayName,  ThemePreference themePreference,  TalkMode defaultTalkMode,  LocalePreference localePreference,  bool vibration,  bool volumePtt,  bool earpieceOnRaise,  bool windFilter,  bool lockScreenControls,  WifiCredentials? hotspot)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Preferences() when $default != null:
return $default(_that.displayName,_that.themePreference,_that.defaultTalkMode,_that.localePreference,_that.vibration,_that.volumePtt,_that.earpieceOnRaise,_that.windFilter,_that.lockScreenControls,_that.hotspot);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? displayName,  ThemePreference themePreference,  TalkMode defaultTalkMode,  LocalePreference localePreference,  bool vibration,  bool volumePtt,  bool earpieceOnRaise,  bool windFilter,  bool lockScreenControls,  WifiCredentials? hotspot)  $default,) {final _that = this;
switch (_that) {
case _Preferences():
return $default(_that.displayName,_that.themePreference,_that.defaultTalkMode,_that.localePreference,_that.vibration,_that.volumePtt,_that.earpieceOnRaise,_that.windFilter,_that.lockScreenControls,_that.hotspot);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? displayName,  ThemePreference themePreference,  TalkMode defaultTalkMode,  LocalePreference localePreference,  bool vibration,  bool volumePtt,  bool earpieceOnRaise,  bool windFilter,  bool lockScreenControls,  WifiCredentials? hotspot)?  $default,) {final _that = this;
switch (_that) {
case _Preferences() when $default != null:
return $default(_that.displayName,_that.themePreference,_that.defaultTalkMode,_that.localePreference,_that.vibration,_that.volumePtt,_that.earpieceOnRaise,_that.windFilter,_that.lockScreenControls,_that.hotspot);case _:
  return null;

}
}

}

/// @nodoc


class _Preferences implements Preferences {
  const _Preferences({this.displayName, this.themePreference = ThemePreference.auto, this.defaultTalkMode = TalkMode.pushToTalk, this.localePreference = LocalePreference.auto, this.vibration = true, this.volumePtt = false, this.earpieceOnRaise = true, this.windFilter = true, this.lockScreenControls = true, this.hotspot});
  

/// Nombre visible en las frecus; nulo si aún no se pidió.
@override final  String? displayName;
/// Tema de la app: Auto (sigue al sistema), Claro u Oscuro.
@override@JsonKey() final  ThemePreference themePreference;
/// Modo de habla con el que se entra a una frecu.
@override@JsonKey() final  TalkMode defaultTalkMode;
/// Idioma de la app: Auto (sigue al teléfono), español o inglés.
@override@JsonKey() final  LocalePreference localePreference;
/// Vibrar al transmitir, cuando alguien empieza a hablar y si se pierde
/// la conexión.
@override@JsonKey() final  bool vibration;
/// Hablar con el botón de volumen (solo Android), apagado por defecto.
@override@JsonKey() final  bool volumePtt;
/// Pasar al auricular al llevarse el teléfono a la oreja.
@override@JsonKey() final  bool earpieceOnRaise;
/// Quitar el retumbo grave del viento y del motor del micrófono.
@override@JsonKey() final  bool windFilter;
/// Permitir hablar y silenciar desde los controles en pantalla bloqueada.
@override@JsonKey() final  bool lockScreenControls;
/// La zona Wi-Fi de este teléfono (nombre y clave) que escribió el
/// anfitrión para invitar por Bluetooth; nula si no la guardó. Solo
/// queda en este teléfono.
@override final  WifiCredentials? hotspot;

/// Create a copy of Preferences
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PreferencesCopyWith<_Preferences> get copyWith => __$PreferencesCopyWithImpl<_Preferences>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Preferences&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.themePreference, themePreference) || other.themePreference == themePreference)&&(identical(other.defaultTalkMode, defaultTalkMode) || other.defaultTalkMode == defaultTalkMode)&&(identical(other.localePreference, localePreference) || other.localePreference == localePreference)&&(identical(other.vibration, vibration) || other.vibration == vibration)&&(identical(other.volumePtt, volumePtt) || other.volumePtt == volumePtt)&&(identical(other.earpieceOnRaise, earpieceOnRaise) || other.earpieceOnRaise == earpieceOnRaise)&&(identical(other.windFilter, windFilter) || other.windFilter == windFilter)&&(identical(other.lockScreenControls, lockScreenControls) || other.lockScreenControls == lockScreenControls)&&(identical(other.hotspot, hotspot) || other.hotspot == hotspot));
}


@override
int get hashCode {
    return Object.hash(runtimeType,displayName,themePreference,defaultTalkMode,localePreference,vibration,volumePtt,earpieceOnRaise,windFilter,lockScreenControls,hotspot);
}

@override
String toString() {
    return 'Preferences(displayName: $displayName, themePreference: $themePreference, defaultTalkMode: $defaultTalkMode, localePreference: $localePreference, vibration: $vibration, volumePtt: $volumePtt, earpieceOnRaise: $earpieceOnRaise, windFilter: $windFilter, lockScreenControls: $lockScreenControls, hotspot: $hotspot)';
}


}

/// @nodoc
abstract mixin class _$PreferencesCopyWith<$Res> implements $PreferencesCopyWith<$Res> {
  factory _$PreferencesCopyWith(_Preferences value, $Res Function(_Preferences) _then) = __$PreferencesCopyWithImpl;
@override @useResult
$Res call({
 String? displayName, ThemePreference themePreference, TalkMode defaultTalkMode, LocalePreference localePreference, bool vibration, bool volumePtt, bool earpieceOnRaise, bool windFilter, bool lockScreenControls, WifiCredentials? hotspot
});


@override $WifiCredentialsCopyWith<$Res>? get hotspot;

}
/// @nodoc
class __$PreferencesCopyWithImpl<$Res>
    implements _$PreferencesCopyWith<$Res> {
  __$PreferencesCopyWithImpl(this._self, this._then);

  final _Preferences _self;
  final $Res Function(_Preferences) _then;

/// Create a copy of Preferences
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? displayName = freezed,Object? themePreference = null,Object? defaultTalkMode = null,Object? localePreference = null,Object? vibration = null,Object? volumePtt = null,Object? earpieceOnRaise = null,Object? windFilter = null,Object? lockScreenControls = null,Object? hotspot = freezed,}) {
  return _then(_Preferences(
displayName: freezed == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String?,themePreference: null == themePreference ? _self.themePreference : themePreference // ignore: cast_nullable_to_non_nullable
as ThemePreference,defaultTalkMode: null == defaultTalkMode ? _self.defaultTalkMode : defaultTalkMode // ignore: cast_nullable_to_non_nullable
as TalkMode,localePreference: null == localePreference ? _self.localePreference : localePreference // ignore: cast_nullable_to_non_nullable
as LocalePreference,vibration: null == vibration ? _self.vibration : vibration // ignore: cast_nullable_to_non_nullable
as bool,volumePtt: null == volumePtt ? _self.volumePtt : volumePtt // ignore: cast_nullable_to_non_nullable
as bool,earpieceOnRaise: null == earpieceOnRaise ? _self.earpieceOnRaise : earpieceOnRaise // ignore: cast_nullable_to_non_nullable
as bool,windFilter: null == windFilter ? _self.windFilter : windFilter // ignore: cast_nullable_to_non_nullable
as bool,lockScreenControls: null == lockScreenControls ? _self.lockScreenControls : lockScreenControls // ignore: cast_nullable_to_non_nullable
as bool,hotspot: freezed == hotspot ? _self.hotspot : hotspot // ignore: cast_nullable_to_non_nullable
as WifiCredentials?,
  ));
}

/// Create a copy of Preferences
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$WifiCredentialsCopyWith<$Res>? get hotspot {
    if (_self.hotspot == null) {
    return null;
  }

  return $WifiCredentialsCopyWith<$Res>(_self.hotspot!, (value) {
    return _then(_self.copyWith(hotspot: value));
  });
}
}

// dart format on
