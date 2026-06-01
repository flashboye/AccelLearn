import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UploadQuestionScreen extends StatefulWidget {
  const UploadQuestionScreen({super.key});

  @override
  State<UploadQuestionScreen> createState() => _UploadQuestionScreenState();
}

class _UploadQuestionScreenState extends State<UploadQuestionScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _yearController = TextEditingController();
  final TextEditingController _courseController = TextEditingController();
  final TextEditingController _questionController = TextEditingController();
  final TextEditingController _answerController = TextEditingController();
  bool _loading = false;

  Future<void> _uploadQuestion() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      await FirebaseFirestore.instance.collection("questions").add({
        "year": int.parse(_yearController.text.trim()),
        "course": _courseController.text.trim(),
        "question": _questionController.text.trim(),
        "answer": _answerController.text.trim(),
        "isApproved": false, // Admin must approve
        "uploaderEmail": user?.email ?? "",
        "uploaderRole": "staff",
        "createdAt": FieldValue.serverTimestamp(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Question uploaded for approval ✅")),
      );
      _formKey.currentState!.reset();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Upload failed: $e")),
      );
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Upload Question"),
        backgroundColor: Colors.deepPurple,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _yearController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Year (e.g., 2023)"),
                validator: (v) => v!.isEmpty ? "Enter year" : null,
              ),
              TextFormField(
                controller: _courseController,
                decoration: const InputDecoration(labelText: "Course Code"),
                validator: (v) => v!.isEmpty ? "Enter course code" : null,
              ),
              TextFormField(
                controller: _questionController,
                decoration: const InputDecoration(labelText: "Question"),
                maxLines: 3,
                validator: (v) => v!.isEmpty ? "Enter question" : null,
              ),
              TextFormField(
                controller: _answerController,
                decoration: const InputDecoration(labelText: "Answer"),
                maxLines: 3,
                validator: (v) => v!.isEmpty ? "Enter answer" : null,
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                icon: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Icon(Icons.cloud_upload),
                label: const Text("Upload"),
                onPressed: _loading ? null : _uploadQuestion,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
