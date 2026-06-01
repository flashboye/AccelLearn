import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'home_screen.dart';

class SetupDepartmentScreen extends StatefulWidget {
  final String userId;
  final String role;

  const SetupDepartmentScreen({
    super.key,
    required this.userId,
    required this.role,
  });

  @override
  State<SetupDepartmentScreen> createState() =>
      _SetupDepartmentScreenState();
}

class _SetupDepartmentScreenState extends State<SetupDepartmentScreen> {
  final supabase = Supabase.instance.client;
  final TextEditingController _departmentController =
      TextEditingController();

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _checkExistingDepartment();
  }

  Future<void> _checkExistingDepartment() async {
    final box = await Hive.openBox('userBox');
    final storedDepartment = box.get('department');

    if (storedDepartment != null &&
        storedDepartment.toString().isNotEmpty) {
      _navigateToHome();
    } else {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _showBottomSheet());
    }
  }

  Future<void> _saveDepartment() async {
    final department =
        _departmentController.text.trim().toUpperCase();

    if (department.isEmpty) {
      _showDialog(
        "Missing Field",
        "Please enter your department.",
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await supabase
          .from('users')
          .update({'department': department})
          .eq('id', widget.userId);

      final box = await Hive.openBox('userBox');
      await box.put('department', department);

      _navigateToHome();
    } catch (e) {
      _showDialog("Error", e.toString());
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _navigateToHome() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => HomeScreen(role: widget.role),
      ),
      (route) => false,
    );
  }

  void _showDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              "OK",
              style: TextStyle(color: Colors.indigo),
            ),
          ),
        ],
      ),
    );
  }

  void _showBottomSheet() {
    showModalBottomSheet(
      context: context,
      isDismissible: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(25),
          topRight: Radius.circular(25),
        ),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            color: Colors.white.withOpacity(0.1),
            padding: EdgeInsets.only(
              left: 25,
              right: 25,
              top: 25,
              bottom:
                  MediaQuery.of(context).viewInsets.bottom + 25,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 50,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white54,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  "Complete Your Setup",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  "Enter your department to personalize your experience.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _departmentController,
                  textCapitalization:
                      TextCapitalization.characters,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: "DEPARTMENT",
                    labelStyle:
                        const TextStyle(color: Colors.white70),
                    filled: true,
                    fillColor:
                        Colors.white.withOpacity(0.15),
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(12),
                      borderSide:
                          const BorderSide(color: Colors.white),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Colors.indigo,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 25),
                ElevatedButton(
                  onPressed:
                      _isLoading ? null : _saveDepartment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    minimumSize:
                        const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(
                          color: Colors.white,
                        )
                      : const Text(
                          "Continue",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          Colors.black.withOpacity(0.5),
      body: const Center(
        child: Text(
          "Preparing your dashboard...",
          style: TextStyle(
            color: Colors.white70,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}
