// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UserAdapter extends TypeAdapter<User> {
  @override
  final int typeId = 1;

  @override
  User read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return User(
      id: fields[0] as int,
      name: fields[1] as String,
      email: fields[2] as String,
      phone: fields[3] as String,
      roleId: fields[4] as int,
      staffCategoryId: fields[5] as int?,
      staffCategoryName: fields[6] as String?,
      hospitalId: fields[7] as int?,
      globalPatientId: fields[8] as String?,
      patientRegNo: fields[9] as String?,
      image: fields[10] as String?,
      rolePermissions: (fields[11] as List?)?.cast<String>() ?? const [],
      permissions: (fields[12] as List?)?.cast<String>() ?? const [],
    );
  }

  @override
  void write(BinaryWriter writer, User obj) {
    writer
      ..writeByte(13)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.email)
      ..writeByte(3)
      ..write(obj.phone)
      ..writeByte(4)
      ..write(obj.roleId)
      ..writeByte(5)
      ..write(obj.staffCategoryId)
      ..writeByte(6)
      ..write(obj.staffCategoryName)
      ..writeByte(7)
      ..write(obj.hospitalId)
      ..writeByte(8)
      ..write(obj.globalPatientId)
      ..writeByte(9)
      ..write(obj.patientRegNo)
      ..writeByte(10)
      ..write(obj.image)
      ..writeByte(11)
      ..write(obj.rolePermissions)
      ..writeByte(12)
      ..write(obj.permissions);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
