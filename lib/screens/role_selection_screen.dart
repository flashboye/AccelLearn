import 'package:flutter/material.dart';
import 'success_screen.dart';

class RoleSelectionScreen extends StatefulWidget {
  final String userId; // ✅ receive userId from previous screen

  const RoleSelectionScreen({
    super.key,
    required this.userId,
  });

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  String selectedRole = "student"; // default role

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Select Your Role"),
        backgroundColor: Colors.indigo[900],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _roleButton("Student"),
            const SizedBox(height: 20),
            _roleButton("Staff"),
          ],
        ),
      ),
    );
  }

  Widget _roleButton(String role) {
    final bool isSelected = selectedRole == role.toLowerCase();

    return ElevatedButton(
      onPressed: () {
        setState(() {
          selectedRole = role.toLowerCase();
        });

        // Navigate to Success screen with the actual userId
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => SuccessScreen(
              role: selectedRole,
              userId: widget.userId, // ✅ correct way
            ),
          ),
        );
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: isSelected ? Colors.indigo[900] : Colors.grey[300],
        minimumSize: const Size(200, 50),
      ),
      child: Text(
        role,
        style: TextStyle(color: isSelected ? Colors.white : Colors.black),
      ),
    );
  }
}
