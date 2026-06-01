// lib/screens/profile_screen.dart
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/app_colors.dart';
import 'premium_screen.dart'; // ✅ Added import for the Premium Screen

// ─────────────────────────────────────────────
// AVATAR DEFINITIONS
// Each avatar is a large emoji with a background colour.
// No external packages needed.
// ─────────────────────────────────────────────

class _Avatar {
  final String id;
  final String emoji;
  final Color bg;
  const _Avatar(this.id, this.emoji, this.bg);
}

const List<_Avatar> _kAvatars = [
  _Avatar('owl',       '🦉', Color(0xFF6C3483)),
  _Avatar('fox',       '🦊', Color(0xFFD35400)),
  _Avatar('rocket',    '🚀', Color(0xFF1A5276)),
  _Avatar('lion',      '🦁', Color(0xFFB7950B)),
  _Avatar('panda',     '🐼', Color(0xFF2C3E50)),
  _Avatar('dolphin',   '🐬', Color(0xFF1F618D)),
  _Avatar('tiger',     '🐯', Color(0xFFCA6F1E)),
  _Avatar('penguin',   '🐧', Color(0xFF1B2631)),
  _Avatar('koala',     '🐨', Color(0xFF616A6B)),
  _Avatar('cat',       '🐱', Color(0xFF884EA0)),
  _Avatar('dog',       '🐶', Color(0xFF935116)),
  _Avatar('robot',     '🤖', Color(0xFF2E86C1)),
  _Avatar('alien',     '👽', Color(0xFF1E8449)),
  _Avatar('wizard',    '🧙', Color(0xFF6C3483)),
  _Avatar('ninja',     '🥷', Color(0xFF1C2833)),
  _Avatar('astronaut', '👨‍🚀', Color(0xFF21618C)),
  _Avatar('dragon',    '🐉', Color(0xFFB03A2E)),
  _Avatar('unicorn',   '🦄', Color(0xFFAF7AC5)),
  _Avatar('bear',      '🐻', Color(0xFF784212)),
  _Avatar('frog',      '🐸', Color(0xFF1D8348)),
  _Avatar('monkey',    '🐵', Color(0xFF7D6608)),
  _Avatar('hamster',   '🐹', Color(0xFFC0392B)),
  _Avatar('butterfly', '🦋', Color(0xFF8E44AD)),
  _Avatar('phoenix',   '🦅', Color(0xFFD4380D)),
];

_Avatar _avatarById(String? id) {
  if (id == null) return _kAvatars[0];
  return _kAvatars.firstWhere((a) => a.id == id, orElse: () => _kAvatars[0]);
}

// ─────────────────────────────────────────────
// AVATAR DISPLAY WIDGET
// ─────────────────────────────────────────────

class AvatarWidget extends StatelessWidget {
  final String? avatarId;
  final double size;
  final VoidCallback? onTap;

  const AvatarWidget({
    super.key,
    this.avatarId,
    this.size = 90,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final avatar = _avatarById(avatarId);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: avatar.bg,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withOpacity(0.4), width: 3),
          boxShadow: [
            BoxShadow(
              color: avatar.bg.withOpacity(0.4),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          avatar.emoji,
          style: TextStyle(fontSize: size * 0.48),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// AVATAR PICKER BOTTOM SHEET
// ─────────────────────────────────────────────

Future<String?> showAvatarPicker(
    BuildContext context, String? currentId) async {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AvatarPickerSheet(currentId: currentId),
  );
}

class _AvatarPickerSheet extends StatefulWidget {
  final String? currentId;
  const _AvatarPickerSheet({this.currentId});

  @override
  State<_AvatarPickerSheet> createState() => _AvatarPickerSheetState();
}

class _AvatarPickerSheetState extends State<_AvatarPickerSheet> {
  late String? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.currentId;
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final cs = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // drag handle
          Container(
            width: 40, height: 4,
            margin: const EdgeInsets.only(top: 14, bottom: 4),
            decoration: BoxDecoration(
              color: c.divider, borderRadius: BorderRadius.circular(2)),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Text('Choose your avatar',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: c.textPrimary)),
                const Spacer(),
                if (_selected != null)
                  TextButton(
                    onPressed: () => Navigator.pop(context, _selected),
                    child: Text('Done',
                        style: TextStyle(
                            color: cs.primary, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
          ),

          // Preview of selected
          if (_selected != null) ...[
            AvatarWidget(avatarId: _selected, size: 80),
            const SizedBox(height: 16),
          ],

          // Grid
          SizedBox(
            height: 320,
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: _kAvatars.length,
              itemBuilder: (_, i) {
                final av = _kAvatars[i];
                final isSelected = _selected == av.id;

                return GestureDetector(
                  onTap: () => setState(() => _selected = av.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    decoration: BoxDecoration(
                      color: av.bg,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? cs.primary : Colors.transparent,
                        width: 3,
                      ),
                      boxShadow: isSelected
                          ? [BoxShadow(
                              color: cs.primary.withOpacity(0.4),
                              blurRadius: 8)]
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(av.emoji,
                        style: const TextStyle(fontSize: 24)),
                  ),
                );
              },
            ),
          ),

          // Safe area bottom
          SizedBox(height: MediaQuery.of(context).padding.bottom + 8),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// PROFILE SCREEN
// ─────────────────────────────────────────────

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final SupabaseClient supabase = Supabase.instance.client;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _savingAvatar = false;

  String _userId = "";
  String _name = "User";
  String _email = "user@example.com";
  String _role = "student";
  String _university = "";
  String _department = "";
  bool _isPremium = false;
  DateTime? _premiumExpiry;
  String? _avatarId;

  // Stats
  int _streakDays = 0;
  int _totalPoints = 0;
  int _quizzesTaken = 0;
  double _averageScore = 0;

  final _nameController = TextEditingController();
  final _universityController = TextEditingController();
  final _departmentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _universityController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  // ✅ Navigate to Premium and refresh profile when coming back
  void _openPremiumUpgrade() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PremiumScreen()),
    ).then((_) {
      // Reload profile after returning, in case they bought it!
      _loadProfile(); 
    });
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);

    try {
      final box = await Hive.openBox('userBox');
      final statsBox = await Hive.openBox('statsBox');
      final current = supabase.auth.currentUser;

      _userId = current?.id ?? box.get('uid', defaultValue: "") as String;
      _name = (box.get('name') ?? "User").toString();
      _email = (current?.email ?? box.get('email', defaultValue: "user@example.com") as String).toString();
      _role = (box.get('role') ?? current?.appMetadata?['role'] ?? 'student').toString();
      _university = (box.get('university') ?? "").toString();
      _department = (box.get('department') ?? "").toString();
      _isPremium = box.get('isPremium', defaultValue: false) == true;
      _avatarId = box.get('avatar_id') as String?;

      _streakDays = statsBox.get('streak_days', defaultValue: 0) as int;
      _totalPoints = statsBox.get('total_points', defaultValue: 0) as int;
      _quizzesTaken = statsBox.get('quizzes_taken', defaultValue: 0) as int;
      _averageScore = (statsBox.get('average_score', defaultValue: 0.0) as num).toDouble();

      if (_userId.isNotEmpty) {
        final resp = await supabase
            .from('users')
            .select('name, email, role, university, department, is_premium, premium_expires_at, avatar_id')
            .eq('id', _userId)
            .maybeSingle();

        if (resp != null) {
          _name = (resp['name'] ?? _name).toString();
          _email = (resp['email'] ?? _email).toString();
          _role = (resp['role'] ?? _role).toString().toLowerCase();
          _university = (resp['university'] ?? _university).toString();
          _department = (resp['department'] ?? _department).toString();
          _isPremium = resp['is_premium'] == true;
          _avatarId = resp['avatar_id'] as String?;
          _premiumExpiry = resp['premium_expires_at'] != null
              ? DateTime.tryParse(resp['premium_expires_at'])
              : null;

          await box.putAll({
            'uid': _userId, 'name': _name, 'email': _email,
            'role': _role, 'university': _university,
            'department': _department, 'isPremium': _isPremium,
            'avatar_id': _avatarId,
          });
        }

        final statsResp = await supabase
            .from('user_stats')
            .select()
            .eq('user_id', _userId)
            .maybeSingle();

        if (statsResp != null) {
          _streakDays = (statsResp['streak_days'] ?? 0) as int;
          _totalPoints = (statsResp['total_points'] ?? 0) as int;
          _quizzesTaken = (statsResp['quizzes_taken'] ?? 0) as int;
          _averageScore = (statsResp['average_score'] as num?)?.toDouble() ?? 0.0;
        }
      }

      _nameController.text = _name;
      _universityController.text = _university;
      _departmentController.text = _department;
    } catch (e) {
      debugPrint("Profile load error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Showing cached profile data.")),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickAvatar() async {
    final picked = await showAvatarPicker(context, _avatarId);
    if (picked == null || picked == _avatarId) return;

    setState(() { _savingAvatar = true; _avatarId = picked; });

    try {
      await supabase
          .from('users')
          .update({'avatar_id': picked})
          .eq('id', _userId);

      final box = await Hive.openBox('userBox');
      await box.put('avatar_id', picked);
    } catch (e) {
      debugPrint("Avatar save error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Failed to save avatar.")),
        );
      }
    } finally {
      if (mounted) setState(() => _savingAvatar = false);
    }
  }

  Future<void> _openEditDialog() async {
    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(builder: (ctx, setDialogState) {
        return AlertDialog(
          title: const Text("Edit Profile"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                      labelText: "Full name", border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _universityController,
                  decoration: const InputDecoration(
                      labelText: "University", border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _departmentController,
                  decoration: const InputDecoration(
                      labelText: "Department", border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: _isSaving ? null : () => Navigator.pop(ctx),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: _isSaving
                  ? null
                  : () async {
                      final newName = _nameController.text.trim();
                      final newUniv = _universityController.text.trim();
                      final newDept = _departmentController.text.trim();
                      if (newName.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("Name cannot be empty")));
                        return;
                      }
                      setDialogState(() => _isSaving = true);
                      await _saveProfile(newName, newUniv, newDept);
                      setDialogState(() => _isSaving = false);
                      if (mounted) Navigator.pop(ctx);
                    },
              child: _isSaving
                  ? const SizedBox(width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text("Save"),
            ),
          ],
        );
      }),
    );
    await _loadProfile();
  }

  Future<void> _saveProfile(
      String name, String university, String department) async {
    if (_userId.isEmpty) return;
    setState(() => _isSaving = true);
    try {
      await supabase.from('users').update({
        'name': name,
        'university': university.trim(),
        'department': department.trim(),
      }).eq('id', _userId);

      final box = await Hive.openBox('userBox');
      await box.putAll({
        'name': name,
        'university': university.trim(),
        'department': department.trim(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("Profile updated")));
      }
    } catch (e) {
      debugPrint("Profile save error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Failed to update profile.")));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _logout() async {
    final box = await Hive.openBox('userBox');
    await box.clear();
    final statsBox = await Hive.openBox('statsBox');
    await statsBox.clear();
    await supabase.auth.signOut();
    if (mounted) Navigator.pushReplacementNamed(context, "/login");
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final roleLabel = _role.isNotEmpty
        ? _role[0].toUpperCase() + _role.substring(1)
        : 'Student';

    if (_isLoading) {
      return Scaffold(
        backgroundColor: c.pageBg,
        body: Center(child: CircularProgressIndicator(color: cs.primary)),
      );
    }

    return Scaffold(
      backgroundColor: c.pageBg,
      appBar: AppBar(
        backgroundColor: isDark ? c.surface : cs.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Profile',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: Colors.white),
            tooltip: 'Edit profile',
            onPressed: _openEditDialog,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadProfile,
        color: cs.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            children: [

              // ── Hero header ──
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: isDark ? c.surface : cs.primary,
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(28)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                child: Column(
                  children: [

                    // Avatar with camera badge
                    Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        // Avatar
                        _savingAvatar
                            ? Container(
                                width: 90, height: 90,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: const CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2),
                              )
                            : AvatarWidget(
                                avatarId: _avatarId,
                                size: 90,
                                onTap: _pickAvatar,
                              ),

                        // Camera badge
                        GestureDetector(
                          onTap: _pickAvatar,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.15),
                                  blurRadius: 6,
                                )
                              ],
                            ),
                            child: Icon(Icons.camera_alt,
                                size: 14, color: cs.primary),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    Text(_name,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(_email,
                        style:
                            const TextStyle(color: Colors.white70, fontSize: 13)),
                    const SizedBox(height: 12),

                    // Role + Premium badges
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _Badge(label: roleLabel,
                            bg: Colors.white.withOpacity(0.18),
                            textColor: Colors.white),
                        if (_isPremium) ...[
                          const SizedBox(width: 8),
                          const _Badge(
                            label: 'Premium',
                            bg: Color(0xFFF9A825),
                            textColor: Colors.black87,
                            icon: Icons.workspace_premium,
                          ),
                        ] else ...[
                          // ✅ NEW: Upgrade Badge for Non-Premium Users
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _openPremiumUpgrade,
                            child: _Badge(
                              label: 'Upgrade',
                              bg: const Color(0xFFF9A825).withOpacity(0.9),
                              textColor: Colors.black87,
                              icon: Icons.workspace_premium,
                            ),
                          ),
                        ],
                      ],
                    ),

                    if (_isPremium && _premiumExpiry != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Premium until ${_premiumExpiry!.day}/${_premiumExpiry!.month}/${_premiumExpiry!.year}',
                        style:
                            const TextStyle(color: Colors.white60, fontSize: 11),
                      ),
                    ],

                    // Change avatar hint
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: _pickAvatar,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.face_retouching_natural,
                                color: Colors.white70, size: 14),
                            SizedBox(width: 6),
                            Text('Change avatar',
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    // ── Stats ──
                    Text('Your Stats',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: c.textPrimary)),
                    const SizedBox(height: 12),

                    Row(children: [
                      _StatCard(icon: Icons.local_fire_department,
                          iconColor: Colors.deepOrange,
                          value: '$_streakDays', label: 'Day Streak'),
                      const SizedBox(width: 10),
                      _StatCard(icon: Icons.star_rounded,
                          iconColor: const Color(0xFFF9A825),
                          value: '$_totalPoints', label: 'Points'),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      _StatCard(icon: Icons.quiz_outlined,
                          iconColor: Colors.green,
                          value: '$_quizzesTaken', label: 'Quizzes'),
                      const SizedBox(width: 10),
                      _StatCard(icon: Icons.trending_up,
                          iconColor: cs.primary,
                          value: '${_averageScore.toStringAsFixed(0)}%',
                          label: 'Avg Score'),
                    ]),

                    const SizedBox(height: 24),

                    // ── Account Info ──
                    Text('Account Info',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: c.textPrimary)),
                    const SizedBox(height: 12),

                    _InfoCard(children: [
                      _InfoRow(icon: Icons.account_balance_outlined,
                          label: 'University',
                          value: _university.isNotEmpty ? _university : 'Not set'),
                      Divider(height: 1, color: c.divider),
                      _InfoRow(icon: Icons.school_outlined,
                          label: 'Department',
                          value: _department.isNotEmpty ? _department : 'Not set'),
                      Divider(height: 1, color: c.divider),
                      _InfoRow(icon: Icons.badge_outlined,
                          label: 'Role', value: roleLabel),
                      Divider(height: 1, color: c.divider),
                      _InfoRow(icon: Icons.email_outlined,
                          label: 'Email', value: _email),
                    ]),

                    const SizedBox(height: 24),

                    // ── Actions ──
                    Text('Actions',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: c.textPrimary)),
                    const SizedBox(height: 12),

                    _InfoCard(children: [
                      // ✅ NEW: Upgrade Action Row (Only visible if not premium)
                      if (!_isPremium) ...[
                        _ActionRow(
                          icon: Icons.workspace_premium,
                          label: 'Upgrade to Premium',
                          iconColor: const Color(0xFFF9A825),
                          textColor: const Color(0xFFF9A825),
                          onTap: _openPremiumUpgrade,
                        ),
                        Divider(height: 1, color: c.divider),
                      ],

                      _ActionRow(
                        icon: Icons.face_retouching_natural,
                        label: 'Change Avatar',
                        iconColor: cs.primary,
                        onTap: _pickAvatar,
                      ),
                      Divider(height: 1, color: c.divider),
                      _ActionRow(
                        icon: Icons.edit_outlined,
                        label: 'Edit Profile',
                        iconColor: cs.primary,
                        onTap: _openEditDialog,
                      ),
                    ]),

                    const SizedBox(height: 12),

                    _InfoCard(children: [
                      _ActionRow(
                        icon: Icons.logout,
                        label: 'Logout',
                        iconColor: Colors.red,
                        textColor: Colors.red,
                        onTap: _logout,
                      ),
                    ]),

                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// SHARED WIDGETS
// ─────────────────────────────────────────────

class _Badge extends StatelessWidget {
  final String label;
  final Color bg;
  final Color textColor;
  final IconData? icon;
  const _Badge({required this.label, required this.bg,
      required this.textColor, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
            color: bg, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, color: textColor, size: 13),
            const SizedBox(width: 4),
          ],
          Text(label,
              style: TextStyle(
                  color: textColor, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      );
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;
  const _StatCard({required this.icon, required this.iconColor,
      required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.divider),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: iconColor.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                    color: c.textPrimary)),
            Text(label,
                style: TextStyle(fontSize: 11, color: c.textSecondary)),
          ]),
        ]),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final List<Widget> children;
  const _InfoCard({required this.children});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.divider),
      ),
      child: Column(children: children),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(children: [
        Icon(icon, size: 18, color: cs.primary),
        const SizedBox(width: 12),
        Text(label,
            style: TextStyle(fontSize: 13, color: c.textSecondary,
                fontWeight: FontWeight.w500)),
        const Spacer(),
        Flexible(
          child: Text(value,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 13, color: c.textPrimary,
                  fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color iconColor;
  final Color? textColor;
  final VoidCallback onTap;
  const _ActionRow({required this.icon, required this.label,
      required this.iconColor, required this.onTap, this.textColor});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: 12),
          Text(label,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
                  color: textColor ?? c.textPrimary)),
          const Spacer(),
          Icon(Icons.chevron_right, size: 18, color: c.textHint),
        ]),
      ),
    );
  }
}