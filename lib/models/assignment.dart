enum AssignmentStatus { pending, confirmed, unavailable }

enum AssignmentRole { primary, assistant }

/// Che tipo di incarico è: decide che cosa mostrano le schede.
enum AssignmentKind {
  chairman,
  prayer,
  treasuresTalk,
  spiritualGems,
  bibleReading,
  ministryPart,
  christianLife,
  congregationStudy,
  watchtowerReader,
  publicTalk,
  attendant,
  microphones,
  audioVideo,
  cleaning,
  fieldService,
  publicWitnessing,
  other,
}

class Assignment {
  final String id;
  final String type;
  final String? title;
  final DateTime date;

  /// Il giorno del programma, quando l'incarico è stato scambiato e si
  /// svolge in un altro giorno.
  final DateTime? movedFrom;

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

    this.movedFrom,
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

  factory Assignment.fromRpc(Map<String, dynamic> row) {
    return Assignment(
      id: row['id']?.toString() ?? '',
      type:
          row['assignment_type']?.toString() ??
          row['type']?.toString() ??
          'Incarico',
      title: _nullableText(row['title']),
      date: _parseDate(row['assignment_date'] ?? row['date']),
      endDate: _parseNullableDate(
        row['assignment_end_date'] ?? row['end_date'],
      ),
      time: _timeLabel(row['start_time'] ?? row['time']),
      durationMinutes: _intValue(
        row['duration_minutes'] ?? row['durationMinutes'],
      ),
      location: _nullableText(row['location']),
      primaryName: _nullableText(row['primary_name'] ?? row['primaryName']),
      assistantName: _nullableText(
        row['assistant_name'] ?? row['assistantName'],
      ),
      role: _roleFromValue(row['my_role'] ?? row['role']),
      status: _statusFromValue(row['response_status'] ?? row['status']),
      note: _nullableText(row['response_note'] ?? row['note']),
    );
  }

  bool get isCleaning {
    final text = _normalizedCombinedText;

    return text.contains('pulizi') && text.contains('sala del regno');
  }

  bool get isPublicWitnessing {
    final text = _kindText;

    return text.contains('testimonianza pubblica') ||
        text.contains('testimonianza alle scuole') ||
        text.contains('testimonianza nelle scuole') ||
        text.contains('testimonianza scuola') ||
        text.contains('testimonianza scuole');
  }

  bool get requiresConfirmation {
    // Tutti gli incarichi devono poter essere confermati,
    // tranne le pulizie della Sala del Regno.
    return !isCleaning;
  }

  String get confirmationNotRequiredMessage {
    if (isCleaning) {
      return 'Per le pulizie non è richiesta la conferma';
    }

    return 'Per questo incarico non è richiesta la conferma';
  }

  bool get isAssistant {
    return role == AssignmentRole.assistant;
  }

  DateTime get effectiveEndDate {
    return endDate ?? date;
  }

  /// Il giorno previsto dal programma, anche dopo uno scambio.
  DateTime get plannedDate => movedFrom ?? date;

  /// Vero dal giorno dopo che è finito: resta nel calendario, ma non si
  /// può più rispondere.
  bool get isOver {
    final now = DateTime.now();
    final end = effectiveEndDate;
    return DateTime(
      end.year,
      end.month,
      end.day,
    ).isBefore(DateTime(now.year, now.month, now.day));
  }

  /// Da che giorno parte l'incarico se si svolge il [day]. I servizi
  /// della settimana (uscieri, microfoni…) cominciano sempre nello stesso
  /// giorno della settimana, qualunque giorno si tocchi.
  DateTime startFor(DateTime day) {
    if (!isMultiDay) {
      return DateTime(day.year, day.month, day.day);
    }
    final back = (day.weekday - date.weekday) % DateTime.daysPerWeek;
    return DateTime(day.year, day.month, day.day - back);
  }

  String get roleLabel {
    return isAssistant ? 'ASSISTENTE' : 'INCARICATO';
  }

  String? get cleaningGroup {
    if (!isCleaning) {
      return null;
    }

    final rawTitle = title?.trim() ?? '';

    final match = RegExp(
      r'gruppo\s*(\d+)',
      caseSensitive: false,
    ).firstMatch(rawTitle);

    if (match == null) {
      return null;
    }

    return 'Gruppo ${match.group(1)}';
  }

  /// Il luogo, ma solo quando aggiunge qualcosa: la Sala del Regno è
  /// il posto di sempre e non serve ripeterla (serve invece per la
  /// testimonianza pubblica, il servizio di campo, ecc.).
  String? get meaningfulLocation {
    final value = location?.trim() ?? '';
    // Per le pulizie il luogo si indica sempre.
    if (isCleaning) {
      return value.isEmpty ? 'Sala del Regno' : value;
    }
    if (value.isEmpty) {
      return null;
    }
    // Le adunanze per il servizio di campo cambiano luogo: va sempre
    // indicato, anche quando è la Sala del Regno.
    if (isFieldServiceMeeting) {
      return value;
    }
    if (value.toLowerCase().contains('sala del regno')) {
      return null;
    }
    return value;
  }

  /// Il luogo da scrivere vicino all'ora. Per la testimonianza pubblica è
  /// già nella descrizione, per le pulizie nel titolo.
  String? get placeBesideTime {
    if (isPublicWitnessing || isCleaning) {
      return null;
    }
    final place = meaningfulLocation;
    return place?.toLowerCase() == 'zoom' ? 'Su Zoom' : place;
  }

  /// Adunanza in collegamento (Zoom o simili), non in un luogo.
  bool get isOnline {
    final value = location?.trim().toLowerCase() ?? '';
    return value == 'zoom' ||
        value.contains('online') ||
        value.contains('videoconferenza');
  }

  /// Incarico che dura più giorni (pulizie, uscieri, microfoni...).
  bool get isMultiDay {
    final end = endDate;
    return end != null &&
        (end.year != date.year ||
            end.month != date.month ||
            end.day != date.day);
  }

  /// Servizi della settimana: valgono per tutte le adunanze di quella
  /// settimana (uscieri, microfoni, audio e video).
  bool get isWeeklyDuty {
    if (!isMultiDay) {
      return false;
    }
    final current = kind;
    return current == AssignmentKind.attendant ||
        current == AssignmentKind.microphones ||
        current == AssignmentKind.audioVideo;
  }

  /// Di quale adunanza si tratta, ricavato dal giorno della settimana.
  String? get meetingLabel {
    if (isCleaning ||
        isPublicWitnessing ||
        isFieldServiceMeeting ||
        isMultiDay) {
      return null;
    }
    final weekend =
        date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
    return weekend
        ? 'Adunanza del fine settimana'
        : 'Adunanza infrasettimanale';
  }

  /// Chi legge (lettura biblica, lettore di uno studio) non tiene la
  /// parte: gli basta l'ora di inizio.
  bool get isReading {
    final current = kind;
    return current == AssignmentKind.bibleReading ||
        current == AssignmentKind.watchtowerReader ||
        _isStudyReader;
  }

  /// La durata serve a chi tiene una parte (discorso, studio biblico,
  /// parte con assistente...), non a chi legge o fa da assistente.
  bool get showsDuration =>
      durationMinutes > 0 &&
      !actsAsHelper &&
      !isReading &&
      !isPublicWitnessing &&
      !isCleaning;

  /// L'ora di inizio; per i turni della testimonianza pubblica anche
  /// quella di fine: "10:00 – 12:00".
  String get timeRange {
    final start = time.trim();
    final parts = start.split(':');
    final hours = int.tryParse(parts.first);
    final minutes = parts.length > 1 ? int.tryParse(parts[1]) : null;
    if (!isPublicWitnessing ||
        durationMinutes <= 0 ||
        hours == null ||
        minutes == null) {
      return start;
    }
    final end = hours * 60 + minutes + durationMinutes;
    // Con questi spazi l'intervallo non va mai a capo a metà.
    return '$start\u00A0–\u2060\u00A0'
        '${(end ~/ 60 % 24).toString().padLeft(2, '0')}:'
        '${(end % 60).toString().padLeft(2, '0')}';
  }

  /// Adunanza per il servizio di campo.
  bool get isFieldServiceMeeting => _kindText.contains('servizio di campo');

  /// Parte di "Efficaci nel ministero" (studente con assistente).
  bool get isMinistryPart => kind == AssignmentKind.ministryPart;

  /// Che tipo di incarico è.
  AssignmentKind get kind {
    final text = _kindText;
    if (isCleaning) {
      return AssignmentKind.cleaning;
    }
    if (isPublicWitnessing) {
      return AssignmentKind.publicWitnessing;
    }
    if (isFieldServiceMeeting) {
      return AssignmentKind.fieldService;
    }
    if (text.contains('presidente')) {
      return AssignmentKind.chairman;
    }
    if (text.contains('preghiera')) {
      return AssignmentKind.prayer;
    }
    if (text.contains('studio biblico')) {
      return AssignmentKind.congregationStudy;
    }
    if (text.contains('torre di guardia')) {
      return AssignmentKind.watchtowerReader;
    }
    if (text.contains('discorso pubblico')) {
      return AssignmentKind.publicTalk;
    }
    if (text.contains('tesori')) {
      return AssignmentKind.treasuresTalk;
    }
    if (text.contains('gemme')) {
      return AssignmentKind.spiritualGems;
    }
    if (text.contains('lettura biblica') ||
        text.contains('lettura della bibbia')) {
      return AssignmentKind.bibleReading;
    }
    if (text.contains('vita cristiana') || text.contains('bisogni locali')) {
      return AssignmentKind.christianLife;
    }
    if (_looksLikeMinistryPart || text == 'discorso') {
      return AssignmentKind.ministryPart;
    }
    if (text.contains('uscier')) {
      return AssignmentKind.attendant;
    }
    if (text.contains('microfon')) {
      return AssignmentKind.microphones;
    }
    if (text.contains('audio') || text.contains('video')) {
      return AssignmentKind.audioVideo;
    }
    return AssignmentKind.other;
  }

  /// Numero della parte nel programma ("4. Iniziare..." -> 4).
  int? get partNumber {
    for (final text in [title ?? '', type]) {
      final value = text.trim();
      final match =
          RegExp(r'^(\d{1,2})\s*[\.)]').firstMatch(value) ??
          RegExp(
            r'^parte\s*(?:n\.?\s*)?(\d{1,2})\b',
            caseSensitive: false,
          ).firstMatch(value);
      if (match != null) {
        return int.tryParse(match.group(1)!);
      }
    }
    return null;
  }

  /// Dove sta nel programma dell'adunanza infrasettimanale
  /// ("Parte 4 · Efficaci nel ministero"): serve a ritrovarla nella
  /// guida per l'adunanza.
  String? get programPart {
    final section = switch (kind) {
      AssignmentKind.treasuresTalk ||
      AssignmentKind.spiritualGems ||
      AssignmentKind.bibleReading => 'Tesori della Parola di Dio',
      AssignmentKind.ministryPart => 'Efficaci nel ministero',
      AssignmentKind.christianLife ||
      AssignmentKind.congregationStudy => 'Vita cristiana',
      _ => null,
    };
    if (section == null) {
      return null;
    }
    final number = partNumber;
    return number == null ? section : 'Parte $number · $section';
  }

  /// La sezione del programma infrasettimanale a cui appartiene la parte.
  String? get programSection {
    return switch (kind) {
      AssignmentKind.treasuresTalk ||
      AssignmentKind.spiritualGems ||
      AssignmentKind.bibleReading => 'Tesori della Parola di Dio',
      AssignmentKind.ministryPart => 'Efficaci nel ministero',
      AssignmentKind.christianLife ||
      AssignmentKind.congregationStudy => 'Vita cristiana',
      _ => null,
    };
  }

  /// "7. Pensa alle conseguenze": il numero della parte davanti al nome,
  /// come nel programma.
  String _numbered(String name) {
    final number = partNumber;
    return number == null ? name : '$number. $name';
  }

  /// Che cosa fai: il titolo della scheda, come lo scrive il programma.
  String get displayTitle {
    switch (kind) {
      case AssignmentKind.chairman:
        return 'Presidente';
      case AssignmentKind.treasuresTalk:
        return _numbered('Tesori della Parola di Dio');
      case AssignmentKind.spiritualGems:
        return _numbered('Gemme spirituali');
      case AssignmentKind.bibleReading:
        return _numbered('Lettura biblica');
      case AssignmentKind.ministryPart:
        return _numbered(_ministryPartName);
      case AssignmentKind.christianLife:
        if (_isLocalNeeds) {
          return _numbered('Bisogni locali');
        }
        return _numbered(theme ?? 'Vita cristiana');
      case AssignmentKind.congregationStudy:
        return _numbered('Studio biblico di congregazione');
      case AssignmentKind.watchtowerReader:
        return 'Lettore Torre di Guardia';
      case AssignmentKind.publicTalk:
        return 'Discorso pubblico';
      case AssignmentKind.attendant:
        // Dove mettersi, già nel titolo: "Usciere · Ingresso".
        final post = _dutyPost;
        return post == null ? 'Usciere' : 'Usciere · $post';
      case AssignmentKind.microphones:
        return 'Microfonista';
      case AssignmentKind.audioVideo:
        return 'Audio/Video';
      case AssignmentKind.cleaning:
        return 'Pulizie Sala del Regno';
      case AssignmentKind.fieldService:
        return 'Conduzione adunanza per il servizio di campo';
      case AssignmentKind.prayer:
      case AssignmentKind.publicWitnessing:
      case AssignmentKind.other:
        final rawType = _cleanChristianLifeTitle(type);
        if (rawType.isNotEmpty) {
          return rawType;
        }
        final rawTitle = title?.trim() ?? '';
        return rawTitle.isNotEmpty ? rawTitle : 'Incarico';
    }
  }

  /// La descrizione sotto il titolo: il ruolo e con chi, il tema, la
  /// postazione, la settimana...
  String? get displaySubtitle {
    switch (kind) {
      case AssignmentKind.chairman:
      case AssignmentKind.prayer:
      case AssignmentKind.bibleReading:
      case AssignmentKind.watchtowerReader:
        return meetingLabel;
      case AssignmentKind.treasuresTalk:
        return theme ?? meetingLabel;
      case AssignmentKind.spiritualGems:
        final reading = weeklyReading;
        return reading == null ? meetingLabel : 'Lettura settimanale: $reading';
      case AssignmentKind.ministryPart:
      case AssignmentKind.congregationStudy:
        return hasPartnerRole ? roleSummary : meetingLabel;
      case AssignmentKind.christianLife:
        // Senza tema (dati vecchi) il titolo dice già "Vita cristiana".
        return _isLocalNeeds || theme != null ? 'Vita cristiana' : meetingLabel;
      case AssignmentKind.publicTalk:
        return theme ?? meetingLabel;
      case AssignmentKind.attendant:
        return isMultiDay ? weekLabel : meetingLabel;
      case AssignmentKind.microphones:
        return _microphonePost ?? (isMultiDay ? weekLabel : meetingLabel);
      case AssignmentKind.audioVideo:
        final lead = roleLead;
        if (lead == null) {
          return isMultiDay ? weekLabel : meetingLabel;
        }
        final partner = _titlePartner;
        return partner == null ? lead : '$lead · Assistente: ${partner.name}';
      case AssignmentKind.cleaning:
        return cleaningGroup;
      case AssignmentKind.fieldService:
        final lead = roleLead;
        if (lead == null) {
          return null;
        }
        if (isAssistant) {
          final name = primaryName?.trim() ?? '';
          return name.isEmpty ? lead : '$lead · Conduttore: $name';
        }
        final name = assistantName?.trim() ?? '';
        return name.isEmpty ? lead : '$lead · Avvia: $name';
      case AssignmentKind.publicWitnessing:
        // Dove: "Mercato".
        return location?.trim().isNotEmpty == true ? location!.trim() : null;
      case AssignmentKind.other:
        final rawTitle = _cleanChristianLifeTitle(title ?? '');
        if (rawTitle.isEmpty ||
            rawTitle.toLowerCase() == displayTitle.toLowerCase()) {
          return meetingLabel;
        }
        return rawTitle;
    }
  }

  /// Le parole del ruolo da mettere in evidenza all'inizio della
  /// descrizione: "Conduci tu", "Sei il lettore", "Sei al PC"...
  String? get roleLead {
    switch (kind) {
      case AssignmentKind.ministryPart:
      case AssignmentKind.congregationStudy:
        return partnerRole;
      case AssignmentKind.fieldService:
        if (isAssistant) {
          return 'Avvii tu';
        }
        final rawTitle = title?.trim().toLowerCase() ?? '';
        return rawTitle.startsWith('conduzione') ? 'Conduci tu' : null;
      case AssignmentKind.audioVideo:
        final post = _dutyPost;
        return post == null ? null : 'Sei al $post';
      default:
        return null;
    }
  }

  /// La riga sotto il titolo negli elenchi (la settimana degli uscieri
  /// c'è già nella data).
  String? get listSubtitle {
    switch (kind) {
      case AssignmentKind.attendant:
        return null;
      default:
        return displaySubtitle;
    }
  }

  /// "Settimana del 30 novembre" (uscieri, microfonisti, audio/video).
  ///
  /// Giorno e mese restano sempre sulla stessa riga (spazi che non
  /// vanno a capo): mai "Settimana dal 27 dicembre al 2" e sotto
  /// "gennaio".
  String get weekLabel => _elides(date.day)
      ? 'Settimana dell’${_dayMonth(date)}'
      : 'Settimana del$_nbsp${_dayMonth(date)}';

  /// "Settimana dal 30 novembre al 6 dicembre" (pulizie).
  String get weekRangeLabel {
    final end = endDate ?? date;
    final sameMonth = end.month == date.month && end.year == date.year;
    final from = sameMonth ? _dayNumber(date.day) : _dayMonth(date);
    // Davanti a 8 e 11 l'articolo si elide: "dall’8", "all’11".
    final dal = _elides(date.day) ? 'dall’' : 'dal$_nbsp';
    final to = _elides(end.day)
        ? 'all’${_dayMonth(end)}'
        : 'al$_nbsp${_dayMonth(end)}';
    return 'Settimana $dal$from $to';
  }

  static const List<String> _months = [
    'gennaio',
    'febbraio',
    'marzo',
    'aprile',
    'maggio',
    'giugno',
    'luglio',
    'agosto',
    'settembre',
    'ottobre',
    'novembre',
    'dicembre',
  ];

  static String _dayNumber(int day) => day == 1 ? '1°' : '$day';

  static bool _elides(int day) => day == 8 || day == 11;

  static String _dayMonth(DateTime value) =>
      '${_dayNumber(value.day)}$_nbsp${_months[value.month - 1]}';

  /// Spazio che non va a capo.
  static const String _nbsp = '\u00A0';

  /// Il tema della parte o del discorso, quando il programma lo riporta.
  String? get theme {
    final rawTitle = title?.trim() ?? '';
    if (rawTitle.isEmpty) {
      return null;
    }
    switch (kind) {
      case AssignmentKind.treasuresTalk:
      case AssignmentKind.christianLife:
        final cleaned = _cleanChristianLifeTitle(_titleCore);
        final lower = cleaned.toLowerCase();
        if (cleaned.isEmpty ||
            lower == _basePartName.toLowerCase() ||
            lower.startsWith('parte n') ||
            lower.contains('adunanza infrasettimanale')) {
          return null;
        }
        return cleaned;
      case AssignmentKind.publicTalk:
        final cleaned = _cleanChristianLifeTitle(
          rawTitle,
        ).replaceAll(RegExp(r'^[«“"]\s*|\s*[»”"]$'), '').trim();
        return cleaned.isEmpty ? null : cleaned;
      case AssignmentKind.chairman:
        return _talk?.theme;
      default:
        return null;
    }
  }

  /// Il discorso da presentare: solo per il presidente del fine
  /// settimana (per le parti il tema è già il nome della parte).
  String? get talkTheme =>
      kind == AssignmentKind.chairman ? _talk?.theme : null;

  /// Chi tiene il discorso pubblico: lo presenta il presidente.
  String? get speaker =>
      kind == AssignmentKind.chairman ? _talk?.speaker : null;

  /// Per le adunanze per il servizio di campo su Zoom: chi conduce e chi
  /// avvia la riunione ("Avvia Zoom: Davide Rossi").
  ({String label, String name})? get fieldServicePartner {
    if (kind != AssignmentKind.fieldService) {
      return null;
    }
    if (isAssistant) {
      final name = primaryName?.trim() ?? '';
      return name.isEmpty ? null : (label: 'Conduce', name: name);
    }
    final name = assistantName?.trim() ?? '';
    return name.isEmpty ? null : (label: 'Avvia Zoom', name: name);
  }

  /// I capitoli della lettura biblica della settimana ("Geremia 49–50").
  String? get weeklyReading {
    // Al presidente non serve: la mostriamo solo dove è il materiale
    // della parte (Gemme spirituali).
    if (kind == AssignmentKind.chairman) {
      return null;
    }
    final match = RegExp(
      r'lettura\s+biblica\s+settimanale\s*:?\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(title ?? '');
    final value = match?.group(1)?.trim() ?? '';
    if (value.isEmpty) {
      return null;
    }
    return value.replaceAllMapped(
      RegExp(r'(\d)\s*-\s*(\d)'),
      (m) => '${m.group(1)}–${m.group(2)}',
    );
  }

  /// Con chi sei di turno (testimonianza pubblica).
  String? get companions {
    if (kind != AssignmentKind.publicWitnessing) {
      return null;
    }
    final match = RegExp(
      r'^con\s+([^·]+)',
      caseSensitive: false,
    ).firstMatch(title?.trim() ?? '');
    final value = match?.group(1)?.trim() ?? '';
    return value.isEmpty ? null : value;
  }

  /// Gli espositori del turno ("1-2").
  String? get expositors {
    if (kind != AssignmentKind.publicWitnessing) {
      return null;
    }
    final match = RegExp(
      r'espositori\s*:\s*([^·]+)',
      caseSensitive: false,
    ).firstMatch(title ?? '');
    final value = match?.group(1)?.trim() ?? '';
    return value.isEmpty ? null : value;
  }

  /// Aiuti chi conduce (sei l'assistente o il lettore), anche quando chi
  /// conduce non è nell'elenco della congregazione e il suo nome arriva
  /// nel titolo ("· Studente: Carla Rossi").
  bool get actsAsHelper {
    if (isAssistant) {
      return true;
    }
    final label = _titlePartner?.label;
    return label == 'Studente' || label == 'Conduttore';
  }

  /// Il tuo ruolo nelle parti in coppia (parti con assistente, studio
  /// biblico con il lettore).
  String? get partnerRole {
    switch (kind) {
      case AssignmentKind.ministryPart:
        final hasPartner =
            actsAsHelper ||
            (assistantName?.trim().isNotEmpty ?? false) ||
            _titlePartner != null;
        if (!hasPartner) {
          return null;
        }
        return actsAsHelper ? 'Sei l’assistente' : 'Conduci tu';
      case AssignmentKind.congregationStudy:
        return _isStudyReader ? 'Sei il lettore' : 'Conduci tu';
      default:
        return null;
    }
  }

  bool get hasPartnerRole => partnerRole != null;

  /// Per le parti in coppia: chi conduce e chi aiuta, in una riga.
  String get roleSummary {
    final role =
        partnerRole ?? (actsAsHelper ? 'Sei l’assistente' : 'Conduci tu');
    final other = roleContextText;
    return other == null ? role : '$role · $other';
  }

  /// L'altra persona della parte: se conduci tu, il tuo assistente (o
  /// il lettore); se assisti o leggi, chi conduce.
  String? get roleContextText {
    // Il nome di chi è fuori elenco arriva nel titolo.
    String? fromTitle(String label) {
      final partner = _titlePartner;
      return partner != null && partner.label == label
          ? '$label: ${partner.name}'
          : null;
    }

    switch (kind) {
      case AssignmentKind.congregationStudy:
        if (_isStudyReader) {
          final name = isAssistant ? primaryName?.trim() ?? '' : '';
          return name.isNotEmpty
              ? 'Conduttore: $name'
              : fromTitle('Conduttore');
        }
        final name = assistantName?.trim() ?? '';
        return name.isNotEmpty ? 'Lettore: $name' : fromTitle('Lettore');
      case AssignmentKind.ministryPart:
        if (actsAsHelper) {
          final name = isAssistant ? primaryName?.trim() ?? '' : '';
          if (name.isNotEmpty) {
            return 'Conduce: $name';
          }
          final partner = _titlePartner;
          return partner != null && partner.label == 'Studente'
              ? 'Conduce: ${partner.name}'
              : null;
        }
        final name = assistantName?.trim() ?? '';
        return name.isNotEmpty ? 'Assistente: $name' : fromTitle('Assistente');
      default:
        return null;
    }
  }

  /// Il nome della parte senza numero: "Gemme spirituali",
  /// "Iniziare una conversazione", "Studio biblico di congregazione".
  String get _basePartName {
    switch (kind) {
      case AssignmentKind.treasuresTalk:
        return 'Tesori della Parola di Dio';
      case AssignmentKind.spiritualGems:
        return 'Gemme spirituali';
      case AssignmentKind.bibleReading:
        return 'Lettura biblica';
      case AssignmentKind.ministryPart:
        return _ministryPartName;
      case AssignmentKind.christianLife:
        return _isLocalNeeds ? 'Bisogni locali' : 'Vita cristiana';
      case AssignmentKind.congregationStudy:
        return 'Studio biblico di congregazione';
      default:
        return _cleanChristianLifeTitle(type);
    }
  }

  bool get _isLocalNeeds => _kindText.contains('bisogni locali');

  /// Nome della parte, senza numero e durata.
  String get _ministryPartName {
    final fromType = _cleanChristianLifeTitle(type);
    if (fromType.isNotEmpty &&
        fromType.toLowerCase() != 'efficaci nel ministero') {
      return fromType;
    }
    final cleaned = _cleanChristianLifeTitle(_titleCore);
    return cleaned.isEmpty ? 'Efficaci nel ministero' : cleaned;
  }

  bool get _isStudyReader =>
      kind == AssignmentKind.congregationStudy &&
      (actsAsHelper || _normalizedType.startsWith('lettore'));

  static final RegExp _titlePartnerPattern = RegExp(
    r'\s*·\s*(Studente|Assistente|Conduttore|Lettore)\s*:\s*([^·]+?)\s*(?=·|$)',
  );

  /// Persona fuori elenco indicata nel titolo dalla sincronizzazione.
  ({String label, String name})? get _titlePartner {
    final match = _titlePartnerPattern.firstMatch(title ?? '');
    final name = match?.group(2)?.trim() ?? '';
    if (match == null || name.isEmpty) {
      return null;
    }
    return (label: match.group(1)!, name: name);
  }

  /// Il titolo senza l'eventuale persona fuori elenco.
  String get _titleCore =>
      (title ?? '').replaceAll(_titlePartnerPattern, '').trim();

  /// «Tema» — Oratore, come lo scrive la sincronizzazione per il
  /// presidente e il lettore del fine settimana.
  ({String theme, String? speaker})? get _talk {
    final match = RegExp(
      r'^[«“"]\s*(.+?)\s*[»”"]\s*(?:[—–-]\s*(.+))?$',
    ).firstMatch(title?.trim() ?? '');
    if (match == null) {
      return null;
    }
    final speaker = match.group(2)?.trim() ?? '';
    return (
      theme: match.group(1)!.trim(),
      speaker: speaker.isEmpty ? null : speaker,
    );
  }

  /// La postazione (uscieri, audio e video): "Parcheggio", "Mixer"...
  String? get _dutyPost {
    final label = _readableLabel(_titleCore);
    if (label.isEmpty ||
        label.toLowerCase() == _readableLabel(type).toLowerCase()) {
      return null;
    }
    return label;
  }

  /// Come nel programma: "Mic. 1 (Bagni)", "Mic. 2 (Tab. Informazioni)".
  String? get _microphonePost {
    final rawTitle = _titleCore;
    if (rawTitle.isEmpty) {
      return null;
    }
    final match = RegExp(
      r'^mic(?:rofono)?\.?\s*(\d+)\s*(.*)$',
      caseSensitive: false,
    ).firstMatch(rawTitle);
    if (match == null) {
      return rawTitle;
    }
    final place = match
        .group(2)!
        .replaceAll(RegExp(r'[()]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceFirst(RegExp(r'^tab\.?(?=\s|$)', caseSensitive: false), 'Tab.');
    final number = 'Mic. ${match.group(1)}';
    return place.isEmpty ? number : '$number ($place)';
  }

  /// "MIXER" -> "Mixer", "Tabella Informazioni" -> "Tabella informazioni";
  /// le sigle brevi (PC) restano come sono.
  static String _readableLabel(String value) {
    final words = value
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    final result = <String>[];
    for (var i = 0; i < words.length; i++) {
      final word = words[i];
      final letters = word.replaceAll(RegExp(r'[^A-Za-zÀ-ÿ]'), '');
      if (letters.isNotEmpty &&
          letters.length <= 3 &&
          letters == letters.toUpperCase()) {
        result.add(word);
        continue;
      }
      final lower = word.toLowerCase();
      result.add(
        i == 0 && lower.isNotEmpty
            ? lower[0].toUpperCase() + lower.substring(1)
            : lower,
      );
    }
    return result.join(' ');
  }

  bool get _looksLikeMinistryPart {
    final text = _kindText;
    return text.contains('efficaci nel ministero') ||
        text.contains('iniziare una conversazione') ||
        text.contains("coltivare l'interesse") ||
        text.contains('coltivare l interesse') ||
        text.contains('fare discepoli') ||
        text.contains('spiegare quello in cui si crede') ||
        text.contains('spiegare ciò in cui si crede') ||
        text.contains('spiegare cio in cui si crede') ||
        text.contains('cosa direste');
  }

  /// Il tipo, senza numero e in minuscolo.
  String get _normalizedType {
    return _cleanChristianLifeTitle(
      type,
    ).toLowerCase().replaceAll('’', "'").replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Il testo da cui si riconosce il tipo: il tipo stesso, oppure anche
  /// il titolo quando il tipo è generico ("Incarico").
  String get _kindText {
    final value = _normalizedType;
    return value.isEmpty || value == 'incarico'
        ? _normalizedCombinedText
        : value;
  }

  String get _normalizedCombinedText {
    return '${type.trim()} ${title?.trim() ?? ''}'
        .toLowerCase()
        .replaceAll('’', "'")
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static String _cleanChristianLifeTitle(String value) {
    if (value.trim().isEmpty) {
      return '';
    }

    var result = value.trim();

    result = result.replaceFirst(RegExp(r'^[•▪●\-\s]+'), '');

    result = result.replaceFirst(
      RegExp(r'^\d+\s*[\.)]\s*', caseSensitive: false),
      '',
    );

    result = result.replaceFirst(
      RegExp(r'\s*\(\s*\d+\s*min(?:\.)?\s*\)\s*$', caseSensitive: false),
      '',
    );

    return result.trim();
  }

  static DateTime _parseDate(dynamic value) {
    if (value is DateTime) {
      return value;
    }

    final parsed = DateTime.tryParse(value?.toString() ?? '');

    if (parsed != null) {
      return parsed;
    }

    return DateTime.now();
  }

  static DateTime? _parseNullableDate(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is DateTime) {
      return value;
    }

    final text = value.toString().trim();

    if (text.isEmpty) {
      return null;
    }

    return DateTime.tryParse(text);
  }

  static String _timeLabel(dynamic value) {
    if (value == null) {
      return '';
    }

    final text = value.toString().trim();

    if (text.isEmpty) {
      return '';
    }

    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(text);

    if (match != null) {
      final hour = match.group(1)!.padLeft(2, '0');

      final minute = match.group(2)!;

      return '$hour:$minute';
    }

    return text;
  }

  static int _intValue(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static String? _nullableText(dynamic value) {
    if (value == null) {
      return null;
    }

    final text = value.toString().trim();

    return text.isEmpty ? null : text;
  }

  static AssignmentStatus _statusFromValue(dynamic value) {
    switch (value?.toString().toLowerCase()) {
      case 'confirmed':
        return AssignmentStatus.confirmed;

      case 'unavailable':
        return AssignmentStatus.unavailable;

      case 'pending':
      default:
        return AssignmentStatus.pending;
    }
  }

  static AssignmentRole _roleFromValue(dynamic value) {
    switch (value?.toString().toLowerCase()) {
      case 'assistant':
        return AssignmentRole.assistant;

      case 'primary':
      default:
        return AssignmentRole.primary;
    }
  }
}
