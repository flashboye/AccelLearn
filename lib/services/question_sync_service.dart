class QuestionSyncService {

  Future<void> syncQuestions(String department, String university) async {
    try {

      final supabase = Supabase.instance.client;

      // Fetch approved question sets
      final sets = await supabase
          .from('questions')
          .select()
          .eq('approved', true)
          .eq('department', department)
          .eq('university', university);

      final setBox = await Hive.openBox('question_sets');
      final itemBox = await Hive.openBox('question_items');

      for (var set in sets) {

        final setId = set['id'];

        // ✅ Avoid duplicate downloads
        if (!setBox.containsKey(setId)) {
          await setBox.put(setId, set);
        }

        // Fetch question items for this set
        final items = await supabase
            .from('question_items')
            .select()
            .eq('question_set_id', setId)
            .order('question_number');

        for (var item in items) {

          final itemId = item['id'];

          // ✅ Avoid duplicate items
          if (!itemBox.containsKey(itemId)) {
            await itemBox.put(itemId, item);
          }
        }
      }

      print("✅ Questions synced successfully");

    } catch (e) {
      print("❌ Sync error: $e");
    }
  }
}