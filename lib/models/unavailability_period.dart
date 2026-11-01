class UnavailabilityPeriod {
  final String id;
  final DateTime startDate;
  final DateTime endDate;
  final String? note;

  const UnavailabilityPeriod({
    required this.id,
    required this.startDate,
    required this.endDate,
    this.note,
  });

  factory UnavailabilityPeriod.fromRpc(
    Map<String, dynamic> row,
  ) {
    final start =
        DateTime.tryParse(
          row['start_date']
                  ?.toString() ??
              '',
        ) ??
        DateTime.now();

    final end =
        DateTime.tryParse(
          row['end_date']
                  ?.toString() ??
              '',
        ) ??
        start;

    final rawNote =
        row['note']
                ?.toString()
                .trim() ??
            '';

    return UnavailabilityPeriod(
      id:
          row['id']
                  ?.toString() ??
              '',
      startDate:
          start,
      endDate:
          end,
      note:
          rawNote.isEmpty
              ? null
              : rawNote,
    );
  }

  bool get isSingleDay =>
      startDate.year ==
          endDate.year &&
      startDate.month ==
          endDate.month &&
      startDate.day ==
          endDate.day;

  bool contains(
    DateTime date,
  ) {
    final day =
        DateTime(
      date.year,
      date.month,
      date.day,
    );

    final start =
        DateTime(
      startDate.year,
      startDate.month,
      startDate.day,
    );

    final end =
        DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
    );

    return !day.isBefore(
          start,
        ) &&
        !day.isAfter(
          end,
        );
  }

  bool overlaps(
    DateTime start,
    DateTime end,
  ) {
    final aStart =
        DateTime(
      startDate.year,
      startDate.month,
      startDate.day,
    );

    final aEnd =
        DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
    );

    final bStart =
        DateTime(
      start.year,
      start.month,
      start.day,
    );

    final bEnd =
        DateTime(
      end.year,
      end.month,
      end.day,
    );

    return !aEnd.isBefore(
          bStart,
        ) &&
        !aStart.isAfter(
          bEnd,
        );
  }
}