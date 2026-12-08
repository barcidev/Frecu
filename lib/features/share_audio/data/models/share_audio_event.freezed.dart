// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'share_audio_event.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ShareAudioEvent {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ShareAudioEvent);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ShareAudioEvent()';
}


}

/// @nodoc
class $ShareAudioEventCopyWith<$Res>  {
$ShareAudioEventCopyWith(ShareAudioEvent _, $Res Function(ShareAudioEvent) __);
}


/// Adds pattern-matching-related methods to [ShareAudioEvent].
extension ShareAudioEventPatterns on ShareAudioEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( ShareAudioIceEvent value)?  ice,TResult Function( ShareAudioLevelEvent value)?  level,TResult Function( ShareAudioStoppedEvent value)?  stopped,required TResult orElse(),}){
final _that = this;
switch (_that) {
case ShareAudioIceEvent() when ice != null:
return ice(_that);case ShareAudioLevelEvent() when level != null:
return level(_that);case ShareAudioStoppedEvent() when stopped != null:
return stopped(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( ShareAudioIceEvent value)  ice,required TResult Function( ShareAudioLevelEvent value)  level,required TResult Function( ShareAudioStoppedEvent value)  stopped,}){
final _that = this;
switch (_that) {
case ShareAudioIceEvent():
return ice(_that);case ShareAudioLevelEvent():
return level(_that);case ShareAudioStoppedEvent():
return stopped(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( ShareAudioIceEvent value)?  ice,TResult? Function( ShareAudioLevelEvent value)?  level,TResult? Function( ShareAudioStoppedEvent value)?  stopped,}){
final _that = this;
switch (_that) {
case ShareAudioIceEvent() when ice != null:
return ice(_that);case ShareAudioLevelEvent() when level != null:
return level(_that);case ShareAudioStoppedEvent() when stopped != null:
return stopped(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String peerId,  String candidate,  String? sdpMid,  int? sdpMLineIndex)?  ice,TResult Function( double value)?  level,TResult Function()?  stopped,required TResult orElse(),}) {final _that = this;
switch (_that) {
case ShareAudioIceEvent() when ice != null:
return ice(_that.peerId,_that.candidate,_that.sdpMid,_that.sdpMLineIndex);case ShareAudioLevelEvent() when level != null:
return level(_that.value);case ShareAudioStoppedEvent() when stopped != null:
return stopped();case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String peerId,  String candidate,  String? sdpMid,  int? sdpMLineIndex)  ice,required TResult Function( double value)  level,required TResult Function()  stopped,}) {final _that = this;
switch (_that) {
case ShareAudioIceEvent():
return ice(_that.peerId,_that.candidate,_that.sdpMid,_that.sdpMLineIndex);case ShareAudioLevelEvent():
return level(_that.value);case ShareAudioStoppedEvent():
return stopped();}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String peerId,  String candidate,  String? sdpMid,  int? sdpMLineIndex)?  ice,TResult? Function( double value)?  level,TResult? Function()?  stopped,}) {final _that = this;
switch (_that) {
case ShareAudioIceEvent() when ice != null:
return ice(_that.peerId,_that.candidate,_that.sdpMid,_that.sdpMLineIndex);case ShareAudioLevelEvent() when level != null:
return level(_that.value);case ShareAudioStoppedEvent() when stopped != null:
return stopped();case _:
  return null;

}
}

}

/// @nodoc


class ShareAudioIceEvent implements ShareAudioEvent {
  const ShareAudioIceEvent({required this.peerId, required this.candidate, this.sdpMid, this.sdpMLineIndex});
  

 final  String peerId;
 final  String candidate;
 final  String? sdpMid;
 final  int? sdpMLineIndex;

/// Create a copy of ShareAudioEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShareAudioIceEventCopyWith<ShareAudioIceEvent> get copyWith => _$ShareAudioIceEventCopyWithImpl<ShareAudioIceEvent>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ShareAudioIceEvent&&(identical(other.peerId, peerId) || other.peerId == peerId)&&(identical(other.candidate, candidate) || other.candidate == candidate)&&(identical(other.sdpMid, sdpMid) || other.sdpMid == sdpMid)&&(identical(other.sdpMLineIndex, sdpMLineIndex) || other.sdpMLineIndex == sdpMLineIndex));
}


@override
int get hashCode {
    return Object.hash(runtimeType,peerId,candidate,sdpMid,sdpMLineIndex);
}

@override
String toString() {
    return 'ShareAudioEvent.ice(peerId: $peerId, candidate: $candidate, sdpMid: $sdpMid, sdpMLineIndex: $sdpMLineIndex)';
}


}

/// @nodoc
abstract mixin class $ShareAudioIceEventCopyWith<$Res> implements $ShareAudioEventCopyWith<$Res> {
  factory $ShareAudioIceEventCopyWith(ShareAudioIceEvent value, $Res Function(ShareAudioIceEvent) _then) = _$ShareAudioIceEventCopyWithImpl;
@useResult
$Res call({
 String peerId, String candidate, String? sdpMid, int? sdpMLineIndex
});




}
/// @nodoc
class _$ShareAudioIceEventCopyWithImpl<$Res>
    implements $ShareAudioIceEventCopyWith<$Res> {
  _$ShareAudioIceEventCopyWithImpl(this._self, this._then);

  final ShareAudioIceEvent _self;
  final $Res Function(ShareAudioIceEvent) _then;

/// Create a copy of ShareAudioEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? peerId = null,Object? candidate = null,Object? sdpMid = freezed,Object? sdpMLineIndex = freezed,}) {
  return _then(ShareAudioIceEvent(
peerId: null == peerId ? _self.peerId : peerId // ignore: cast_nullable_to_non_nullable
as String,candidate: null == candidate ? _self.candidate : candidate // ignore: cast_nullable_to_non_nullable
as String,sdpMid: freezed == sdpMid ? _self.sdpMid : sdpMid // ignore: cast_nullable_to_non_nullable
as String?,sdpMLineIndex: freezed == sdpMLineIndex ? _self.sdpMLineIndex : sdpMLineIndex // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

/// @nodoc


class ShareAudioLevelEvent implements ShareAudioEvent {
  const ShareAudioLevelEvent(this.value);
  

 final  double value;

/// Create a copy of ShareAudioEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShareAudioLevelEventCopyWith<ShareAudioLevelEvent> get copyWith => _$ShareAudioLevelEventCopyWithImpl<ShareAudioLevelEvent>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ShareAudioLevelEvent&&(identical(other.value, value) || other.value == value));
}


@override
int get hashCode {
    return Object.hash(runtimeType,value);
}

@override
String toString() {
    return 'ShareAudioEvent.level(value: $value)';
}


}

/// @nodoc
abstract mixin class $ShareAudioLevelEventCopyWith<$Res> implements $ShareAudioEventCopyWith<$Res> {
  factory $ShareAudioLevelEventCopyWith(ShareAudioLevelEvent value, $Res Function(ShareAudioLevelEvent) _then) = _$ShareAudioLevelEventCopyWithImpl;
@useResult
$Res call({
 double value
});




}
/// @nodoc
class _$ShareAudioLevelEventCopyWithImpl<$Res>
    implements $ShareAudioLevelEventCopyWith<$Res> {
  _$ShareAudioLevelEventCopyWithImpl(this._self, this._then);

  final ShareAudioLevelEvent _self;
  final $Res Function(ShareAudioLevelEvent) _then;

/// Create a copy of ShareAudioEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = null,}) {
  return _then(ShareAudioLevelEvent(
null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

/// @nodoc


class ShareAudioStoppedEvent implements ShareAudioEvent {
  const ShareAudioStoppedEvent();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ShareAudioStoppedEvent);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ShareAudioEvent.stopped()';
}


}




// dart format on
