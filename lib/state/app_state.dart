import 'dart:async';

import 'package:flutter/material.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/assignment.dart';

import '../models/personal_event.dart';

import '../models/unavailability_period.dart';

import '../services/notification_service.dart';

import '../services/push_notification_service.dart';

class NewAssignmentNotice {

  final String id;

  final String type;

  final String? title;

  final DateTime date;

  final String time;

  final String? location;

  final bool isAssistant;

  const NewAssignmentNotice({

    required this.id,

    required this.type,

    required this.title,

    required this.date,

    required this.time,

    required this.location,

    required this.isAssistant,

  });

  factory NewAssignmentNotice.fromMap(

    Map<String, dynamic> row,

  ) {

    final rawDate =

        row['assignment_date']?.toString() ?? '';

    final parsedDate =

        DateTime.tryParse(rawDate);

    final rawType =

        row['assignment_type']?.toString().trim() ?? '';

    final rawTime =

        row['start_time']?.toString().trim() ?? '';

    final time = rawTime.isEmpty

        ? ''

        : rawTime.length >= 5

            ? rawTime.substring(0, 5)

            : rawTime;

    String? nullableText(

      Object? value,

    ) {

      final text =

          value?.toString().trim() ?? '';

      return text.isEmpty

          ? null

          : text;

    }

    return NewAssignmentNotice(

      id:

          row['id']?.toString() ?? '',

      type:

          rawType.isNotEmpty

              ? rawType

              : 'Incarico',

      title:

          nullableText(

        row['title'],

      ),

      date:

          parsedDate == null

              ? DateTime.now()

              : DateTime(

                  parsedDate.year,

                  parsedDate.month,

                  parsedDate.day,

                ),

      time:

          time,

      location:

          nullableText(

        row['location'],

      ),

      isAssistant:

          row['my_role']

                  ?.toString()

                  .toLowerCase() ==

              'assistant',

    );

  }

  String get displayTitle {

    final value =

        title?.trim() ?? '';

    return value.isNotEmpty

        ? value

        : type;

  }

}

class AppState extends ChangeNotifier {

  // ========================================================

  // PROFILO

  // ========================================================

  String name = '';

  String surname = '';

  String email = '';

  String pin = '';

  String congregation =

      'Francavilla in Sinni';

  String role = 'member';

  // ========================================================

  // NOTIFICHE

  // ========================================================

  bool notify7Days = false;

  bool notify1Day = false;

  bool notifySameDay = false;

  // ========================================================

  // DATI

  // ========================================================

  final List<Assignment>

      assignments = [];

  final Map<String, String>

      _assignmentOverrideKeysById =

      {};

  final List<PersonalEvent>

      personalEvents = [];

  final List<NewAssignmentNotice>

      _pendingNewAssignmentNotices =

      [];

  List<NewAssignmentNotice>

      get pendingNewAssignmentNotices =>

          List<NewAssignmentNotice>.unmodifiable(

            _pendingNewAssignmentNotices,

          );

  bool get hasPendingNewAssignmentNotices =>

      _pendingNewAssignmentNotices

          .isNotEmpty;

  final List<UnavailabilityPeriod>

      unavailabilityPeriods = [];

  bool isLoadingAssignments =

      false;

  String? assignmentsError;

  bool isLoadingUnavailability =

      false;

  String? unavailabilityError;

  // ========================================================

  // SUPABASE

  // ========================================================

  SupabaseClient get _client =>

      Supabase.instance.client;

  // ========================================================

  // GETTER

  // ========================================================

  String get fullName {

    return '$name $surname'.trim();

  }

  bool get isResponsible {

    return role == 'admin' ||

        role == 'responsible';

  }

  List<Assignment>

      get upcomingAssignments {

    final today =

        _dateOnly(

      DateTime.now(),

    );

    final result =

        assignments.where(

      (

        assignment,

      ) {

        final lastDate =

            _dateOnly(

          assignment

              .effectiveEndDate,

        );

        return !lastDate

            .isBefore(

          today,

        );

      },

    ).toList();

    result.sort(

      (

        a,

        b,

      ) {

        final dateComparison =

            a.date.compareTo(

          b.date,

        );

        if (dateComparison !=

            0) {

          return dateComparison;

        }

        return a.time.compareTo(

          b.time,

        );

      },

    );

    return result;

  }

  // ========================================================

  // IMPEGNI PERSONALI - OCCORRENZE FUTURE

  // ========================================================

  List<PersonalEvent>

      get upcomingPersonalEvents {

    final today =

        _dateOnly(

      DateTime.now(),

    );

    final result =

        <PersonalEvent>[];

    for (final event

        in personalEvents) {

      final nextDate =

          _nextPersonalEventOccurrenceOnOrAfter(

        event,

        today,

      );

      if (nextDate == null) {

        continue;

      }

      result.add(

        _copyPersonalEventWithDate(

          event,

          nextDate,

        ),

      );

    }

    result.sort(

      (

        a,

        b,

      ) {

        final dateComparison =

            a.date.compareTo(

          b.date,

        );

        if (dateComparison != 0) {

          return dateComparison;

        }

        return a.name.compareTo(

          b.name,

        );

      },

    );

    return result;

  }

  List<PersonalEvent>

      personalEventsForDay(

    DateTime date,

  ) {

    final day =

        _dateOnly(

      date,

    );

    final result =

        <PersonalEvent>[];

    for (final event

        in personalEvents) {

      final occurrence =

          _nextPersonalEventOccurrenceOnOrAfter(

        event,

        day,

      );

      if (occurrence == null ||

          !_sameDate(

            occurrence,

            day,

          )) {

        continue;

      }

      result.add(

        _copyPersonalEventWithDate(

          event,

          occurrence,

        ),

      );

    }

    result.sort(

      (

        a,

        b,

      ) =>

          a.name.compareTo(

        b.name,

      ),

    );

    return result;

  }

  List<PersonalEvent>

      personalEventsForMonth(

    DateTime month,

  ) {

    final firstDay =

        DateTime(

      month.year,

      month.month,

      1,

    );

    final lastDay =

        DateTime(

      month.year,

      month.month + 1,

      0,

    );

    final result =

        <PersonalEvent>[];

    for (final event

        in personalEvents) {

      var occurrence =

          _nextPersonalEventOccurrenceOnOrAfter(

        event,

        firstDay,

      );

      while (occurrence != null &&

          !occurrence.isAfter(

            lastDay,

          )) {

        result.add(

          _copyPersonalEventWithDate(

            event,

            occurrence,

          ),

        );

        occurrence =

            _nextPersonalEventOccurrenceOnOrAfter(

          event,

          occurrence.add(

            const Duration(

              days: 1,

            ),

          ),

        );

      }

    }

    result.sort(

      (

        a,

        b,

      ) {

        final dateComparison =

            a.date.compareTo(

          b.date,

        );

        if (dateComparison != 0) {

          return dateComparison;

        }

        return a.name.compareTo(

          b.name,

        );

      },

    );

    return result;

  }

  List<UnavailabilityPeriod>

      get upcomingUnavailabilityPeriods {

    final today =

        _dateOnly(

      DateTime.now(),

    );

    final result =

        unavailabilityPeriods

            .where(

      (

        period,

      ) =>

          !_dateOnly(

            period.endDate,

          ).isBefore(

            today,

          ),

    )

            .toList();

    result.sort(

      (

        a,

        b,

      ) {

        final comparison =

            a.startDate.compareTo(

          b.startDate,

        );

        if (comparison != 0) {

          return comparison;

        }

        return a.endDate.compareTo(

          b.endDate,

        );

      },

    );

    return result;

  }

  UnavailabilityPeriod?

      get activeUnavailabilityToday {

    final today =

        _dateOnly(

      DateTime.now(),

    );

    for (final period

        in unavailabilityPeriods) {

      if (period.contains(

        today,

      )) {

        return period;

      }

    }

    return null;

  }

  Assignment? assignmentById(

    String id,

  ) {

    for (final assignment

        in assignments) {

      if (assignment.id == id) {

        return assignment;

      }

    }

    return null;

  }

  PersonalEvent?

      personalEventById(

    String id,

  ) {

    for (final event

        in personalEvents) {

      if (event.id == id) {

        return event;

      }

    }

    return null;

  }

  UnavailabilityPeriod?

      unavailabilityById(

    String id,

  ) {

    for (final period

        in unavailabilityPeriods) {

      if (period.id == id) {

        return period;

      }

    }

    return null;

  }

  // ========================================================

  // CARICAMENTO PROFILO

  // ========================================================

  Future<bool>

      loadCurrentUserData() async {

    final user =

        _client.auth.currentUser;

    if (user == null) {

      clearRemoteData();

      return false;

    }

    try {

      final profile =

          await _client

              .from(

                'profiles',

              )

              .select(

                'member_id, role',

              )

              .eq(

                'auth_user_id',

                user.id,

              )

              .maybeSingle();

      if (profile == null) {

        clearRemoteData();

        return false;

      }

      final memberId =

          profile['member_id']

              ?.toString();

      if (memberId == null ||

          memberId.isEmpty) {

        clearRemoteData();

        return false;

      }

      final member =

          await _client

              .from(

                'members',

              )

              .select(

                'first_name, last_name, congregation_id',

              )

              .eq(

                'id',

                memberId,

              )

              .maybeSingle();

      if (member == null) {

        clearRemoteData();

        return false;

      }

      name =

          member['first_name']

                  ?.toString() ??

              '';

      surname =

          member['last_name']

                  ?.toString() ??

              '';

      email =

          user.email ?? '';

      role =

          profile['role']

                  ?.toString() ??

              'member';

      final congregationId =

          member['congregation_id']

              ?.toString();

      if (congregationId != null &&

          congregationId.isNotEmpty) {

        final congregationRow =

            await _client

                .from(

                  'congregations',

                )

                .select(

                  'name',

                )

                .eq(

                  'id',

                  congregationId,

                )

                .maybeSingle();

        if (congregationRow !=

            null) {

          congregation =

              congregationRow[

                          'name']

                      ?.toString() ??

                  congregation;

        }

      }

      try {

        await _client.rpc(

          'touch_last_seen',

        );

      } catch (_) {

        // Non impedisce l'accesso.

      }

      await _loadNotificationPreferences();

      await loadMyAssignments(

        silent: true,

      );

      await loadPersonalEvents(

        silent: true,

      );

      try {

        await loadNewAssignmentDigest(

          silent: true,

        );

      } catch (_) {

        _pendingNewAssignmentNotices

            .clear();

      }

      notifyListeners();

      return true;

    } catch (_) {

      return false;

    }

  }

  // ========================================================

  // RIEPILOGO NUOVI INCARICHI

  // ========================================================

  Future<void>

      loadNewAssignmentDigest({

    bool silent = false,

  }) async {

    final user =

        _client.auth.currentUser;

    if (user == null) {

      _pendingNewAssignmentNotices

          .clear();

      if (!silent) {

        notifyListeners();

      }

      return;

    }

    final result =

        await _client.rpc(

      'remind_take_new_assignment_digest_v1',

    );

    final loaded =

        <NewAssignmentNotice>[];

    if (result is List) {

      for (final raw

          in result) {

        if (raw is Map) {

          loaded.add(

            NewAssignmentNotice

                .fromMap(

              Map<String,

                  dynamic>.from(

                raw,

              ),

            ),

          );

        }

      }

    }

    loaded.sort(

      (

        a,

        b,

      ) {

        final dateComparison =

            a.date.compareTo(

          b.date,

        );

        if (dateComparison != 0) {

          return dateComparison;

        }

        return a.time.compareTo(

          b.time,

        );

      },

    );

    _pendingNewAssignmentNotices

      ..clear()

      ..addAll(

        loaded,

      );

    if (!silent) {

      notifyListeners();

    }

  }

  List<NewAssignmentNotice>

      consumeNewAssignmentDigest() {

    final result =

        List<NewAssignmentNotice>.from(

      _pendingNewAssignmentNotices,

    );

    _pendingNewAssignmentNotices

        .clear();

    return result;

  }

  // ========================================================

  // PULIZIA DATI AL LOGOUT

  // ========================================================

  void clearRemoteData() {

    name = '';

    surname = '';

    email = '';

    pin = '';

    role = 'member';

    notify7Days = false;

    notify1Day = false;

    notifySameDay = false;

    assignments.clear();

    _assignmentOverrideKeysById

        .clear();

    personalEvents.clear();

    _pendingNewAssignmentNotices

        .clear();

    unavailabilityPeriods

        .clear();

    assignmentsError = null;

    unavailabilityError = null;

    unawaited(

      NotificationService

          .instance

          .cancelAllPending(),

    );

    notifyListeners();

  }

  // ========================================================

  // INCARICHI CONGREGAZIONE

  // ========================================================

  Future<void> loadMyAssignments({

    bool silent = false,

  }) async {

    final user =

        _client.auth.currentUser;

    if (user == null) {

      assignments.clear();

      _assignmentOverrideKeysById

          .clear();

      if (!silent) {

        notifyListeners();

      }

      return;

    }

    if (!silent) {

      isLoadingAssignments =

          true;

      assignmentsError =

          null;

      notifyListeners();

    }

    try {

      final result =

          await _client.rpc(

        'remind_my_assignments_v2',

      );

      final dateOverrides =

          await _loadAssignmentDateOverrides(

        user.id,

      );

      final loaded =

          <Assignment>[];

      final overrideKeysById =

          <String, String>{};

      if (result is List) {

        for (final row

            in result) {

          if (row is! Map) {

            continue;

          }

          final data =

              Map<String,

                  dynamic>.from(

            row,

          );

          final assignment =

              Assignment.fromRpc(

            data,

          );

          final overrideKey =

              _assignmentOverrideKeyFromRow(

            data,

          );

          if (assignment

              .id.isNotEmpty) {

            overrideKeysById[

                    assignment.id] =

                overrideKey;

          }

          final overriddenDate =

              dateOverrides[

                  overrideKey];

          loaded.add(

            overriddenDate == null

                ? assignment

                : _copyAssignmentWithDate(

                    assignment,

                    overriddenDate,

                  ),

          );

        }

      }

      loaded.sort(

        (

          a,

          b,

        ) {

          final dateComparison =

              a.date.compareTo(

            b.date,

          );

          if (dateComparison !=

              0) {

            return dateComparison;

          }

          final timeComparison =

              a.time.compareTo(

            b.time,

          );

          if (timeComparison !=

              0) {

            return timeComparison;

          }

          return a.displayTitle

              .compareTo(

            b.displayTitle,

          );

        },

      );

      assignments

        ..clear()

        ..addAll(

          loaded,

        );

      _assignmentOverrideKeysById

        ..clear()

        ..addAll(

          overrideKeysById,

        );

      try {

        await _rescheduleAssignmentNotifications();

      } catch (_) {

        // Le notifiche non devono impedire

        // il caricamento degli incarichi.

      }

      assignmentsError =

          null;

    } catch (error) {

      assignmentsError =

          error.toString();

    } finally {

      isLoadingAssignments =

          false;

      notifyListeners();

    }

  }

  Future<Map<String, DateTime>>

      _loadAssignmentDateOverrides(

    String authUserId,

  ) async {

    try {

      final result =

          await _client

              .from(

                'assignment_date_overrides',

              )

              .select(

                'assignment_key, new_date',

              )

              .eq(

                'auth_user_id',

                authUserId,

              );

      final overrides =

          <String, DateTime>{};

      for (final row

          in result) {

        final key =

            row['assignment_key']

                    ?.toString()

                    .trim() ??

                '';

        final parsedDate =

            DateTime.tryParse(

          row['new_date']

                  ?.toString() ??

              '',

        );

        if (key.isEmpty ||

            parsedDate == null) {

          continue;

        }

        overrides[key] =

            _dateOnly(

          parsedDate,

        );

      }

      return overrides;

    } catch (_) {

      return <String, DateTime>{};

    }

  }

  Future<void>

      updateAssignmentDate(

    String id,

    DateTime newDate,

  ) async {

    final user =

        _client.auth.currentUser;

    if (user == null) {

      throw Exception(

        'Utente non autenticato.',

      );

    }

    final assignment =

        assignmentById(

      id,

    );

    if (assignment == null) {

      throw Exception(

        'Incarico non trovato.',

      );

    }

    if (!assignment

        .requiresConfirmation) {

      throw Exception(

        assignment

            .confirmationNotRequiredMessage,

      );

    }

    final overrideKey =

        _assignmentOverrideKeysById[

            id];

    if (overrideKey == null ||

        overrideKey.isEmpty) {

      throw Exception(

        'Non è stato possibile identificare questo incarico. '

        'Ricarica la Home e riprova.',

      );

    }

    final normalizedDate =

        _dateOnly(

      newDate,

    );

    await _client

        .from(

          'assignment_date_overrides',

        )

        .upsert(

      {

        'auth_user_id':

            user.id,

        'assignment_key':

            overrideKey,

        'new_date':

            _databaseDate(

          normalizedDate,

        ),

        'updated_at':

            DateTime.now()

                .toUtc()

                .toIso8601String(),

      },

      onConflict:

          'auth_user_id,assignment_key',

    );

    await loadMyAssignments(

      silent: true,

    );

  }

  Future<void>

      updateAssignmentStatus(

    String id,

    AssignmentStatus status, {

    String? note,

  }) async {

    final assignment =

        assignmentById(

      id,

    );

    if (assignment == null) {

      throw Exception(

        'Incarico non trovato.',

      );

    }

    if (!assignment

        .requiresConfirmation) {

      throw Exception(

        assignment

            .confirmationNotRequiredMessage,

      );

    }

    if (status ==

        AssignmentStatus.pending) {

      await _client.rpc(

        'remind_clear_my_assignment_response_v2',

        params: {

          'p_assignment_id':

              id,

        },

      );

    } else {

      final statusText =

          switch (status) {

        AssignmentStatus.confirmed =>

          'confirmed',

        AssignmentStatus.unavailable =>

          'unavailable',

        AssignmentStatus.pending =>

          'pending',

      };

      await _client.rpc(

        'remind_set_my_assignment_response_v2',

        params: {

          'p_assignment_id':

              id,

          'p_status':

              statusText,

          'p_note':

              status ==

                      AssignmentStatus

                          .unavailable

                  ? _nullIfEmpty(

                      note,

                    )

                  : null,

        },

      );

    }

    await loadMyAssignments(

      silent: true,

    );

  }

  // ========================================================

  // IMPEGNI PERSONALI

  // ========================================================

  Future<void>

      loadPersonalEvents({

    bool silent = false,

  }) async {

    final user =

        _client.auth.currentUser;

    if (user == null) {

      personalEvents.clear();

      if (!silent) {

        notifyListeners();

      }

      return;

    }

    final result =

        await _client

            .from(

              'personal_events',

            )

            .select(

              'id, name, assignment, event_date, repetition',

            )

            .eq(

              'auth_user_id',

              user.id,

            )

            .order(

              'event_date',

              ascending: true,

            );

    final loaded =

        <PersonalEvent>[];

    for (final raw

        in result) {

      final row =

          Map<String,

              dynamic>.from(

        raw,

      );

      final date =

          DateTime.tryParse(

        row['event_date']

                ?.toString() ??

            '',

      );

      if (date == null) {

        continue;

      }

      loaded.add(

        PersonalEvent(

          id:

              row['id']

                  .toString(),

          name:

              row['name']

                      ?.toString() ??

                  'Impegno personale',

          assignment:

              _nullIfEmpty(

            row['assignment']

                ?.toString(),

          ),

          date:

              DateTime(

            date.year,

            date.month,

            date.day,

          ),

          repetition:

              row['repetition']

                      ?.toString() ??

                  'Mai',

        ),

      );

    }

    personalEvents

      ..clear()

      ..addAll(

        loaded,

      );

    notifyListeners();

  }

  Future<void>

      addPersonalEvent(

    PersonalEvent event,

  ) async {

    final user =

        _client.auth.currentUser;

    if (user == null) {

      throw Exception(

        'Devi accedere a Remind.',

      );

    }

    final inserted =

        await _client

            .from(

              'personal_events',

            )

            .insert({

              'auth_user_id':

                  user.id,

              'name':

                  event.name.trim(),

              'assignment':

                  _nullIfEmpty(

                event.assignment,

              ),

              'event_date':

                  _databaseDate(

                event.date,

              ),

              'repetition':

                  event.repetition,

            })

            .select(

              'id, name, assignment, event_date, repetition',

            )

            .single();

    final date =

        DateTime.parse(

      inserted['event_date']

          .toString(),

    );

    final savedEvent =

        PersonalEvent(

      id:

          inserted['id']

              .toString(),

      name:

          inserted['name']

                  ?.toString() ??

              event.name,

      assignment:

          _nullIfEmpty(

        inserted['assignment']

            ?.toString(),

      ),

      date:

          DateTime(

        date.year,

        date.month,

        date.day,

      ),

      repetition:

          inserted['repetition']

                  ?.toString() ??

              event.repetition,

    );

    personalEvents.removeWhere(

      (

        current,

      ) =>

          current.id ==

          savedEvent.id,

    );

    personalEvents.add(

      savedEvent,

    );

    personalEvents.sort(

      (

        a,

        b,

      ) =>

          a.date.compareTo(

        b.date,

      ),

    );

    notifyListeners();

  }

  Future<void>

      deletePersonalEvent(

    String id,

  ) async {

    final user =

        _client.auth.currentUser;

    if (user == null) {

      throw Exception(

        'Devi accedere a Remind.',

      );

    }

    await _client

        .from(

          'personal_events',

        )

        .delete()

        .eq(

          'id',

          id,

        )

        .eq(

          'auth_user_id',

          user.id,

        );

    personalEvents.removeWhere(

      (

        event,

      ) =>

          event.id == id,

    );

    notifyListeners();

  }

  // ========================================================

  // INDISPONIBILITÀ

  // ========================================================

  Future<void>

      loadMyUnavailability({

    bool silent = false,

  }) async {

    final user =

        _client.auth.currentUser;

    if (user == null) {

      unavailabilityPeriods

          .clear();

      if (!silent) {

        notifyListeners();

      }

      return;

    }

    if (!silent) {

      isLoadingUnavailability =

          true;

      unavailabilityError =

          null;

      notifyListeners();

    }

    try {

      final result =

          await _client.rpc(

        'remind_my_unavailability_v1',

      );

      final loaded =

          <UnavailabilityPeriod>[];

      if (result is List) {

        for (final raw

            in result) {

          if (raw is Map) {

            loaded.add(

              UnavailabilityPeriod

                  .fromRpc(

                Map<String,

                    dynamic>.from(

                  raw,

                ),

              ),

            );

          }

        }

      }

      unavailabilityPeriods

        ..clear()

        ..addAll(

          loaded,

        );

      unavailabilityError =

          null;

    } catch (error) {

      unavailabilityError =

          error.toString();

    } finally {

      isLoadingUnavailability =

          false;

      notifyListeners();

    }

  }

  Future<void>

      saveUnavailability({

    String? id,

    required DateTime startDate,

    required DateTime endDate,

    String? note,

  }) async {

    await _client.rpc(

      'remind_save_unavailability_v1',

      params: {

        'p_id':

            id,

        'p_start_date':

            _databaseDate(

          startDate,

        ),

        'p_end_date':

            _databaseDate(

          endDate,

        ),

        'p_note':

            _nullIfEmpty(

          note,

        ),

      },

    );

    await loadMyUnavailability(

      silent: true,

    );

  }

  Future<void>

      deleteUnavailability(

    String id,

  ) async {

    await _client.rpc(

      'remind_delete_unavailability_v1',

      params: {

        'p_id':

            id,

      },

    );

    await loadMyUnavailability(

      silent: true,

    );

  }

  List<Assignment>

      assignmentsOverlappingPeriod(

    DateTime start,

    DateTime end,

  ) {

    final normalizedStart =

        _dateOnly(

      start,

    );

    final normalizedEnd =

        _dateOnly(

      end,

    );

    return upcomingAssignments.where(

      (

        assignment,

      ) {

        if (!assignment

            .requiresConfirmation) {

          return false;

        }

        final assignmentStart =

            _dateOnly(

          assignment.date,

        );

        final assignmentEnd =

            _dateOnly(

          assignment

              .effectiveEndDate,

        );

        return !assignmentEnd

                .isBefore(

              normalizedStart,

            ) &&

            !assignmentStart

                .isAfter(

              normalizedEnd,

            );

      },

    ).toList();

  }

  // ========================================================

  // RIMOZIONE ELEMENTI SCADUTI

  // ========================================================

  void removeExpiredAssignmentsFromMemory() {

    final today =

        _dateOnly(

      DateTime.now(),

    );

    assignments.removeWhere(

      (

        assignment,

      ) =>

          _dateOnly(

            assignment

                .effectiveEndDate,

          ).isBefore(

            today,

          ),

    );

    notifyListeners();

  }

  void removeExpiredUnavailabilityFromMemory() {

    final today =

        _dateOnly(

      DateTime.now(),

    );

    unavailabilityPeriods

        .removeWhere(

      (

        period,

      ) =>

          _dateOnly(

            period.endDate,

          ).isBefore(

            today,

          ),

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

  void setNotify7Days(
    bool value,
  ) {
    unawaited(
      _setNotificationPreference(
        preference: '7_days',
        value: value,
      ),
    );
  }

  void setNotify1Day(
    bool value,
  ) {
    unawaited(
      _setNotificationPreference(
        preference: '1_day',
        value: value,
      ),
    );
  }

  void setNotifySameDay(
    bool value,
  ) {
    unawaited(
      _setNotificationPreference(
        preference: 'same_day',
        value: value,
      ),
    );
  }

  Future<void> _setNotificationPreference({
    required String preference,
    required bool value,
  }) async {
    final user =
        _client.auth.currentUser;

    if (user == null) {
      return;
    }

    var nextNotify7Days =
        notify7Days;

    var nextNotify1Day =
        notify1Day;

    var nextNotifySameDay =
        notifySameDay;

    switch (preference) {
      case '7_days':
        nextNotify7Days =
            value;
        break;

      case '1_day':
        nextNotify1Day =
            value;
        break;

      case 'same_day':
        nextNotifySameDay =
            value;
        break;

      default:
        return;
    }

    try {
      final updated =
          await PushNotificationService
              .instance
              .updatePreferences(
        sevenDaysBefore:
            nextNotify7Days,
        oneDayBefore:
            nextNotify1Day,
        sameDay:
            nextNotifySameDay,
      );

      if (!updated) {
        return;
      }

      notify7Days =
          nextNotify7Days;

      notify1Day =
          nextNotify1Day;

      notifySameDay =
          nextNotifySameDay;

      /*
       * Da questo momento i promemoria degli incarichi
       * vengono gestiti dal backend tramite FCM.
       *
       * Eliminiamo quindi qualsiasi vecchio promemoria
       * locale ancora pendente per evitare duplicati.
       */
      await NotificationService
          .instance
          .cancelAllPending();

      notifyListeners();
    } catch (_) {
      /*
       * Se Firebase, Supabase o la rete non sono
       * disponibili, lasciamo invariata la preferenza
       * mostrata nell'app.
       */
      return;
    }
  }

  Future<void>
      _loadNotificationPreferences() async {
    final user =
        _client.auth.currentUser;

    if (user == null) {
      notify7Days = false;
      notify1Day = false;
      notifySameDay = false;
      return;
    }

    try {
      final preferences =
          await PushNotificationService
              .instance
              .loadPreferences();

      notify7Days =
          preferences
              .sevenDaysBefore;

      notify1Day =
          preferences
              .oneDayBefore;

      notifySameDay =
          preferences
              .sameDay;

      /*
       * Rimuoviamo eventuali notifiche locali rimaste
       * da versioni precedenti dell'app.
       */
      await NotificationService
          .instance
          .cancelAllPending();

      /*
       * Se l'utente aveva già attivato almeno una voce,
       * aggiorniamo token FCM, timezone e last_seen_at.
       *
       * Non viene richiesto un nuovo permesso qui.
       */
      if (preferences.anyEnabled) {
        try {
          await PushNotificationService
              .instance
              .refreshCurrentDeviceRegistration();
        } catch (_) {
          // Un errore temporaneo non blocca il login.
        }
      }
    } catch (_) {
      notify7Days = false;
      notify1Day = false;
      notifySameDay = false;
    }
  }

  Future<void>
      _rescheduleAssignmentNotifications() async {
    /*
     * Le notifiche degli incarichi non vengono più
     * programmate localmente.
     *
     * Il backend FCM sarà l'unica fonte dei promemoria,
     * così ogni opzione attiva produce al massimo
     * una sola notifica.
     */
    await NotificationService
        .instance
        .cancelAllPending();
  }

  // ========================================================

  // HELPERS INCARICHI

  // ========================================================

  static Assignment

      _copyAssignmentWithDate(

    Assignment source,

    DateTime newDate,

  ) {

    final normalizedNewDate =

        _dateOnly(

      newDate,

    );

    final normalizedOldDate =

        _dateOnly(

      source.date,

    );

    final difference =

        normalizedNewDate.difference(

      normalizedOldDate,

    );

    final shiftedEndDate =

        source.endDate == null

            ? null

            : _dateOnly(

                source.endDate!,

              ).add(

                difference,

              );

    return Assignment(

      id:

          source.id,

      type:

          source.type,

      title:

          source.title,

      date:

          normalizedNewDate,

      endDate:

          shiftedEndDate,

      time:

          source.time,

      durationMinutes:

          source.durationMinutes,

      location:

          source.location,

      primaryName:

          source.primaryName,

      assistantName:

          source.assistantName,

      role:

          source.role,

      status:

          source.status,

      note:

          source.note,

    );

  }

  static String

      _assignmentOverrideKeyFromRow(

    Map<String, dynamic> row,

  ) {

    final sourceDocumentKey =

        _overrideKeyPart(

      row['source_document_key'],

    );

    final sourceItemKey =

        _overrideKeyPart(

      row['source_item_key'],

    );

    final role =

        _overrideKeyPart(

      row['my_role'] ??

          row['role'],

    );

    if (sourceDocumentKey

            .isNotEmpty &&

        sourceItemKey.isNotEmpty) {

      return 'source|'

          '$sourceDocumentKey|'

          '$sourceItemKey|'

          '$role';

    }

    return <String>[

      'fallback',

      _overrideKeyPart(

        row['assignment_type'] ??

            row['type'],

      ),

      _overrideKeyPart(

        row['title'],

      ),

      _overrideKeyPart(

        row['assignment_date'] ??

            row['date'],

      ),

      _overrideKeyPart(

        row['start_time'] ??

            row['time'],

      ),

      _overrideKeyPart(

        row['location'],

      ),

      _overrideKeyPart(

        row['duration_minutes'] ??

            row['durationMinutes'],

      ),

      role,

    ].join('|');

  }

  static String

      _overrideKeyPart(

    Object? value,

  ) {

    return (value?.toString() ??

            '')

        .trim()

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

        )

        .replaceAll(

          '|',

          '/',

        );

  }

  // ========================================================

  // HELPERS RIPETIZIONE IMPEGNI PERSONALI

  // ========================================================

  static PersonalEvent

      _copyPersonalEventWithDate(

    PersonalEvent source,

    DateTime newDate,

  ) {

    return PersonalEvent(

      id:

          source.id,

      name:

          source.name,

      assignment:

          source.assignment,

      date:

          _dateOnly(

        newDate,

      ),

      repetition:

          source.repetition,

    );

  }

  static DateTime?

      _nextPersonalEventOccurrenceOnOrAfter(

    PersonalEvent event,

    DateTime from,

  ) {

    final start =

        _dateOnly(

      event.date,

    );

    final target =

        _dateOnly(

      from,

    );

    final repetition =

        event.repetition.trim();

    if (repetition ==

        'Mai') {

      if (start.isBefore(

        target,

      )) {

        return null;

      }

      return start;

    }

    if (!target.isAfter(

      start,

    )) {

      return start;

    }

    switch (repetition) {

      case 'Ogni giorno':

        return target;

      case 'Ogni settimana':

        return _nextFixedDayOccurrence(

          start:

              start,

          target:

              target,

          intervalDays:

              7,

        );

      case 'Ogni 2 settimane':

        return _nextFixedDayOccurrence(

          start:

              start,

          target:

              target,

          intervalDays:

              14,

        );

      case 'Ogni mese':

        return _nextMonthlyOccurrence(

          start:

              start,

          target:

              target,

        );

      case 'Ogni anno':

        return _nextYearlyOccurrence(

          start:

              start,

          target:

              target,

        );

      default:

        if (start.isBefore(

          target,

        )) {

          return null;

        }

        return start;

    }

  }

  static DateTime

      _nextFixedDayOccurrence({

    required DateTime start,

    required DateTime target,

    required int intervalDays,

  }) {

    final difference =

        target.difference(

      start,

    ).inDays;

    final remainder =

        difference %

            intervalDays;

    if (remainder == 0) {

      return target;

    }

    return target.add(

      Duration(

        days:

            intervalDays -

                remainder,

      ),

    );

  }

  static DateTime

      _nextMonthlyOccurrence({

    required DateTime start,

    required DateTime target,

  }) {

    var monthOffset =

        (target.year -

                start.year) *

            12 +

        target.month -

        start.month;

    if (monthOffset < 0) {

      monthOffset = 0;

    }

    var candidate =

        _monthlyOccurrence(

      start,

      monthOffset,

    );

    if (candidate.isBefore(

      target,

    )) {

      candidate =

          _monthlyOccurrence(

        start,

        monthOffset + 1,

      );

    }

    return candidate;

  }

  static DateTime

      _monthlyOccurrence(

    DateTime start,

    int monthOffset,

  ) {

    final targetMonth =

        DateTime(

      start.year,

      start.month +

          monthOffset,

      1,

    );

    final lastDay =

        DateTime(

      targetMonth.year,

      targetMonth.month + 1,

      0,

    ).day;

    final day =

        start.day <= lastDay

            ? start.day

            : lastDay;

    return DateTime(

      targetMonth.year,

      targetMonth.month,

      day,

    );

  }

  static DateTime

      _nextYearlyOccurrence({

    required DateTime start,

    required DateTime target,

  }) {

    var year =

        target.year;

    if (year < start.year) {

      year =

          start.year;

    }

    var candidate =

        _yearlyOccurrence(

      start,

      year,

    );

    if (candidate.isBefore(

      target,

    )) {

      candidate =

          _yearlyOccurrence(

        start,

        year + 1,

      );

    }

    return candidate;

  }

  static DateTime

      _yearlyOccurrence(

    DateTime start,

    int year,

  ) {

    final lastDay =

        DateTime(

      year,

      start.month + 1,

      0,

    ).day;

    final day =

        start.day <= lastDay

            ? start.day

            : lastDay;

    return DateTime(

      year,

      start.month,

      day,

    );

  }

  static bool _sameDate(

    DateTime a,

    DateTime b,

  ) {

    return a.year ==

            b.year &&

        a.month ==

            b.month &&

        a.day ==

            b.day;

  }

  static DateTime _dateOnly(

    DateTime date,

  ) {

    return DateTime(

      date.year,

      date.month,

      date.day,

    );

  }

  static String _databaseDate(

    DateTime date,

  ) {

    final year =

        date.year.toString();

    final month =

        date.month

            .toString()

            .padLeft(

              2,

              '0',

            );

    final day =

        date.day

            .toString()

            .padLeft(

              2,

              '0',

            );

    return '$year-$month-$day';

  }

  static String? _nullIfEmpty(

    String? value,

  ) {

    final normalized =

        value?.trim();

    if (normalized == null ||

        normalized.isEmpty) {

      return null;

    }

    return normalized;

  }

}

// ==========================================================

// APPSCOPE

// ==========================================================

class AppScope

    extends InheritedNotifier<

        AppState> {

  const AppScope({

    super.key,

    required AppState notifier,

    required super.child,

  }) : super(

          notifier:

              notifier,

        );

  static AppState of(

    BuildContext context,

  ) {

    final scope =

        context

            .dependOnInheritedWidgetOfExactType<

                AppScope>();

    assert(

      scope != null,

      'AppScope non trovato nel widget tree.',

    );

    return scope!.notifier!;

  }

}