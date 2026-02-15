// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'employee.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class EmployeeAdapter extends TypeAdapter<Employee> {
  @override
  final int typeId = 0;

  @override
  Employee read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Employee(
      id: fields[0] as String,
      name: fields[1] as String,
      email: fields[2] as String,
      phone: fields[3] as String,
      branch: fields[4] as String,
      role: fields[5] as String,
      registeredDevices: (fields[6] as List).cast<String>(),
      profileImageUrl: fields[7] as String?,
      createdAt: fields[8] as DateTime,
      isActive: fields[9] as bool,
      employeeCode: fields[10] as String?,
      basicSalary: fields[11] as double?,
      department: fields[12] as String?,
      designation: fields[13] as String?,
      joiningDate: fields[14] as DateTime?,
      permissions: (fields[15] as List?)?.cast<String>(),
      address: fields[16] as String?,
      emergencyContact: fields[17] as String?,
      bloodGroup: fields[18] as String?,
      dateOfBirth: fields[19] as DateTime?,
      gender: fields[20] as String?,
      bankAccountNumber: fields[21] as String?,
      bankName: fields[22] as String?,
      ifscCode: fields[23] as String?,
      panNumber: fields[24] as String?,
      aadharNumber: fields[25] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, Employee obj) {
    writer
      ..writeByte(26)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.email)
      ..writeByte(3)
      ..write(obj.phone)
      ..writeByte(4)
      ..write(obj.branch)
      ..writeByte(5)
      ..write(obj.role)
      ..writeByte(6)
      ..write(obj.registeredDevices)
      ..writeByte(7)
      ..write(obj.profileImageUrl)
      ..writeByte(8)
      ..write(obj.createdAt)
      ..writeByte(9)
      ..write(obj.isActive)
      ..writeByte(10)
      ..write(obj.employeeCode)
      ..writeByte(11)
      ..write(obj.basicSalary)
      ..writeByte(12)
      ..write(obj.department)
      ..writeByte(13)
      ..write(obj.designation)
      ..writeByte(14)
      ..write(obj.joiningDate)
      ..writeByte(15)
      ..write(obj.permissions)
      ..writeByte(16)
      ..write(obj.address)
      ..writeByte(17)
      ..write(obj.emergencyContact)
      ..writeByte(18)
      ..write(obj.bloodGroup)
      ..writeByte(19)
      ..write(obj.dateOfBirth)
      ..writeByte(20)
      ..write(obj.gender)
      ..writeByte(21)
      ..write(obj.bankAccountNumber)
      ..writeByte(22)
      ..write(obj.bankName)
      ..writeByte(23)
      ..write(obj.ifscCode)
      ..writeByte(24)
      ..write(obj.panNumber)
      ..writeByte(25)
      ..write(obj.aadharNumber);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmployeeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
