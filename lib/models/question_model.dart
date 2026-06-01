class QuestionModel {
  final String id;
  final String subject;
  final int year;
  final String question;
  final String answer;
  final bool approved;

  QuestionModel({
    required this.id,
    required this.subject,
    required this.year,
    required this.question,
    required this.answer,
    required this.approved,
  });

  factory QuestionModel.fromMap(Map<dynamic, dynamic> data, String id) {
    return QuestionModel(
      id: id,
      subject: data['subject'] ?? '',
      year: data['year'] ?? 0,
      question: data['question'] ?? '',
      answer: data['answer'] ?? '',
      approved: data['approved'] ?? false,
    );
  }
}
