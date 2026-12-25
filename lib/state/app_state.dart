import 'dart:async';

import 'package:flutter/material.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/assignment.dart';

import '../models/personal_event.dart';

import '../models/unavailability_period.dart';

import '../services/notification_service.dart';

import '../services/offline_cache.dart';

import '../services/phone_service.dart';

import '../services/push_notification_service.dart';

class NewAssignmentNotice {
  final String id;

  final String type;

  final String? title;

  final DateTime date;

  final String time;

  final String? location;

  final bool isAssistant;

  final DateTime? endDate;

  /// Fin dove arriva l'elenco che lo contiene: si rimanda al server quando
  /// la persona l'ha visto.
  final String? seenUntil;

  const NewAssignmentNotice({
    required this.id,

    required this.type,

    required this.title,

    required this.date,

    required this.time,

    required this.location,

    required this.isAssistant,

    this.endDate,

    this.seenUntil,
  });

  factory NewAssignmentNotice.fromMap(Map<String, dynamic> row) {
    final rawDate = row['assignment_date']?.toString() ?? '';

    final parsedDate = DateTime.tryParse(rawDate);

    final rawType = row['assignment_type']?.toString().trim() ?? '';

    final rawTime = row['start_time']?.toString().trim() ?? '';

    final time = rawTime.isEmpty
        ? ''
        : rawTime.length >= 5
        ? rawTime.substring(0, 5)
        : rawTime;

    String? nullableText(Object? value) {
      final text = value?.toString().trim() ?? '';

      return text.isEmpty ? null : text;
    }

    final parsedEnd = DateTime.tryParse(
      row['assignment_end_date']?.toString() ?? '',
    );

    return NewAssignmentNotice(
      endDate: parsedEnd == null
          ? null
          : DateTime(parsedEnd.year, parsedEnd.month, parsedEnd.day),

      id: row['id']?.toString() ?? '',

      type: rawType.isNotEmpty ? rawType : 'Incarico',

      title: nullableText(row['title']),

      date: parsedDate == null
          ? DateTime.now()
          : DateTime(parsedDate.year, parsedDate.month, parsedDate.day),

      time: time,

      location: nullableText(row['location']),

      isAssistant: row['my_role']?.toString().toLowerCase() == 'assistant',

      seenUntil: nullableText(row['seen_until']),
    );
  }

  /// Lo stesso incarico delle schede: titolo, nome della parte e ruolo
  /// si mostrano con le stesse regole.
  Assignment get asAssignment => Assignment(
    id: id,
    type: type,
    title: title,
    date: date,
    endDate: endDate,
    time: time,
    durationMinutes: 0,
    location: location,
    role: isAssistant ? AssignmentRole.assistant : AssignmentRole.primary,
  );

  String get displayTitle {
    final value = title?.trim() ?? '';

    return value.isNotEmpty ? value : type;
  }
}

/// Esce dall'account. Prima questo telefono smette di ricevere gli
/// avvisi, poi si chiude la sessione. Senza connessione il server non
/// risponde, ma l'uscita sul telefono avviene lo stesso (e i dati si
/// cancellano): l'errore conta solo se la sessione è ancora presente.
Future<void> signOutOfRemind() async {
  try {
    await PushNotificationService.instance.disableCurrentDevice();
  } catch (_) {
    // Gli avvisi non impediscono l'uscita.
  }

  final auth = Supabase.instance.client.auth;
  try {
    await auth.signOut().timeout(const Duration(seconds: 6));
  } catch (_) {
    if (auth.currentSession != null) {
      rethrow;
    }
  }
  await NotificationService.instance.removeAll();
}

/// L'avviso di prova chiesto dal Profilo.
enum TestPush {
  none,

  /// Chiesto: di solito arriva in una decina di secondi.
  coming,

  arrived,

  /// Con Remind sempre aperta, non è arrivato.
  missing,

  /// Remind non era aperta e l'avviso non è (più) sul telefono: lo sa solo
  /// chi lo ha in mano.
  unsure,

  /// Il server non ha potuto mandarlo.
  failed,
}

class AppState extends ChangeNotifier {
  // ========================================================

  // PROFILO

  // ========================================================

  String name = '';

  String surname = '';

  String email = '';

  String pin = '';

  String congregation = 'Francavilla in Sinni';

  String role = 'member';

  /// La sessione è scaduta (o è stata chiusa da un altro telefono) senza
  /// che l'utente sia uscito: la schermata di accesso lo spiega.
  bool sessionEnded = false;

  // ========================================================

  // NOTIFICHE

  // ========================================================

  bool notify7Days = false;

  bool notify1Day = false;

  bool notifySameDay = false;

  /// Un incarico nuovo, cambiato o annullato.
  bool notifyChanges = false;

  // ========================================================

  // DATI

  // ========================================================

  final List<Assignment> assignments = [];

  final Map<String, String> _assignmentOverrideKeysById = {};

  final List<PersonalEvent> personalEvents = [];

  final List<NewAssignmentNotice> _pendingNewAssignmentNotices = [];

  List<NewAssignmentNotice> get pendingNewAssignmentNotices =>
      List<NewAssignmentNotice>.unmodifiable(_pendingNewAssignmentNotices);

  bool get hasPendingNewAssignmentNotices =>
      _pendingNewAssignmentNotices.isNotEmpty;

  final List<UnavailabilityPeriod> unavailabilityPeriods = [];

  bool isLoadingAssignments = false;

  String? assignmentsError;

  /// Se gli incarichi mostrati vengono dalla copia sul telefono perché
  /// manca la connessione: il momento in cui erano stati scaricati.
  /// Torna null appena il server risponde.
  DateTime? offlineSince;

  /// La rete c'è, ma è il servizio a non rispondere (manutenzione).
  bool serviceDown = false;

  /// Non si sa quali incarichi ci siano: non sono arrivati, oppure la
  /// copia sul telefono non arriva fino a oggi. Non si può dire che la
  /// persona è libera.
  bool get assignmentsMissing =>
      (assignmentsError != null || offlineSince != null) &&
      upcomingAssignments.isEmpty;

  /// Quando gli incarichi sono stati scaricati l'ultima volta.
  DateTime? _assignmentsLoadedAt;

  bool isLoadingUnavailability = false;

  String? unavailabilityError;

  // ========================================================

  // SUPABASE

  // ========================================================

  SupabaseClient get _client => Supabase.instance.client;

  /// Le letture e le scritture sulle tabelle, con tempi da telefono: al
  /// massimo 12 secondi per tentativo e un solo nuovo tentativo, così
  /// con la rete debole Remind non resta in attesa e passa presto ai
  /// dati salvati. (Le chiamate con `from` non seguono le impostazioni
  /// date in main.dart.)
  PostgrestQueryBuilder<dynamic> _table(String name) => _client
      .from(name)
      .retry(count: 1, requestTimeout: const Duration(seconds: 12));

  // ========================================================

  // GETTER

  // ========================================================

  String get fullName {
    return '$name $surname'.trim();
  }

  bool get isResponsible {
    return role == 'admin' || role == 'responsible';
  }

  List<Assignment> get upcomingAssignments {
    final today = _dateOnly(DateTime.now());

    final result = assignments.where((assignment) {
      final lastDate = _dateOnly(assignment.effectiveEndDate);

      return !lastDate.isBefore(today);
    }).toList();

    result.sort((a, b) {
      final dateComparison = a.date.compareTo(b.date);

      if (dateComparison != 0) {
        return dateComparison;
      }

      return a.time.compareTo(b.time);
    });

    return result;
  }

  // ========================================================

  // IMPEGNI PERSONALI - OCCORRENZE FUTURE

  // ========================================================

  List<PersonalEvent> get upcomingPersonalEvents {
    final today = _dateOnly(DateTime.now());

    final result = <PersonalEvent>[];

    for (final event in personalEvents) {
      final nextDate = _nextPersonalEventOccurrenceOnOrAfter(event, today);

      if (nextDate == null) {
        continue;
      }

      result.add(_copyPersonalEventWithDate(event, nextDate));
    }

    result.sort((a, b) {
      final dateComparison = a.date.compareTo(b.date);

      if (dateComparison != 0) {
        return dateComparison;
      }

      return a.name.compareTo(b.name);
    });

    return result;
  }

  /// Gli altri impegni (incarichi e impegni personali) negli stessi
  /// giorni di [assignment]; per le pulizie, quello che resta della
  /// settimana. Ogni impegno compare una volta sola, anche se si ripete.
  /// Restano fuori le pulizie e gli incarichi a cui si è risposto
  /// «Non posso».
  List<String> otherCommitmentsFor(Assignment assignment) {
    final today = _dateOnly(DateTime.now());
    final start = _dateOnly(assignment.date);
    final last = _dateOnly(assignment.effectiveEndDate);
    final from = start.isBefore(today) && !last.isBefore(today) ? today : start;
    final days = <DateTime>[
      for (var day = from; !day.isAfter(last); day = _addDays(day, 1)) day,
    ];

    return <String>{
      for (final other in assignments)
        if (other.id != assignment.id &&
            other.status != AssignmentStatus.unavailable &&
            !other.isMultiDay &&
            days.any((day) => _sameDate(other.date, day)))
          other.displayTitle,
      for (final day in days)
        for (final event in personalEventsForDay(day)) event.name,
    }.toList();
  }

  List<PersonalEvent> personalEventsForDay(DateTime date) {
    final day = _dateOnly(date);

    final result = <PersonalEvent>[];

    for (final event in personalEvents) {
      final occurrence = _nextPersonalEventOccurrenceOnOrAfter(event, day);

      if (occurrence == null || !_sameDate(occurrence, day)) {
        continue;
      }

      result.add(_copyPersonalEventWithDate(event, occurrence));
    }

    result.sort((a, b) => a.name.compareTo(b.name));

    return result;
  }

  List<PersonalEvent> personalEventsForMonth(DateTime month) {
    final firstDay = DateTime(month.year, month.month, 1);

    final lastDay = DateTime(month.year, month.month + 1, 0);

    final result = <PersonalEvent>[];

    for (final event in personalEvents) {
      var occurrence = _nextPersonalEventOccurrenceOnOrAfter(event, firstDay);

      while (occurrence != null && !occurrence.isAfter(lastDay)) {
        result.add(_copyPersonalEventWithDate(event, occurrence));

        occurrence = _nextPersonalEventOccurrenceOnOrAfter(
          event,
          // Il giorno dopo, non "24 ore dopo": quando torna l'ora solare
          // un giorno dura 25 ore e si resterebbe fermi alla stessa data.
          _addDays(occurrence, 1),
        );
      }
    }

    result.sort((a, b) {
      final dateComparison = a.date.compareTo(b.date);

      if (dateComparison != 0) {
        return dateComparison;
      }

      return a.name.compareTo(b.name);
    });

    return result;
  }

  List<UnavailabilityPeriod> get upcomingUnavailabilityPeriods {
    final today = _dateOnly(DateTime.now());

    final result = unavailabilityPeriods
        .where((period) => !_dateOnly(period.endDate).isBefore(today))
        .toList();

    result.sort((a, b) {
      final comparison = a.startDate.compareTo(b.startDate);

      if (comparison != 0) {
        return comparison;
      }

      return a.endDate.compareTo(b.endDate);
    });

    return result;
  }

  UnavailabilityPeriod? get activeUnavailabilityToday {
    final today = _dateOnly(DateTime.now());

    for (final period in unavailabilityPeriods) {
      if (period.contains(today)) {
        return period;
      }
    }

    return null;
  }

  Assignment? assignmentById(String id) {
    for (final assignment in assignments) {
      if (assignment.id == id) {
        return assignment;
      }
    }

    return null;
  }

  PersonalEvent? personalEventById(String id) {
    for (final event in personalEvents) {
      if (event.id == id) {
        return event;
      }
    }

    return null;
  }

  UnavailabilityPeriod? unavailabilityById(String id) {
    for (final period in unavailabilityPeriods) {
      if (period.id == id) {
        return period;
      }
    }

    return null;
  }

  // ========================================================

  // CARICAMENTO PROFILO

  // ========================================================

  Future<bool>? _userDataLoad;
  String? _userDataLoadUserId;

  /// Profilo, incarichi, impegni e avvisi dell'utente.
  ///
  /// Se un caricamento è già in corso (avvio, ritorno nell'app) se ne
  /// aspetta l'esito, invece di farne partire un altro uguale.
  Future<bool> loadCurrentUserData() {
    final user = _client.auth.currentUser;
    if (user == null) {
      clearRemoteData();
      return Future<bool>.value(false);
    }

    final running = _userDataLoad;
    if (running != null && _userDataLoadUserId == user.id) {
      return running;
    }

    late final Future<bool> load;
    load = _loadUserData(user).whenComplete(() {
      if (identical(_userDataLoad, load)) {
        _userDataLoad = null;
      }
    });
    _userDataLoadUserId = user.id;
    _userDataLoad = load;
    return load;
  }

  Future<bool> _loadUserData(User user, {bool renewed = false}) async {
    // Se nel frattempo si è usciti (o entrati con un altro account), la
    // risposta non vale più.
    bool stillSignedIn() => _client.auth.currentUser?.id == user.id;

    try {
      // Con una copia sul telefono si aspetta poco: se la rete non
      // risponde si vedono subito gli ultimi dati.
      final copy = await OfflineCache.read(user.id, OfflineCache.profile);
      Future<Map<String, dynamic>?> profileRequest = _table(
        'profiles',
      ).select('member_id, role').eq('auth_user_id', user.id).maybeSingle();
      if (copy != null) {
        profileRequest = profileRequest.timeout(const Duration(seconds: 6));
      }
      final profile = await profileRequest;
      if (!stillSignedIn()) {
        return false;
      }

      final memberId = profile?['member_id']?.toString() ?? '';
      if (profile == null || memberId.isEmpty) {
        clearRemoteData();
        return false;
      }

      final member = await _table('members')
          .select('first_name, last_name, congregation_id')
          .eq('id', memberId)
          .maybeSingle();
      if (!stillSignedIn()) {
        return false;
      }
      if (member == null) {
        clearRemoteData();
        return false;
      }

      final congregationId = member['congregation_id']?.toString() ?? '';
      final congregationRow = congregationId.isEmpty
          ? null
          : await _table(
              'congregations',
            ).select('name').eq('id', congregationId).maybeSingle();
      if (!stillSignedIn()) {
        return false;
      }

      sessionEnded = false;
      name = member['first_name']?.toString() ?? '';
      surname = member['last_name']?.toString() ?? '';
      email = user.email ?? '';
      role = profile['role']?.toString() ?? 'member';
      congregation = congregationRow?['name']?.toString() ?? congregation;

      // L'ultimo accesso serve solo all'area riservata: non fa aspettare.
      unawaited(_touchLastSeen());

      // Da qui in poi le parti non dipendono una dall'altra.
      await Future.wait([
        _loadNotificationPreferences(),
        loadMyAssignments(silent: true),
        loadPersonalEvents(silent: true),
        loadNewAssignmentDigest(silent: true).catchError((_) {}),
      ]);
      if (!stillSignedIn()) {
        return false;
      }

      // I periodi di indisponibilità (per la voce nel Profilo):
      // arrivano subito dopo, senza far aspettare l'apertura.
      unawaited(loadMyUnavailability(silent: true));

      // Copia sul telefono, per quando manca la connessione.
      _saveProfileCopy(user.id);

      notifyListeners();
      return true;
    } catch (error) {
      if (!stillSignedIn()) {
        return false;
      }

      // L'orologio del telefono è indietro e la sessione sembra ancora
      // valida: si rinnova una volta e si riprova.
      if (!renewed && _isExpiredTokenError(error)) {
        try {
          await _client.auth.refreshSession();
        } catch (refreshError) {
          serviceDown = _isServiceDown(refreshError);
          return stillSignedIn() &&
              isOfflineError(refreshError) &&
              await _restoreFromOfflineCopy(user.id);
        }
        return stillSignedIn() && await _loadUserData(user, renewed: true);
      }

      // Il server non risponde (niente connessione): si mostrano gli
      // ultimi dati salvati sul telefono, se ci sono. Se invece il
      // server ha risposto con un errore, la copia non si usa.
      if (isOfflineError(error)) {
        serviceDown = _isServiceDown(error);
        return _restoreFromOfflineCopy(user.id);
      }
      return false;
    }
  }

  Future<void> _touchLastSeen() async {
    try {
      await _client.rpc('touch_last_seen');
    } catch (_) {
      // Non impedisce l'accesso.
    }
  }

  void _saveProfileCopy(String userId) {
    unawaited(
      OfflineCache.save(userId, OfflineCache.profile, {
        'name': name,
        'surname': surname,
        'email': email,
        'role': role,
        'congregation': congregation,
        'notify_7_days': notify7Days,
        'notify_1_day': notify1Day,
        'notify_same_day': notifySameDay,
        'notify_changes': notifyChanges,
      }),
    );
  }

  static bool _isExpiredTokenError(Object error) =>
      error is PostgrestException &&
      (error.code == 'PGRST303' ||
          error.message.toLowerCase().contains('jwt expired'));

  /// Nessuna risposta dal server (rete assente, instabile o lenta), oppure
  /// servizio fermo o in manutenzione. Un errore dei dati o dell'accesso
  /// non lo è: in quel caso la copia sul telefono non si usa.
  @visibleForTesting
  static bool isOfflineError(Object error) {
    if (error is PostgrestException) {
      // Il servizio non è raggiungibile (502, 503...), è in pausa (540) o
      // non trova il database, che si sta riavviando o è al completo
      // (08, 53, 57P0). Un 500 invece è un errore dei dati.
      return RegExp(
        r'^(50[2-4]|52\d|540|PGRST00[0-3]|(08|53)\w{3}|57P0[1-3])$',
      ).hasMatch(error.code ?? '');
    }
    if (error is AuthException) {
      return error is AuthRetryableFetchException;
    }
    return true;
  }

  static bool _isServiceDown(Object error) =>
      error is PostgrestException ||
      error is AuthException && (error.statusCode ?? '').startsWith('5');

  /// Profilo, incarichi e impegni personali dalla copia sul telefono.
  Future<bool> _restoreFromOfflineCopy(String userId) async {
    final copy = await OfflineCache.read(userId, OfflineCache.profile);
    final data = copy?.data;
    if (copy == null || data is! Map) {
      return false;
    }

    String text(String key, String fallback) {
      final value = data[key]?.toString().trim() ?? '';
      return value.isEmpty ? fallback : value;
    }

    name = text('name', '');
    surname = text('surname', '');
    email = text('email', '');
    role = text('role', 'member');
    congregation = text('congregation', congregation);
    // Mentre si cambia un avviso vale l'interruttore appena toccato.
    if (_reminderChanges == 0) {
      notify7Days = data['notify_7_days'] == true;
      notify1Day = data['notify_1_day'] == true;
      notifySameDay = data['notify_same_day'] == true;
      notifyChanges = data['notify_changes'] == true;
    }

    if (assignments.isEmpty) {
      await _restoreAssignmentsFromOfflineCopy(userId);
    }
    if (personalEvents.isEmpty) {
      await _restorePersonalEventsFromOfflineCopy(userId);
    }
    // L'ora è quella degli incarichi che si vedono.
    offlineSince ??= _assignmentsLoadedAt ?? copy.savedAt;

    notifyListeners();
    return true;
  }

  // ========================================================

  // RIEPILOGO NUOVI INCARICHI

  // ========================================================

  /// I nuovi incarichi che la persona non ha ancora visto. Il server li dà
  /// finché non sa che il riepilogo è stato chiuso: se Remind si chiude
  /// prima, tornano alla prossima apertura (e l'avviso parte lo stesso).
  Future<void> loadNewAssignmentDigest({bool silent = false}) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      _pendingNewAssignmentNotices.clear();
      if (!silent) {
        notifyListeners();
      }
      return;
    }

    final request = ++_newAssignmentsRequest;
    final result = await _client.rpc(
      'remind_new_assignments_v2',
      params: {'p_seen_until': _newAssignmentsSeenUntil},
    );
    // Superata da una richiesta più nuova, o non è più la stessa persona.
    if (request != _newAssignmentsRequest ||
        _client.auth.currentUser?.id != user.id) {
      return;
    }

    final notices = [
      if (result is List)
        for (final row in result)
          if (row is Map)
            NewAssignmentNotice.fromMap(Map<String, dynamic>.from(row)),
    ];
    _openedFromPush.retainAll([for (final notice in notices) notice.id]);
    _pendingNewAssignmentNotices
      ..clear()
      ..addAll(notices.where((notice) => !_openedFromPush.contains(notice.id)));
    if (_pendingNewAssignmentNotices.isEmpty && notices.isNotEmpty) {
      // Già aperti tutti, toccando il loro avviso.
      _newAssignmentsSeen(notices.first.seenUntil);
    }

    if (!silent) {
      notifyListeners();
    }
  }

  int _newAssignmentsRequest = 0;
  String? _newAssignmentsSeenUntil;

  /// Lo si dice al server. Se la richiesta non arriva, va con la prossima.
  void _newAssignmentsSeen(String? until) {
    if (until == null ||
        until == _newAssignmentsSeenUntil ||
        // Sessione finita a riepilogo aperto: non l'ha chiuso la persona.
        _client.auth.currentUser == null) {
      return;
    }
    _newAssignmentsSeenUntil = until;
    unawaited(loadNewAssignmentDigest(silent: true).catchError((_) {}));
  }

  /// Il riepilogo è stato chiuso: gli incarichi mostrati non sono più
  /// nuovi (quelli arrivati nel frattempo restano in attesa).
  void markNewAssignmentsShown(List<NewAssignmentNotice> shown) {
    final ids = {for (final notice in shown) notice.id};
    _pendingNewAssignmentNotices.removeWhere(
      (notice) => ids.contains(notice.id),
    );
    _newAssignmentsSeen(shown.firstOrNull?.seenUntil);
  }

  /// Aperto toccando il suo avviso: nel riepilogo dei nuovi incarichi non
  /// serve ripeterlo.
  void markAssignmentOpened(String id) {
    _openedFromPush.add(id);
    final opened = _pendingNewAssignmentNotices
        .where((notice) => notice.id == id)
        .firstOrNull;
    if (opened == null) {
      return;
    }
    _pendingNewAssignmentNotices.remove(opened);
    if (_pendingNewAssignmentNotices.isEmpty) {
      _newAssignmentsSeen(opened.seenUntil);
    }
  }

  final Set<String> _openedFromPush = {};

  // ========================================================

  // PULIZIA DATI AL LOGOUT

  // ========================================================

  void clearRemoteData() {
    // Le risposte ancora in viaggio non devono riempire di nuovo i dati.
    _userDataLoad = null;
    _assignmentsRequest++;
    _personalEventsRequest++;
    _unavailabilityRequest++;

    name = '';
    surname = '';
    email = '';
    pin = '';
    role = 'member';

    notify7Days = false;
    notify1Day = false;
    notifySameDay = false;
    notifyChanges = false;
    notificationsBlocked = false;
    limitedInBackground = false;
    _blockedReminders = const {};
    _blockedAttempts = 0;
    nextReminder = null;
    nextReminderKnown = false;
    _nextReminderRequest++;
    _testPushRequest++;
    testPush = TestPush.none;
    _openedFromPush.clear();
    _newAssignmentsRequest++;
    _newAssignmentsSeenUntil = null;
    _offerPostponedOn = null;
    _unsureEvent = null;
    serviceDown = false;

    assignments.clear();
    _assignmentRows = const [];
    _assignmentDates = {};
    _assignmentOverrideKeysById.clear();
    personalEvents.clear();
    _pendingNewAssignmentNotices.clear();
    unavailabilityPeriods.clear();

    isLoadingAssignments = false;
    isLoadingUnavailability = false;
    assignmentsError = null;
    unavailabilityError = null;
    offlineSince = null;
    _assignmentsLoadedAt = null;
    unawaited(OfflineCache.clear());

    // Un errore del sistema delle notifiche non deve fermare l'uscita.
    unawaited(
      NotificationService.instance.cancelAllPending().catchError((_) {}),
    );

    notifyListeners();
  }

  // ========================================================

  // INCARICHI CONGREGAZIONE

  // ========================================================

  /// L'ultima richiesta partita: se ne arriva una più vecchia (per
  /// esempio chiesta prima di una risposta) non si usa.
  int _assignmentsRequest = 0;

  Future<void> loadMyAssignments({bool silent = false}) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      assignments.clear();
      _assignmentOverrideKeysById.clear();
      if (!silent) {
        notifyListeners();
      }
      return;
    }

    final request = ++_assignmentsRequest;
    bool isCurrent() =>
        request == _assignmentsRequest &&
        _client.auth.currentUser?.id == user.id;

    if (!silent) {
      isLoadingAssignments = true;
      assignmentsError = null;
      notifyListeners();
    }

    try {
      // Le date spostate arrivano insieme agli incarichi: se manca una
      // delle due risposte restano i dati di prima, mai un incarico
      // scambiato mostrato di nuovo nel giorno vecchio.
      final results = await Future.wait<dynamic>([
        _client.rpc('remind_my_assignments_v2'),
        _loadAssignmentDateOverrides(user.id),
      ], eagerError: true);
      if (!isCurrent()) {
        return;
      }

      final rows = results[0] is List
          ? results[0] as List<dynamic>
          : const <dynamic>[];
      final dateOverrides = results[1] as Map<String, DateTime>;
      _applyAssignmentRows(rows, dateOverrides);

      // Copia sul telefono, per quando manca la connessione.
      _assignmentsLoadedAt = DateTime.now();
      offlineSince = null;
      _saveAssignmentsCopy(user.id);

      assignmentsError = null;
    } catch (error) {
      if (!isCurrent()) {
        return;
      }
      assignmentsError = error.toString();

      // Senza connessione: restano gli incarichi già scaricati, o si
      // prendono dalla copia sul telefono.
      if (isOfflineError(error)) {
        serviceDown = _isServiceDown(error);
        if (assignments.isEmpty) {
          await _restoreAssignmentsFromOfflineCopy(user.id);
        } else {
          offlineSince ??= _assignmentsLoadedAt;
        }
      }
    } finally {
      if (isCurrent()) {
        isLoadingAssignments = false;
        notifyListeners();
      }
    }
  }

  /// Gli ultimi incarichi ricevuti, nel formato del server.
  List<dynamic> _assignmentRows = const [];
  Map<String, DateTime> _assignmentDates = {};

  /// La copia sul telefono segue subito anche una risposta o uno scambio:
  /// se la rete cade prima di ricaricare, alla riapertura non torna il
  /// dato di prima.
  void _saveAssignmentsCopy(String userId) {
    unawaited(
      OfflineCache.save(userId, OfflineCache.assignments, {
        'rows': _assignmentRows,
        'overrides': {
          for (final entry in _assignmentDates.entries)
            entry.key: entry.value.toIso8601String(),
        },
      }),
    );
  }

  /// Trasforma le righe del server negli incarichi, con le date
  /// spostate da chi ha scambiato l'incarico, in ordine di data e ora.
  void _applyAssignmentRows(
    List<dynamic> rows,
    Map<String, DateTime> dateOverrides,
  ) {
    _assignmentRows = rows;
    _assignmentDates = dateOverrides;
    final loaded = <Assignment>[];
    final overrideKeysById = <String, String>{};

    for (final row in rows) {
      if (row is! Map) {
        continue;
      }
      final data = Map<String, dynamic>.from(row);
      final assignment = Assignment.fromRpc(data);
      final overrideKey = _assignmentOverrideKeyFromRow(data);
      if (assignment.id.isNotEmpty) {
        overrideKeysById[assignment.id] = overrideKey;
      }
      final overriddenDate =
          dateOverrides[_assignmentIdOverrideKey(assignment)] ??
          dateOverrides[overrideKey];
      loaded.add(
        overriddenDate == null
            ? assignment
            : _copyAssignmentWithDate(assignment, overriddenDate),
      );
    }

    _sortAssignments(loaded);

    assignments
      ..clear()
      ..addAll(loaded);
    _assignmentOverrideKeysById
      ..clear()
      ..addAll(overrideKeysById);
  }

  static void _sortAssignments(List<Assignment> list) {
    list.sort((a, b) {
      final dateComparison = a.date.compareTo(b.date);
      if (dateComparison != 0) {
        return dateComparison;
      }
      final timeComparison = a.time.compareTo(b.time);
      if (timeComparison != 0) {
        return timeComparison;
      }
      return a.displayTitle.compareTo(b.displayTitle);
    });
  }

  Future<bool> _restoreAssignmentsFromOfflineCopy(String userId) async {
    final copy = await OfflineCache.read(userId, OfflineCache.assignments);
    final data = copy?.data;
    if (copy == null || data is! Map || data['rows'] is! List) {
      return false;
    }

    final overrides = <String, DateTime>{};
    final rawOverrides = data['overrides'];
    if (rawOverrides is Map) {
      rawOverrides.forEach((key, value) {
        final date = DateTime.tryParse(value?.toString() ?? '');
        if (date != null) {
          overrides[key.toString()] = _dateOnly(date);
        }
      });
    }

    _applyAssignmentRows(data['rows'] as List<dynamic>, overrides);
    offlineSince = copy.savedAt;
    return true;
  }

  Future<Map<String, DateTime>> _loadAssignmentDateOverrides(
    String authUserId,
  ) async {
    final result = await _table(
      'assignment_date_overrides',
    ).select('assignment_key, new_date').eq('auth_user_id', authUserId);

    final overrides = <String, DateTime>{};
    for (final row in result) {
      final key = row['assignment_key']?.toString().trim() ?? '';
      final parsedDate = DateTime.tryParse(row['new_date']?.toString() ?? '');
      if (key.isNotEmpty && parsedDate != null) {
        overrides[key] = _dateOnly(parsedDate);
      }
    }
    return overrides;
  }

  /// Sposta un incarico scambiato con un altro fratello al giorno (o,
  /// per i servizi della settimana, alla settimana) scelto. Rimettendolo
  /// al giorno del programma, lo spostamento si cancella.
  Future<void> updateAssignmentDate(String id, DateTime newDate) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw Exception('Utente non autenticato.');
    }

    final assignment = assignmentById(id);
    if (assignment == null) {
      throw Exception('Incarico non trovato.');
    }
    if (!assignment.requiresConfirmation) {
      throw Exception(assignment.confirmationNotRequiredMessage);
    }

    final overrideKey = _assignmentOverrideKeysById[id];
    if (overrideKey == null || overrideKey.isEmpty) {
      throw Exception(
        'Non è stato possibile identificare questo incarico. '
        'Ricarica la Home e riprova.',
      );
    }

    // Due chiavi: quella dell'incarico, che resta la stessa anche se il
    // programma viene corretto (ora, titolo, luogo), e quella usata fin
    // qui dal server per i promemoria.
    final keys = {_assignmentIdOverrideKey(assignment), overrideKey};
    final start = assignment.startFor(newDate);
    final planned = assignment.plannedDate;

    if (_sameDate(start, planned)) {
      await _table('assignment_date_overrides')
          .delete()
          .eq('auth_user_id', user.id)
          .inFilter('assignment_key', keys.toList());
    } else {
      final now = DateTime.now().toUtc().toIso8601String();
      await _table('assignment_date_overrides').upsert([
        for (final key in keys)
          {
            'auth_user_id': user.id,
            'assignment_key': key,
            'new_date': _databaseDate(start),
            'updated_at': now,
          },
      ], onConflict: 'auth_user_id,assignment_key');
    }

    // Si vede subito, anche se la rete cade prima di ricaricare.
    final index = assignments.indexWhere((current) => current.id == id);
    if (index >= 0) {
      assignments[index] = _copyAssignmentWithDate(assignments[index], start);
      _sortAssignments(assignments);
      notifyListeners();
    }
    for (final key in keys) {
      if (_sameDate(start, planned)) {
        _assignmentDates.remove(key);
      } else {
        _assignmentDates[key] = start;
      }
    }
    _saveAssignmentsCopy(user.id);

    // Aveva risposto «Non posso» e poi ha trovato con chi scambiare: nel
    // giorno nuovo ci sarà (e i promemoria ripartono).
    if (assignment.status == AssignmentStatus.unavailable) {
      try {
        await updateAssignmentStatus(id, AssignmentStatus.confirmed);
        return;
      } catch (_) {
        // Lo spostamento è salvato: la risposta si può cambiare a mano.
      }
    }

    // Il resto (ordine, altri dati) si aggiorna senza far aspettare.
    unawaited(loadMyAssignments(silent: true));
  }

  Future<void> updateAssignmentStatus(
    String id,
    AssignmentStatus status, {
    String? note,
  }) async {
    final assignment = assignmentById(id);
    if (assignment == null) {
      throw Exception('Incarico non trovato.');
    }
    if (!assignment.requiresConfirmation) {
      throw Exception(assignment.confirmationNotRequiredMessage);
    }

    final savedNote = status == AssignmentStatus.unavailable
        ? _nullIfEmpty(note)
        : null;

    if (status == AssignmentStatus.pending) {
      await _client.rpc(
        'remind_clear_my_assignment_response_v2',
        params: {'p_assignment_id': id},
      );
    } else {
      await _client.rpc(
        'remind_set_my_assignment_response_v2',
        params: {
          'p_assignment_id': id,
          'p_status': status == AssignmentStatus.confirmed
              ? 'confirmed'
              : 'unavailable',
          'p_note': savedNote,
        },
      );
    }

    // La risposta è salvata: si vede subito, anche se la rete cade prima
    // di ricaricare gli incarichi.
    assignmentById(id)
      ?..status = status
      ..note = savedNote;
    notifyListeners();
    for (final row in _assignmentRows) {
      if (row is Map && row['id']?.toString() == id) {
        row['response_status'] = status.name;
        row['response_note'] = savedNote;
      }
    }
    final userId = _client.auth.currentUser?.id;
    if (userId != null) {
      _saveAssignmentsCopy(userId);
    }

    // Il resto (ordine, altri dati) si aggiorna senza far aspettare.
    unawaited(loadMyAssignments(silent: true));
  }

  // ========================================================

  // IMPEGNI PERSONALI

  // ========================================================

  /// Come [_assignmentsRequest]: vale solo l'ultima richiesta partita.
  int _personalEventsRequest = 0;

  Future<void> loadPersonalEvents({bool silent = false}) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      personalEvents.clear();
      if (!silent) {
        notifyListeners();
      }
      return;
    }

    final request = ++_personalEventsRequest;
    bool isCurrent() =>
        request == _personalEventsRequest &&
        _client.auth.currentUser?.id == user.id;

    final List<dynamic> result;
    try {
      result = await _table('personal_events')
          .select('id, name, assignment, event_date, repetition')
          .eq('auth_user_id', user.id)
          .order('event_date', ascending: true);
    } catch (error) {
      if (!isCurrent()) {
        return;
      }
      // Senza connessione: restano quelli già scaricati, o si prendono
      // dalla copia sul telefono.
      if (isOfflineError(error)) {
        if (personalEvents.isEmpty) {
          await _restorePersonalEventsFromOfflineCopy(user.id);
        }
        notifyListeners();
        return;
      }
      if (!silent) {
        rethrow;
      }
      return;
    }
    if (!isCurrent()) {
      return;
    }

    unawaited(OfflineCache.save(user.id, OfflineCache.personalEvents, result));
    _applyPersonalEventRows(result);
    notifyListeners();
  }

  /// Dopo un'aggiunta o una cancellazione: la copia sul telefono si
  /// aggiorna subito e una lista chiesta prima non vale più.
  void _personalEventsChanged(String userId) {
    _personalEventsRequest++;
    unawaited(
      OfflineCache.save(userId, OfflineCache.personalEvents, [
        for (final event in personalEvents)
          {
            'id': event.id,
            'name': event.name,
            'assignment': event.assignment,
            'event_date': _databaseDate(event.date),
            'repetition': event.repetition,
          },
      ]),
    );
    notifyListeners();
  }

  Future<bool> _restorePersonalEventsFromOfflineCopy(String userId) async {
    final copy = await OfflineCache.read(userId, OfflineCache.personalEvents);
    final rows = copy?.data;
    if (rows is! List) {
      return false;
    }
    _applyPersonalEventRows(rows);
    return true;
  }

  void _applyPersonalEventRows(List<dynamic> result) {
    final loaded = <PersonalEvent>[];
    for (final raw in result) {
      if (raw is! Map) {
        continue;
      }

      final row = Map<String, dynamic>.from(raw);

      final date = DateTime.tryParse(row['event_date']?.toString() ?? '');

      if (date == null) {
        continue;
      }

      loaded.add(
        PersonalEvent(
          id: row['id'].toString(),

          name: row['name']?.toString() ?? 'Impegno personale',

          assignment: _nullIfEmpty(row['assignment']?.toString()),

          date: DateTime(date.year, date.month, date.day),

          repetition: row['repetition']?.toString() ?? 'Mai',
        ),
      );
    }

    personalEvents
      ..clear()
      ..addAll(loaded);
  }

  /// L'impegno di cui non si sa se è stato salvato: la risposta del server
  /// si è persa.
  PersonalEvent? _unsureEvent;

  /// Gli impegni che c'erano prima di quel tentativo.
  Set<String> _eventsBeforeUnsure = {};

  static bool _sameEvent(PersonalEvent? a, PersonalEvent b) =>
      a != null &&
      a.name.trim() == b.name.trim() &&
      _nullIfEmpty(a.assignment) == _nullIfEmpty(b.assignment) &&
      _sameDate(a.date, b.date) &&
      a.repetition == b.repetition;

  Future<void> addPersonalEvent(PersonalEvent event) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw Exception('Devi accedere a Remind.');
    }

    const columns = 'id, name, assignment, event_date, repetition';
    Map<String, dynamic>? inserted;

    // Si riprova dopo una risposta persa: se il primo salvataggio era
    // riuscito, l'impegno non va aggiunto due volte.
    if (_sameEvent(_unsureEvent, event)) {
      final saved = await _table('personal_events')
          .select(columns)
          .eq('auth_user_id', user.id)
          .eq('event_date', _databaseDate(event.date));
      inserted = saved
          .where(
            (row) =>
                !_eventsBeforeUnsure.contains(row['id'].toString()) &&
                row['name']?.toString() == event.name.trim() &&
                row['repetition']?.toString() == event.repetition &&
                _nullIfEmpty(row['assignment']?.toString()) ==
                    _nullIfEmpty(event.assignment),
          )
          .firstOrNull;
    }

    if (inserted == null) {
      try {
        inserted = await _table('personal_events')
            .insert({
              'auth_user_id': user.id,
              'name': event.name.trim(),
              'assignment': _nullIfEmpty(event.assignment),
              'event_date': _databaseDate(event.date),
              'repetition': event.repetition,
            })
            .select(columns)
            .single();
      } catch (error) {
        if (isOfflineError(error)) {
          _unsureEvent = event;
          _eventsBeforeUnsure = {
            for (final current in personalEvents) current.id,
          };
        }
        rethrow;
      }
    }
    _unsureEvent = null;

    final date = DateTime.parse(inserted['event_date'].toString());
    final savedEvent = PersonalEvent(
      id: inserted['id'].toString(),
      name: inserted['name']?.toString() ?? event.name,
      assignment: _nullIfEmpty(inserted['assignment']?.toString()),
      date: DateTime(date.year, date.month, date.day),
      repetition: inserted['repetition']?.toString() ?? event.repetition,
    );

    personalEvents
      ..removeWhere((current) => current.id == savedEvent.id)
      ..add(savedEvent)
      ..sort((a, b) => a.date.compareTo(b.date));

    _personalEventsChanged(user.id);
  }

  Future<void> deletePersonalEvent(String id) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw Exception('Devi accedere a Remind.');
    }

    await _table(
      'personal_events',
    ).delete().eq('id', id).eq('auth_user_id', user.id);

    personalEvents.removeWhere((event) => event.id == id);

    _personalEventsChanged(user.id);
  }

  // ========================================================

  // INDISPONIBILITÀ

  // ========================================================

  /// Come [_assignmentsRequest]: vale solo l'ultima richiesta partita.
  int _unavailabilityRequest = 0;

  Future<void> loadMyUnavailability({bool silent = false}) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      unavailabilityPeriods.clear();
      if (!silent) {
        notifyListeners();
      }
      return;
    }

    final request = ++_unavailabilityRequest;
    bool isCurrent() =>
        request == _unavailabilityRequest &&
        _client.auth.currentUser?.id == user.id;

    if (!silent) {
      isLoadingUnavailability = true;
      unavailabilityError = null;
      notifyListeners();
    }

    try {
      final result = await _client.rpc('remind_my_unavailability_v1');
      if (!isCurrent()) {
        return;
      }

      final loaded = <UnavailabilityPeriod>[
        if (result is List)
          for (final raw in result)
            if (raw is Map)
              UnavailabilityPeriod.fromRpc(Map<String, dynamic>.from(raw)),
      ];

      unavailabilityPeriods
        ..clear()
        ..addAll(loaded);
      unavailabilityError = null;
    } catch (error) {
      if (isCurrent()) {
        unavailabilityError = error.toString();
      }
    } finally {
      if (isCurrent()) {
        isLoadingUnavailability = false;
        notifyListeners();
      }
    }
  }

  Future<void> saveUnavailability({
    String? id,

    required DateTime startDate,

    required DateTime endDate,

    String? note,
  }) async {
    // L'elenco si rilegge anche dopo un errore: se la risposta si è persa
    // per strada, il periodo può essere già salvato.
    try {
      await _client.rpc(
        'remind_save_unavailability_v1',
        params: {
          'p_id': id,
          'p_start_date': _databaseDate(startDate),
          'p_end_date': _databaseDate(endDate),
          'p_note': _nullIfEmpty(note),
        },
      );
    } finally {
      await loadMyUnavailability(silent: true);
    }
  }

  Future<void> deleteUnavailability(String id) async {
    try {
      await _client.rpc(
        'remind_delete_unavailability_v1',
        params: {'p_id': id},
      );
    } finally {
      await loadMyUnavailability(silent: true);
    }
  }

  /// Gli incarichi di quel periodo a cui non si è già risposto «Non posso».
  List<Assignment> assignmentsOverlappingPeriod(DateTime start, DateTime end) {
    final normalizedStart = _dateOnly(start);

    final normalizedEnd = _dateOnly(end);

    return upcomingAssignments.where((assignment) {
      if (!assignment.requiresConfirmation ||
          assignment.status == AssignmentStatus.unavailable) {
        return false;
      }

      final assignmentStart = _dateOnly(assignment.date);

      final assignmentEnd = _dateOnly(assignment.effectiveEndDate);

      return !assignmentEnd.isBefore(normalizedStart) &&
          !assignmentStart.isAfter(normalizedEnd);
    }).toList();
  }

  // ========================================================

  // RIMOZIONE ELEMENTI SCADUTI

  // ========================================================

  void removeExpiredAssignmentsFromMemory() {
    final today = _dateOnly(DateTime.now());

    assignments.removeWhere(
      (assignment) => _dateOnly(assignment.effectiveEndDate).isBefore(today),
    );

    notifyListeners();
  }

  void removeExpiredUnavailabilityFromMemory() {
    final today = _dateOnly(DateTime.now());

    unavailabilityPeriods.removeWhere(
      (period) => _dateOnly(period.endDate).isBefore(today),
    );

    notifyListeners();
  }

  // ========================================================

  // PROFILO

  // ========================================================

  void updateProfile({
    required String newName,

    required String newSurname,

    required String newEmail,

    required String newPin,
  }) {
    name = newName;

    surname = newSurname;

    email = newEmail;

    pin = newPin;

    notifyListeners();
  }

  // ========================================================

  // NOTIFICHE

  // ========================================================

  /// Gli avvisi arrivano solo sull'app installata sul telefono.
  bool get notificationsSupported => PushNotificationService.supportedPlatform;

  /// Gli avvisi sono accesi, ma il telefono blocca le notifiche di
  /// Remind: finché non si consentono, non ne arriva nessuno.
  bool notificationsBlocked = false;

  /// Il telefono limita Remind quando non è aperta: gli avvisi arrivano
  /// solo riaprendola.
  bool limitedInBackground = false;

  bool get _anyReminderOn => notify7Days || notify1Day || notifySameDay;

  /// Questo telefono riceve qualcosa da Remind.
  bool get anyNotificationOn => _anyReminderOn || notifyChanges;

  /// Le modifiche agli avvisi si fanno una alla volta, nell'ordine in
  /// cui si toccano gli interruttori.
  Future<void> _reminderQueue = Future<void>.value();
  int _reminderChanges = 0;

  /// Accende o spegne un avviso ('7_days', '1_day', 'same_day',
  /// 'changes') e dice com'è andata, così la schermata può spiegarlo.
  Future<PushUpdateResult> changeNotificationPreference(
    String preference,
    bool value,
  ) => _changeReminders({preference: value});

  /// Quello che propongono la guida e il primo accesso: il promemoria del
  /// giorno prima e i nuovi incarichi.
  Future<PushUpdateResult> enableReminders() =>
      _changeReminders(const {'1_day': true, 'changes': true});

  /// Gli interruttori si muovono subito e tornano indietro solo se non è
  /// stato possibile.
  Future<PushUpdateResult> _changeReminders(Map<String, bool> values) {
    values.forEach(_setReminder);
    _reminderChanges++;
    notifyListeners();

    final change = _reminderQueue.then((_) async {
      final result = await _saveReminders(values);
      _reminderChanges--;
      await _showSavedReminders();
      if (result == PushUpdateResult.permissionDenied) {
        _blockedReminders = {..._blockedReminders, ...values};
      } else if (values.containsValue(true)) {
        _blockedReminders = const {};
      } else {
        _blockedReminders = {..._blockedReminders}
          ..removeWhere((preference, _) => values.containsKey(preference));
      }
      await _checkNotificationPermission();
      notifyListeners();
      if (result == PushUpdateResult.updated) {
        unawaited(loadNextReminder());
      }
      return result;
    });
    _reminderQueue = change.then((_) {}, onError: (_) {});
    return change;
  }

  /// Gli avvisi che non si sono accesi perché il telefono blocca le
  /// notifiche.
  Map<String, bool> _blockedReminders = const {};
  int _blockedAttempts = 0;

  /// Tornando dalle impostazioni del telefono con le notifiche consentite,
  /// gli avvisi chiesti prima si accendono da soli. Dice com'è andata, o
  /// null se non c'era niente da accendere.
  Future<PushUpdateResult?> enableBlockedReminder() async {
    final values = _blockedReminders;
    if (values.isEmpty ||
        !await PushNotificationService.instance.notificationsAllowed()) {
      return null;
    }
    _blockedReminders = const {};
    final result = await _changeReminders(values);
    // Rete lenta: si riprova al prossimo ritorno, ma non all'infinito.
    if (result == PushUpdateResult.failed && ++_blockedAttempts < 3) {
      _blockedReminders = values;
    } else {
      _blockedAttempts = 0;
    }
    return result;
  }

  void _setReminder(String preference, bool value) {
    switch (preference) {
      case '7_days':
        notify7Days = value;
      case '1_day':
        notify1Day = value;
      case 'same_day':
        notifySameDay = value;
      case 'changes':
        notifyChanges = value;
    }
  }

  /// Gli interruttori come sono salvati su questo telefono. Mentre se ne
  /// cambia uno (il telefono chiede il permesso e Remind torna in primo
  /// piano) vale quello appena toccato.
  Future<void> _showSavedReminders() async {
    try {
      final saved = await PushNotificationService.instance.loadPreferences();
      if (_reminderChanges > 0) {
        return;
      }
      notify7Days = saved.sevenDaysBefore;
      notify1Day = saved.oneDayBefore;
      notifySameDay = saved.sameDay;
      notifyChanges = saved.changes;
    } catch (_) {
      // Restano gli interruttori di prima.
    }
  }

  Future<PushUpdateResult> _saveReminders(Map<String, bool> values) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      return PushUpdateResult.failed;
    }

    try {
      final result = await PushNotificationService.instance.updatePreferences(
        values,
      );
      if (result == PushUpdateResult.updated) {
        _saveProfileCopy(user.id);
        await markRemindersOffered();
      }
      return result;
    } catch (error) {
      // Se Firebase, Supabase o la rete non sono disponibili, la
      // preferenza resta com'era.
      debugPrint('Remind: avviso non salvato: $error');
      return PushUpdateResult.failed;
    }
  }

  Future<void> _loadNotificationPreferences() async {
    final push = PushNotificationService.instance;
    push.receivesUnavailabilityAlerts = isResponsible;

    await _showSavedReminders();
    await _checkNotificationPermission();

    // Aggiorna il token, il fuso orario e l'ultimo accesso del telefono e
    // toglie i promemoria programmati dalle versioni di una volta. Non
    // chiede permessi e non fa aspettare.
    unawaited(push.refreshCurrentDeviceRegistration().catchError((_) {}));
    unawaited(
      NotificationService.instance.cancelAllPending().catchError((_) {}),
    );
  }

  Future<void> _checkNotificationPermission() async {
    final push = PushNotificationService.instance;
    final on = anyNotificationOn;
    final blocked = on && !await push.notificationsAllowed();
    final limited = on && !blocked && await push.limitedInBackground();
    notificationsBlocked = blocked;
    limitedInBackground = limited;
  }

  // ========================================================
  // PROSSIMO AVVISO
  // ========================================================

  /// Il prossimo promemoria che arriverà su questo telefono: null se per
  /// ora non c'è niente da ricordare. Vale solo se [nextReminderKnown].
  NextReminder? nextReminder;
  bool nextReminderKnown = false;
  int _nextReminderRequest = 0;

  Future<void> loadNextReminder() async {
    if (!notificationsSupported) {
      return;
    }
    final request = ++_nextReminderRequest;
    NextReminder? next;
    var known = false;
    if (_anyReminderOn) {
      try {
        next = await PushNotificationService.instance.nextReminder();
        known = true;
      } catch (_) {
        // Senza connessione resta la spiegazione di sempre.
      }
    }
    if (request != _nextReminderRequest) {
      return;
    }
    nextReminder = next;
    nextReminderKnown = known;
    notifyListeners();
  }

  // ========================================================
  // AVVISO DI PROVA
  // ========================================================

  /// Com'è andato l'avviso di prova chiesto dal Profilo.
  TestPush testPush = TestPush.none;
  int _testPushRequest = 0;

  /// Mentre lo si aspettava, Remind è stata messa da parte: l'avviso lo ha
  /// mostrato il telefono, e forse è già stato tolto.
  bool _leftDuringTest = false;

  void _setTestPush(TestPush value) {
    testPush = value;
    notifyListeners();
  }

  Future<void> sendTestPush() async {
    final request = ++_testPushRequest;
    bool waiting() =>
        request == _testPushRequest && testPush == TestPush.coming;

    final push = PushNotificationService.instance;
    push.onTestArrived = () {
      if (request == _testPushRequest) {
        _setTestPush(TestPush.arrived);
      }
    };
    _leftDuringTest = false;
    _setTestPush(TestPush.coming);

    var sent = false;
    try {
      sent = await push.requestTestPush();
    } catch (error) {
      debugPrint('Remind: avviso di prova non chiesto: $error');
    }
    if (!waiting()) {
      return;
    }
    if (!sent) {
      _setTestPush(TestPush.failed);
      return;
    }

    // Di solito arriva in una decina di secondi.
    await Future<void>.delayed(const Duration(seconds: 40));
    if (waiting()) {
      _setTestPush(_leftDuringTest ? TestPush.unsure : TestPush.missing);
    }
  }

  /// Remind è stata messa da parte, o riaperta, mentre si aspettava.
  Future<void> followTestPush({required bool inForeground}) async {
    if (testPush == TestPush.none || testPush == TestPush.arrived) {
      return;
    }
    if (!inForeground) {
      _leftDuringTest = true;
      return;
    }
    final request = _testPushRequest;
    if (await PushNotificationService.instance.testIsShowing() &&
        request == _testPushRequest) {
      _setTestPush(TestPush.arrived);
    }
  }

  /// La pagina delle notifiche di Remind, nelle impostazioni del telefono.
  Future<bool> openNotificationSettings() =>
      NotificationService.instance.openSystemSettings();

  /// La pagina di Remind nelle impostazioni del telefono: lì si trova la
  /// batteria.
  Future<bool> openPhoneSettings() => PhoneService.openAppSettings();

  // ========================================================
  // PRIMO ACCESSO: LA GUIDA E I PROMEMORIA
  // ========================================================

  static const String _guideSeenKey = 'remind_guide_seen';

  /// La guida si apre da sola una volta per persona su ogni telefono: chi
  /// aveva già un profilo non l'ha mai vista.
  Future<bool> shouldShowGuide() async {
    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) {
        return false;
      }
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool('$_guideSeenKey.$userId') != true;
    } catch (_) {
      return false;
    }
  }

  Future<void> markGuideSeen() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_guideSeenKey.$userId', true);
  }

  static const String _remindersOfferedKey = 'remind_reminders_offered';

  /// Su un telefono nuovo gli avvisi sono spenti: Remind li propone una
  /// volta sola, dopo il primo accesso.
  Future<bool> shouldOfferReminders() async {
    final postponedOn = _offerPostponedOn;
    if (!notificationsSupported ||
        anyNotificationOn ||
        postponedOn != null && _sameDate(postponedOn, DateTime.now())) {
      return false;
    }
    _offerPostponedOn = null;
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      return false;
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_remindersOfferedKey.$userId') != true;
  }

  DateTime? _offerPostponedOn;

  /// Accenderli non è riuscito: la proposta torna un altro giorno o alla
  /// prossima apertura di Remind, non subito dopo.
  void offerRemindersNextTime() {
    _offerPostponedOn = DateTime.now();
    unawaited(_forgetReminderOffer().catchError((_) {}));
  }

  Future<void> _forgetReminderOffer() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_remindersOfferedKey.$userId');
  }

  bool get reminderOfferPostponed => _offerPostponedOn != null;

  Future<void> markRemindersOffered() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_remindersOfferedKey.$userId', true);
  }

  // ========================================================

  // HELPERS INCARICHI

  // ========================================================

  static Assignment _copyAssignmentWithDate(
    Assignment source,
    DateTime newDate,
  ) {
    final start = _dateOnly(newDate);
    final days = _daysBetween(source.date, start);
    final planned = source.plannedDate;

    return Assignment(
      id: source.id,
      type: source.type,
      title: source.title,
      date: start,
      endDate: source.endDate == null ? null : _addDays(source.endDate!, days),
      movedFrom: _sameDate(planned, start) ? null : planned,
      time: source.time,
      durationMinutes: source.durationMinutes,
      location: source.location,
      primaryName: source.primaryName,
      assistantName: source.assistantName,
      role: source.role,
      status: source.status,
      note: source.note,
    );
  }

  /// La chiave dello spostamento legata all'incarico.
  static String _assignmentIdOverrideKey(Assignment assignment) =>
      'id|${assignment.id}|${assignment.isAssistant ? 'assistant' : 'primary'}';

  static String _assignmentOverrideKeyFromRow(Map<String, dynamic> row) {
    final sourceDocumentKey = _overrideKeyPart(row['source_document_key']);

    final sourceItemKey = _overrideKeyPart(row['source_item_key']);

    final role = _overrideKeyPart(row['my_role'] ?? row['role']);

    if (sourceDocumentKey.isNotEmpty && sourceItemKey.isNotEmpty) {
      return 'source|'
          '$sourceDocumentKey|'
          '$sourceItemKey|'
          '$role';
    }

    return <String>[
      'fallback',

      _overrideKeyPart(row['assignment_type'] ?? row['type']),

      _overrideKeyPart(row['title']),

      _overrideKeyPart(row['assignment_date'] ?? row['date']),

      _overrideKeyPart(row['start_time'] ?? row['time']),

      _overrideKeyPart(row['location']),

      _overrideKeyPart(row['duration_minutes'] ?? row['durationMinutes']),

      role,
    ].join('|');
  }

  static String _overrideKeyPart(Object? value) {
    return (value?.toString() ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('’', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll('|', '/');
  }

  // ========================================================

  // HELPERS RIPETIZIONE IMPEGNI PERSONALI

  // ========================================================

  static PersonalEvent _copyPersonalEventWithDate(
    PersonalEvent source,

    DateTime newDate,
  ) {
    return PersonalEvent(
      id: source.id,

      name: source.name,

      assignment: source.assignment,

      date: _dateOnly(newDate),

      repetition: source.repetition,
    );
  }

  static DateTime? _nextPersonalEventOccurrenceOnOrAfter(
    PersonalEvent event,

    DateTime from,
  ) {
    final start = _dateOnly(event.date);

    final target = _dateOnly(from);

    final repetition = event.repetition.trim();

    if (repetition == 'Mai') {
      if (start.isBefore(target)) {
        return null;
      }

      return start;
    }

    if (!target.isAfter(start)) {
      return start;
    }

    switch (repetition) {
      case 'Ogni giorno':
        return target;

      case 'Ogni settimana':
        return _nextFixedDayOccurrence(
          start: start,

          target: target,

          intervalDays: 7,
        );

      case 'Ogni 2 settimane':
        return _nextFixedDayOccurrence(
          start: start,

          target: target,

          intervalDays: 14,
        );

      case 'Ogni mese':
        return _nextMonthlyOccurrence(start: start, target: target);

      case 'Ogni anno':
        return _nextYearlyOccurrence(start: start, target: target);

      default:
        if (start.isBefore(target)) {
          return null;
        }

        return start;
    }
  }

  static DateTime _nextFixedDayOccurrence({
    required DateTime start,
    required DateTime target,
    required int intervalDays,
  }) {
    final remainder = _daysBetween(start, target) % intervalDays;
    return remainder == 0 ? target : _addDays(target, intervalDays - remainder);
  }

  /// Giorni di calendario tra due date. Non si contano le ore: quando
  /// cambia l'ora legale un giorno ne dura 23 o 25.
  static int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

  static DateTime _addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  static DateTime _nextMonthlyOccurrence({
    required DateTime start,

    required DateTime target,
  }) {
    var monthOffset =
        (target.year - start.year) * 12 + target.month - start.month;

    if (monthOffset < 0) {
      monthOffset = 0;
    }

    var candidate = _monthlyOccurrence(start, monthOffset);

    if (candidate.isBefore(target)) {
      candidate = _monthlyOccurrence(start, monthOffset + 1);
    }

    return candidate;
  }

  static DateTime _monthlyOccurrence(DateTime start, int monthOffset) {
    final targetMonth = DateTime(start.year, start.month + monthOffset, 1);

    final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;

    final day = start.day <= lastDay ? start.day : lastDay;

    return DateTime(targetMonth.year, targetMonth.month, day);
  }

  static DateTime _nextYearlyOccurrence({
    required DateTime start,

    required DateTime target,
  }) {
    var year = target.year;

    if (year < start.year) {
      year = start.year;
    }

    var candidate = _yearlyOccurrence(start, year);

    if (candidate.isBefore(target)) {
      candidate = _yearlyOccurrence(start, year + 1);
    }

    return candidate;
  }

  static DateTime _yearlyOccurrence(DateTime start, int year) {
    final lastDay = DateTime(year, start.month + 1, 0).day;

    final day = start.day <= lastDay ? start.day : lastDay;

    return DateTime(year, start.month, day);
  }

  static bool _sameDate(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  static String _databaseDate(DateTime date) {
    final year = date.year.toString();

    final month = date.month.toString().padLeft(2, '0');

    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  static String? _nullIfEmpty(String? value) {
    final normalized = value?.trim();

    if (normalized == null || normalized.isEmpty) {
      return null;
    }

    return normalized;
  }
}

// ==========================================================

// APPSCOPE

// ==========================================================

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState notifier, required super.child})
    : super(notifier: notifier);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();

    assert(scope != null, 'AppScope non trovato nel widget tree.');

    return scope!.notifier!;
  }
}
