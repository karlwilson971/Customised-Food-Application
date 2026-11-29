import 'package:flutter/foundation.dart';

enum AppRole {
  customer('User'),
  cloudKitchen('Kitchen'),
  operations('AI Ops');

  const AppRole(this.label);

  final String label;
}

@immutable
class UserAccount {
  const UserAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.deliveryAddress = '',
    this.kitchenId,
  });

  final String id;
  final String name;
  final String email;
  final AppRole role;
  final String deliveryAddress;
  final String? kitchenId;

  UserAccount copyWith({
    String? id,
    String? name,
    String? email,
    AppRole? role,
    String? deliveryAddress,
    String? kitchenId,
  }) {
    return UserAccount(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      kitchenId: kitchenId ?? this.kitchenId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role.name,
        'deliveryAddress': deliveryAddress,
        'kitchenId': kitchenId,
      };

  factory UserAccount.fromJson(Map<String, dynamic> json) {
    return UserAccount(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      role: AppRole.values.firstWhere(
        (r) => r.name == json['role'],
        orElse: () => AppRole.customer,
      ),
      deliveryAddress: (json['deliveryAddress'] as String?) ?? '',
      kitchenId: json['kitchenId'] as String?,
    );
  }
}
