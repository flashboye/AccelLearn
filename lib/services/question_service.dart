import 'package:firebase_database/firebase_database.dart';
import '../models/question_model.dart';

class QuestionService {
  final _db = FirebaseDatabase.instance.ref();

  Future<List<QuestionModel>> fetchQuestions() async {
    final snapshot = await _db.child('questions').get();

    if (!snapshot.exists) return [];

    final data = snapshot.value as Map<dynamic, dynamic>;
    final List<QuestionModel> questions = [];

    data.forEach((key, value) {
      if (value['approved'] == true) {
        questions.add(QuestionModel.fromMap(value, key));
      }
    });

    // Sort newest first
    questions.sort((a, b) => b.year.compareTo(a.year));

    return questions;
  }
}
