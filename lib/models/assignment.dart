enum AssignmentStatus {
  pending,
  confirmed,
  unavailable,
}

enum AssignmentRole {
  primary,
  assistant,
}

class Assignment {
  final String id;
  final String type;
  final String? title;
  final DateTime date;
  final DateTime? endDate;
  final String time;
  final int durationMinutes;
  final String? location;
  final String? primaryName;
  final String? assistantName;
  final AssignmentRole role;

  AssignmentStatus status;
  String? note;

  Assignment({
    required this.id,
    required this.type,
    this.title,
    required this.date,
    this.endDate,
    required this.time,
    required this.durationMinutes,
    this.location,
    this.primaryName,
    String? assistantName,
    String? assistant,
    this.role = AssignmentRole.primary,
    this.status = AssignmentStatus.pending,
    this.note,
  }) : assistantName = assistantName ?? assistant;

  factory Assignment.fromRpc(
    Map<String, dynamic> row,
  ) {
    return Assignment(
      id: row['id']?.toString() ?? '',
      type: row['assignment_type']?.toString() ??
          row['type']?.toString() ??
          'Incarico',
      title: _nullableText(
        row['title'],
      ),
      date: _parseDate(
        row['assignment_date'] ??
            row['date'],
      ),
      endDate: _parseNullableDate(
        row['assignment_end_date'] ??
            row['end_date'],
      ),
      time: _timeLabel(
        row['start_time'] ??
            row['time'],
      ),
      durationMinutes: _intValue(
        row['duration_minutes'] ??
            row['durationMinutes'],
      ),
      location: _nullableText(
        row['location'],
      ),
      primaryName: _nullableText(
        row['primary_name'] ??
            row['primaryName'],
      ),
      assistantName: _nullableText(
        row['assistant_name'] ??
            row['assistantName'],
      ),
      role: _roleFromValue(
        row['my_role'] ??
            row['role'],
      ),
      status: _statusFromValue(
        row['response_status'] ??
            row['status'],
      ),
      note: _nullableText(
        row['response_note'] ??
            row['note'],
      ),
    );
  }

  bool get isCleaning {
    final text =
        _normalizedCombinedText;

    return text.contains(
          'pulizi',
        ) &&
        text.contains(
          'sala del regno',
        );
  }

  bool get isPublicWitnessing {
    final text =
        _normalizedCombinedText;

    return text.contains(
          'testimonianza pubblica',
        ) ||
        text.contains(
          'testimonianza alle scuole',
        ) ||
        text.contains(
          'testimonianza nelle scuole',
        ) ||
        text.contains(
          'testimonianza scuola',
        ) ||
        text.contains(
          'testimonianza scuole',
        );
  }

  bool get requiresConfirmation {
    // Tutti gli incarichi devono poter essere confermati,
    // tranne le pulizie della Sala del Regno.
    return !isCleaning;
  }

  String
      get confirmationNotRequiredMessage {
    if (isCleaning) {
      return 'Per le pulizie non è richiesta la conferma';
    }

    return 'Per questo incarico non è richiesta la conferma';
  }

  bool get isAssistant {
    return role ==
        AssignmentRole.assistant;
  }

  DateTime get effectiveEndDate {
    return endDate ?? date;
  }

  String get roleLabel {
    return isAssistant
        ? 'ASSISTENTE'
        : 'INCARICATO';
  }

  String? get cleaningGroup {
    if (!isCleaning) {
      return null;
    }

    final rawTitle =
        title?.trim() ?? '';

    final match = RegExp(
      r'gruppo\s*(\d+)',
      caseSensitive: false,
    ).firstMatch(
      rawTitle,
    );

    if (match == null) {
      return null;
    }

    return 'Gruppo ${match.group(1)}';
  }

  String get displayTitle {
    final rawType =
        type.trim();

    final rawTitle =
        title?.trim() ?? '';

    if (_isChristianLife) {
      final cleaned =
          _cleanChristianLifeTitle(
        rawTitle,
      );

      if (cleaned.isNotEmpty) {
        return cleaned;
      }

      return 'Vita cristiana';
    }

    if (isCleaning) {
      final group =
          cleaningGroup;

      if (group != null) {
        return 'Pulizie Sala del Regno - $group';
      }

      return 'Pulizie Sala del Regno';
    }

    if (rawType.isNotEmpty) {
      return rawType;
    }

    if (rawTitle.isNotEmpty) {
      return rawTitle;
    }

    return 'Incarico';
  }

  String? get displaySubtitle {
    final rawTitle =
        title?.trim() ?? '';

    if (_isChristianLife) {
      final partNumber =
          _christianLifePartNumber;

      if (partNumber != null) {
        return 'Vita cristiana · Parte $partNumber';
      }

      return 'Vita cristiana';
    }

    /*
     * Per le pulizie il gruppo è già mostrato
     * direttamente nel titolo:
     *
     * Pulizie Sala del Regno - Gruppo X
     *
     * quindi non lo ripetiamo come sottotitolo.
     */
    if (isCleaning) {
      return null;
    }

    if (rawTitle.isEmpty ||
        rawTitle.toLowerCase() ==
            displayTitle
                .toLowerCase()) {
      return null;
    }

    return rawTitle;
  }

  String? get roleContextText {
    if (isAssistant) {
      if (primaryName != null &&
          primaryName!
              .trim()
              .isNotEmpty) {
        return 'Sei assistente di ${primaryName!.trim()}';
      }

      return 'Sei l’assistente';
    }

    if (assistantName != null &&
        assistantName!
            .trim()
            .isNotEmpty) {
      return 'Assistente: ${assistantName!.trim()}';
    }

    return null;
  }

  bool get _isChristianLife {
    return type
        .toLowerCase()
        .contains(
          'vita cristiana',
        );
  }

  String
      get _normalizedCombinedText {
    return '${type.trim()} ${title?.trim() ?? ''}'
        .toLowerCase()
        .replaceAll(
          '’',
          "'",
        )
        .replaceAll(
          RegExp(
            r'\s+',
          ),
          ' ',
        );
  }

  String?
      get _christianLifePartNumber {
    final rawTitle =
        title?.trim() ?? '';

    final titleMatch =
        RegExp(
      r'^\s*(\d+)\s*[\.)]',
      caseSensitive: false,
    ).firstMatch(
      rawTitle,
    );

    if (titleMatch != null) {
      return titleMatch.group(1);
    }

    final typeMatch =
        RegExp(
      r'parte\s*(?:n\.?\s*)?(\d+)',
      caseSensitive: false,
    ).firstMatch(
      type,
    );

    return typeMatch?.group(1);
  }

  static String
      _cleanChristianLifeTitle(
    String value,
  ) {
    if (value
        .trim()
        .isEmpty) {
      return '';
    }

    var result =
        value.trim();

    result =
        result.replaceFirst(
      RegExp(
        r'^[•▪●\-\s]+',
      ),
      '',
    );

    result =
        result.replaceFirst(
      RegExp(
        r'^\d+\s*[\.)]\s*',
        caseSensitive: false,
      ),
      '',
    );

    result =
        result.replaceFirst(
      RegExp(
        r'\s*\(\s*\d+\s*min(?:\.)?\s*\)\s*$',
        caseSensitive: false,
      ),
      '',
    );

    return result.trim();
  }

  static DateTime _parseDate(
    dynamic value,
  ) {
    if (value is DateTime) {
      return value;
    }

    final parsed =
        DateTime.tryParse(
      value?.toString() ?? '',
    );

    if (parsed != null) {
      return parsed;
    }

    return DateTime.now();
  }

  static DateTime?
      _parseNullableDate(
    dynamic value,
  ) {
    if (value == null) {
      return null;
    }

    if (value is DateTime) {
      return value;
    }

    final text =
        value.toString().trim();

    if (text.isEmpty) {
      return null;
    }

    return DateTime.tryParse(
      text,
    );
  }

  static String _timeLabel(
    dynamic value,
  ) {
    if (value == null) {
      return '';
    }

    final text =
        value.toString().trim();

    if (text.isEmpty) {
      return '';
    }

    final match =
        RegExp(
      r'^(\d{1,2}):(\d{2})',
    ).firstMatch(
      text,
    );

    if (match != null) {
      final hour =
          match
              .group(1)!
              .padLeft(
                2,
                '0',
              );

      final minute =
          match.group(2)!;

      return '$hour:$minute';
    }

    return text;
  }

  static int _intValue(
    dynamic value,
  ) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
          value?.toString() ??
              '',
        ) ??
        0;
  }

  static String? _nullableText(
    dynamic value,
  ) {
    if (value == null) {
      return null;
    }

    final text =
        value.toString().trim();

    return text.isEmpty
        ? null
        : text;
  }

  static AssignmentStatus
      _statusFromValue(
    dynamic value,
  ) {
    switch (
        value
            ?.toString()
            .toLowerCase()) {
      case 'confirmed':
        return AssignmentStatus
            .confirmed;

      case 'unavailable':
        return AssignmentStatus
            .unavailable;

      case 'pending':
      default:
        return AssignmentStatus
            .pending;
    }
  }

  static AssignmentRole
      _roleFromValue(
    dynamic value,
  ) {
    switch (
        value
            ?.toString()
            .toLowerCase()) {
      case 'assistant':
        return AssignmentRole
            .assistant;

      case 'primary':
      default:
        return AssignmentRole
            .primary;
    }
  }
}