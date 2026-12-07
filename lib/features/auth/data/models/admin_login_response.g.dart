// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'admin_login_response.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class AdminLoginResponseAdapter extends TypeAdapter<AdminLoginResponse> {
  @override
  final int typeId = 0;

  @override
  AdminLoginResponse read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return AdminLoginResponse(
      success: fields[0] as bool?,
      status: fields[1] as bool?,
      message: (fields[2] as String?) ?? '',
      userType: fields[3] as String?,
      data: fields[4] as User?,
      token: fields[5] as String?,
      settingsAccess: fields[6] as SettingsAccess?,
      isOwner: fields[7] as bool?,
      needsBusinessSetup: fields[8] as bool?,
      autoSelectMemberId: fields[9] as int?,
    );
  }

  @override
  void write(BinaryWriter writer, AdminLoginResponse obj) {
    writer
      ..writeByte(10)
      ..writeByte(0)
      ..write(obj.success)
      ..writeByte(1)
      ..write(obj.status)
      ..writeByte(2)
      ..write(obj.message)
      ..writeByte(3)
      ..write(obj.userType)
      ..writeByte(4)
      ..write(obj.data)
      ..writeByte(5)
      ..write(obj.token)
      ..writeByte(6)
      ..write(obj.settingsAccess)
      ..writeByte(7)
      ..write(obj.isOwner)
      ..writeByte(8)
      ..write(obj.needsBusinessSetup)
      ..writeByte(9)
      ..write(obj.autoSelectMemberId);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdminLoginResponseAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
