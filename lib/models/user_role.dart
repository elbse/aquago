enum UserRole { customer, owner, rider }

extension UserRoleX on UserRole {
  String get label => switch (this) {
        UserRole.customer => 'Customer',
        UserRole.owner => 'Owner',
        UserRole.rider => 'Rider',
      };

  String toJson() => switch (this) {
        UserRole.customer => 'customer',
        UserRole.owner => 'owner',
        UserRole.rider => 'rider',
      };

  static UserRole fromJson(String? value) => switch (value) {
        'owner' => UserRole.owner,
        'rider' => UserRole.rider,
        _ => UserRole.customer,
      };
}
