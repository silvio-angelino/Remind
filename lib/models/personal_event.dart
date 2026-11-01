class PersonalEvent {
  final String id;
  final String name;
  final String? assignment;
  final DateTime date;
  final String repetition;

  PersonalEvent({
    required this.id,
    required this.name,
    this.assignment,
    required this.date,
    required this.repetition,
  });
}
