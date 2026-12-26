import 'package:family_guard/core/di/app_dependencies.dart';
import 'package:family_guard/core/widgets/app_back_header.dart';
import 'package:family_guard/features/priority_contacts/data/priority_contact.dart';
import 'package:family_guard/features/tracking/data/member_tracking_loader.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class PriorityContactsScreen extends StatefulWidget {
  const PriorityContactsScreen({super.key, this.openEditor = false});

  /// Mở luôn khung thêm liên hệ khi vào màn hình.
  final bool openEditor;

  @override
  State<PriorityContactsScreen> createState() => _PriorityContactsScreenState();
}

class _PriorityContactsScreenState extends State<PriorityContactsScreen> {
  List<PriorityContact>? _contacts;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final contacts = await PriorityContactStore.load();
    if (!mounted) {
      return;
    }
    setState(() => _contacts = contacts);
    if (widget.openEditor) {
      await _edit();
    }
  }

  Future<void> _save(List<PriorityContact> contacts, String message) async {
    final saved = await PriorityContactStore.save(contacts);
    if (!mounted) {
      return;
    }
    if (saved) {
      setState(() => _contacts = contacts);
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(saved ? message : 'Chưa lưu được. Vui lòng thử lại.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _edit([int? index]) async {
    final contacts = [...?_contacts];
    final result = await showModalBottomSheet<PriorityContact>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (_) =>
          _ContactEditor(initial: index == null ? null : contacts[index]),
    );
    if (result == null || !mounted) {
      return;
    }
    if (index == null) {
      contacts.add(result);
    } else {
      contacts[index] = result;
    }
    await _save(contacts, 'Đã lưu ${result.name}.');
  }

  Future<void> _remove(int index) async {
    final contacts = [...?_contacts];
    final contact = contacts[index];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa liên hệ'),
        content: Text('Xóa ${contact.name} khỏi danh sách ưu tiên?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      contacts.removeAt(index);
      await _save(contacts, 'Đã xóa ${contact.name}.');
    }
  }

  Future<void> _makeFirst(int index) async {
    final contacts = [...?_contacts];
    final contact = contacts.removeAt(index);
    contacts.insert(0, contact);
    await _save(contacts, '${contact.name} là liên hệ khẩn cấp chính.');
  }

  @override
  Widget build(BuildContext context) {
    final contacts = _contacts;
    return Scaffold(
      backgroundColor: const Color(0xFFF0F8F7),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: contacts == null ? null : _edit,
        backgroundColor: const Color(0xFF00ACB2),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Thêm liên hệ'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const AppBackHeaderBar(title: 'Liên hệ ưu tiên'),
            Expanded(
              child: contacts == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                      children: [
                        if (contacts.isEmpty) ...[
                          const SizedBox(height: 72),
                          const CircleAvatar(
                            radius: 40,
                            backgroundColor: Color(0xFFDDF3F3),
                            child: Icon(
                              Icons.contact_phone_rounded,
                              size: 36,
                              color: Color(0xFF00ACB2),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Chưa có liên hệ nào',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.beVietnamPro(
                              color: const Color(0xFF0C1D1A),
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Text(
                          contacts.isEmpty
                              ? 'Hãy thêm người cần gọi trước tiên khi có '
                                    'chuyện khẩn cấp.'
                              : 'Người đầu tiên là liên hệ khẩn cấp chính, cũng '
                                    'hiện trong Thông tin cá nhân.',
                          textAlign: contacts.isEmpty
                              ? TextAlign.center
                              : TextAlign.start,
                          style: GoogleFonts.beVietnamPro(
                            color: const Color(0xFF638888),
                            fontSize: 14,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        for (var i = 0; i < contacts.length; i++)
                          _buildTile(contacts[i], i),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTile(PriorityContact contact, int index) {
    final details = [
      contact.relationship,
      contact.phone,
    ].where((value) => value.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: () => _edit(index),
          contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          leading: CircleAvatar(
            backgroundColor: const Color(0xFFE0F5F5),
            foregroundColor: const Color(0xFF007F84),
            child: Text('${index + 1}'),
          ),
          title: Text(
            contact.name.isEmpty ? 'Chưa có tên' : contact.name,
            style: GoogleFonts.beVietnamPro(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(details.isEmpty ? 'Chưa có số điện thoại' : details),
          trailing: PopupMenuButton<VoidCallback>(
            tooltip: 'Tùy chọn',
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              if (index > 0)
                PopupMenuItem(
                  value: () => _makeFirst(index),
                  child: const Text('Đặt làm liên hệ chính'),
                ),
              PopupMenuItem(
                value: () => _edit(index),
                child: const Text('Sửa'),
              ),
              PopupMenuItem(
                value: () => _remove(index),
                child: const Text('Xóa'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactEditor extends StatefulWidget {
  const _ContactEditor({this.initial});

  final PriorityContact? initial;

  @override
  State<_ContactEditor> createState() => _ContactEditorState();
}

class _ContactEditorState extends State<_ContactEditor> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name);
  late final _relationship = TextEditingController(
    text: widget.initial?.relationship,
  );
  late final _phone = TextEditingController(text: widget.initial?.phone);
  List<PriorityContact> _family = const [];

  @override
  void initState() {
    super.initState();
    if (widget.initial == null) {
      _loadFamily();
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _relationship.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _loadFamily() async {
    try {
      final relationships = await AppDependencies.instance
          .getRelationshipsUseCase();
      if (!mounted) {
        return;
      }
      setState(() {
        _family = [
          for (final item in relationships)
            if (item.processing == 'xacnhan')
              PriorityContact(
                name: MemberTrackingLoader.nameOf(item.relationUser),
                relationship: MemberTrackingLoader.relationLabel(
                  item.relationType,
                ),
                phone: item.relationUser?.phone ?? '',
              ),
        ];
      });
    } catch (_) {
      // Không có gợi ý thì người dùng vẫn nhập tay được.
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    Navigator.pop(
      context,
      PriorityContact(
        name: _name.text.trim(),
        relationship: _relationship.text.trim(),
        phone: _phone.text.trim(),
      ),
    );
  }

  String? _validatePhone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    // Số khẩn cấp như 113, 115 cũng hợp lệ.
    return digits.length >= 3 && digits.length <= 15
        ? null
        : 'Nhập số điện thoại hợp lệ';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.initial == null ? 'Thêm liên hệ' : 'Sửa liên hệ',
                style: GoogleFonts.beVietnamPro(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (_family.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final member in _family)
                      ActionChip(
                        label: Text(member.name),
                        onPressed: () {
                          _name.text = member.name;
                          _relationship.text = member.relationship;
                          _phone.text = member.phone;
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Tên'),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'Nhập tên liên hệ' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _relationship,
                decoration: const InputDecoration(
                  labelText: 'Quan hệ (không bắt buộc)',
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Số điện thoại'),
                validator: _validatePhone,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF00ACB2),
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Lưu'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
