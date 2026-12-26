import 'package:family_guard/core/storage/user_preferences.dart';

/// Người cần gọi khi khẩn cấp. Người đầu danh sách là liên hệ khẩn cấp chính.
class PriorityContact {
  const PriorityContact({
    this.name = '',
    this.relationship = '',
    this.phone = '',
  });

  factory PriorityContact.fromJson(Map<String, dynamic> json) {
    return PriorityContact(
      name: json['name']?.toString() ?? '',
      relationship: json['relationship']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
    );
  }

  final String name;
  final String relationship;
  final String phone;

  Map<String, dynamic> toJson() => {
    'name': name,
    'relationship': relationship,
    'phone': phone,
  };

  PriorityContact copyWith({
    String? name,
    String? relationship,
    String? phone,
  }) {
    return PriorityContact(
      name: name ?? this.name,
      relationship: relationship ?? this.relationship,
      phone: phone ?? this.phone,
    );
  }
}

class PriorityContactStore {
  const PriorityContactStore._();

  static Future<List<PriorityContact>> load() async {
    await UserPreferences.instance.load();
    return UserPreferences.instance
        .list(PrefKeys.priorityContacts)
        .map(PriorityContact.fromJson)
        .toList();
  }

  static Future<bool> save(List<PriorityContact> contacts) {
    return UserPreferences.instance.set(
      PrefKeys.priorityContacts,
      contacts.map((contact) => contact.toJson()).toList(),
    );
  }
}
