import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/assignment.dart';
import '../utils/date_labels.dart';
import '../widgets/common.dart';

// ==========================================================
// AREA RISERVATA: LA PAGINA
//
// Dall'alto verso il basso, nell'ordine in cui serve:
// 1. Stato di Remind: i programmi da Padlet arrivano? i promemoria
//    partono?
// 2. Da fare: registrazioni, modifiche dei dati, segnalazioni,
//    incarichi senza risposta (solo se c'è qualcosa).
// 3. Hanno detto «Non posso».
// 4. Gestione: tutte le funzioni, in un elenco.
// 5. Avvisi ricevuti.
// Stato e numeri arrivano da una sola chiamata
// (admin_backend_health_v1); se il server non risponde, restano
// comunque la gestione e le cose da fare note.
// ==========================================================

class AdminHealthSection extends StatefulWidget {
  /// Cambia a ogni aggiornamento della pagina: la sezione si ricarica.
  final int refreshToken;
  final VoidCallback? onOpenPendingLinks;
  final VoidCallback? onOpenProfileChanges;
  final VoidCallback? onOpenAvailability;
  final VoidCallback? onOpenSync;
  final VoidCallback? onOpenReports;

  /// Segnalazioni degli utenti ancora da leggere.
  final int openReports;

  /// L'elenco "Gestione", messo prima degli avvisi.
  final Widget? management;

  /// Solo per i test: i dati già pronti al posto della chiamata al server.
  final Future<AdminHealthData> Function()? loader;

  const AdminHealthSection({
    super.key,
    this.refreshToken = 0,
    this.onOpenPendingLinks,
    this.onOpenProfileChanges,
    this.onOpenAvailability,
    this.onOpenSync,
    this.onOpenReports,
    this.openReports = 0,
    this.management,
    this.loader,
  });

  @override
  State<AdminHealthSection> createState() => _AdminHealthSectionState();
}

/// Stato del server e avvisi ricevuti.
typedef AdminHealthData = ({
  Map<String, dynamic>? health,
  List<Map<String, dynamic>> notices,
});

class _AdminHealthSectionState extends State<AdminHealthSection> {
  Map<String, dynamic>? _health;
  List<Map<String, dynamic>> _notices = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminHealthSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _load();
    }
  }

  Future<void> _load() async {
    final loader = widget.loader;
    if (loader != null) {
      final data = await loader();
      if (!mounted) return;
      setState(() {
        _health = data.health;
        _notices = data.notices;
      });
      return;
    }
    try {
      final client = Supabase.instance.client;
      final health = await client.rpc('admin_backend_health_v1');
      final notices = await client
          .from('notifications')
          .select('id, title, body, notification_type, read_at, created_at')
          .order('created_at', ascending: false)
          .limit(8);
      if (!mounted) return;
      setState(() {
        _health = health is Map ? Map<String, dynamic>.from(health) : null;
        _notices = (notices as List)
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
      });
    } catch (_) {
      // Server non ancora aggiornato o rete assente: la sezione resta
      // nascosta, il resto dell'area riservata funziona come prima.
      if (!mounted) return;
      setState(() => _health = null);
    }
  }

  Future<void> _markAllRead() async {
    final unread = _notices.where((n) => n['read_at'] == null).toList();
    if (unread.isEmpty) return;
    final now = DateTime.now().toUtc().toIso8601String();
    try {
      await Supabase.instance.client
          .from('notifications')
          .update({'read_at': now})
          .inFilter('id', unread.map((n) => n['id']).toList());
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final health = _health;
    final now = DateTime.now();

    final pendingLinks = _int(health?['pending_links']);
    final profileChanges = _int(health?['pending_profile_changes']);
    final unanswered = _int(health?['unanswered_next_7_days']);
    final openReports = widget.openReports;
    final unavailable = (health?['unavailable'] as List? ?? const [])
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    final unread = _notices.where((n) => n['read_at'] == null).length;
    final hasTodo =
        pendingLinks > 0 ||
        profileChanges > 0 ||
        unanswered > 0 ||
        openReports > 0;

    final sections = <Widget>[
      // 1. Stato di Remind
      if (health != null)
        () {
          final sync = PadletSyncState.from(health, now);
          final push = _PushState.from(health, now);
          return GroupedSection(
            title: 'Stato di Remind',
            dividerIndent: GroupedRow.iconIndent,
            children: [
              GroupedRow(
                icon: Icons.sync_rounded,
                title: 'Programmi da Padlet',
                subtitle: sync.subtitle,
                subtitleMaxLines: 3,
                trailing: HealthMark(state: sync.state),
                onTap: () => _showDocuments(context, sync),
              ),
              GroupedRow(
                icon: Icons.notifications_none_rounded,
                title: 'Promemoria',
                subtitle: push.subtitle,
                subtitleMaxLines: 3,
                trailing: HealthMark(state: push.state),
              ),
            ],
          );
        }(),
      // 2. Da fare
      if (hasTodo)
        GroupedSection(
          title: 'Da fare',
          dividerIndent: GroupedRow.iconIndent,
          children: [
            if (pendingLinks > 0)
              GroupedRow(
                icon: Icons.person_add_alt_rounded,
                title: pendingLinks == 1
                    ? '1 registrazione da approvare'
                    : '$pendingLinks registrazioni da approvare',
                onTap: widget.onOpenPendingLinks,
              ),
            if (profileChanges > 0)
              GroupedRow(
                icon: Icons.manage_accounts_outlined,
                title: profileChanges == 1
                    ? '1 richiesta di modifica dei dati'
                    : '$profileChanges richieste di modifica dei dati',
                onTap: widget.onOpenProfileChanges,
              ),
            if (openReports > 0)
              GroupedRow(
                icon: Icons.support_agent_rounded,
                title: openReports == 1
                    ? '1 segnalazione da leggere'
                    : '$openReports segnalazioni da leggere',
                onTap: widget.onOpenReports,
              ),
            if (unanswered > 0)
              GroupedRow(
                icon: Icons.schedule_rounded,
                title: unanswered == 1
                    ? '1 incarico senza risposta'
                    : '$unanswered incarichi senza risposta',
                subtitle: 'Nei prossimi 7 giorni',
                onTap: widget.onOpenAvailability,
              ),
          ],
        ),
      // 3. Hanno detto «Non posso»
      if (unavailable.isNotEmpty)
        GroupedSection(
          title: 'Hanno detto «Non posso»',
          dividerIndent: GroupedRow.iconIndent,
          children: [
            for (final row in unavailable.take(6))
              GroupedRow(
                icon: Icons.do_not_disturb_on_outlined,
                title: row['name']?.toString() ?? 'Una persona',
                subtitle: _unavailableLine(row, now),
                subtitleMaxLines: 3,
                onTap: widget.onOpenAvailability,
              ),
          ],
        ),
      // 4. Gestione
      ?widget.management,
      // 5. Avvisi
      if (_notices.isNotEmpty)
        GroupedSection(
          title: 'Avvisi',
          titleTrailing: unread > 0
              ? TextButton(
                  onPressed: _markAllRead,
                  style: TextButton.styleFrom(
                    foregroundColor: accentColorOf(context),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Segna come letti'),
                )
              : null,
          dividerIndent: GroupedRow.iconIndent,
          children: [
            for (final notice in _notices)
              GroupedRow(
                // Da leggere: icona nel colore dell'app; già letti: grigia.
                icon: _noticeIcon(notice['notification_type']?.toString()),
                iconColor: notice['read_at'] == null
                    ? accentColorOf(context)
                    : tertiaryTextColorOf(context),
                title: notice['title']?.toString() ?? 'Avviso',
                subtitle: [
                  notice['body']?.toString() ?? '',
                  _when(_date(notice['created_at']), now),
                ].where((part) => part.isNotEmpty).join('\n'),
                subtitleMaxLines: 4,
              ),
          ],
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) const SizedBox(height: 26),
          sections[i],
        ],
      ],
    );
  }

  void _showDocuments(BuildContext context, PadletSyncState sync) {
    final documents = sync.documents;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: cardSurfaceColor(context),
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.8,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                Text(
                  'Programmi da Padlet',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: primaryTextColorOf(sheetContext),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  sync.subtitle,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: secondaryTextColorOf(sheetContext),
                  ),
                ),
                const SizedBox(height: 16),
                if (documents.isEmpty)
                  Text(
                    'Il dettaglio dei programmi comparirà dopo la prossima sincronizzazione.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: secondaryTextColorOf(sheetContext),
                    ),
                  ),
                for (final doc in documents) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: HealthMark(state: doc.state, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              doc.name,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: primaryTextColorOf(sheetContext),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              doc.text,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.35,
                                color: secondaryTextColorOf(sheetContext),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
                if (widget.onOpenSync != null) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        widget.onOpenSync!();
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: accentColorOf(sheetContext),
                        padding: EdgeInsets.zero,
                      ),
                      icon: const Icon(Icons.sync_rounded, size: 20),
                      label: const Text('Apri la sincronizzazione'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  static IconData _noticeIcon(String? type) {
    return switch (type) {
      'unavailability' => Icons.do_not_disturb_on_outlined,
      'sync_problem' => Icons.sync_problem_rounded,
      'profile_change' => Icons.manage_accounts_outlined,
      'registration' => Icons.person_add_alt_outlined,
      _ => Icons.notifications_none_rounded,
    };
  }

  /// "Microfoni · dal 30 novembre al 6 dicembre · «nota»": gli stessi
  /// nomi e le stesse date che vede chi ha l'incarico.
  static String _unavailableLine(Map<String, dynamic> row, DateTime now) {
    final date = _date(row['date']);
    final end = _date(row['end_date']);
    final note = row['note']?.toString().trim() ?? '';
    final assignment = Assignment(
      id: '',
      type: row['type']?.toString() ?? 'Incarico',
      title: row['title']?.toString(),
      date: date ?? now,
      endDate: end,
      time: row['time']?.toString() ?? '',
      durationMinutes: 0,
    );
    final multiDay = date != null && end != null && !_sameDay(date, end);
    final parts = <String>[
      assignment.displayTitle,
      if (multiDay)
        '${fromDayLabel(date.day)} ${italianMonths[date.month - 1]} '
            '${toDayLabel(end.day)} ${italianMonths[end.month - 1]}'
      else if (date != null)
        _dayLabel(date, now),
      if (note.isNotEmpty) '«$note»',
    ];
    return parts.join(' · ');
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

// ----------------------------------------------------------
// Stati
// ----------------------------------------------------------

enum HealthLevel { ok, attention, waiting }

class PadletSyncDocument {
  final String name;
  final String text;
  final HealthLevel state;

  /// Quanti incarichi ha adesso il PDF, se il server aspetta la conferma
  /// di un responsabile perché sono molti meno di prima.
  final int? accept;

  const PadletSyncDocument(this.name, this.text, this.state, {this.accept});
}

class PadletSyncState {
  final HealthLevel state;
  final String subtitle;
  final List<PadletSyncDocument> documents;

  const PadletSyncState(this.state, this.subtitle, this.documents);

  factory PadletSyncState.from(Map<String, dynamic> health, DateTime now) {
    final job = health['sync'] is Map
        ? Map<String, dynamic>.from(health['sync'] as Map)
        : null;
    final source = health['sync_source'] is Map
        ? Map<String, dynamic>.from(health['sync_source'] as Map)
        : null;
    final lastRun =
        _date(job?['last_run_at']) ?? _date(source?['last_checked_at']);
    final status = job?['status']?.toString() ?? 'unknown';
    final message = job?['message']?.toString().trim() ?? '';

    final details = job?['details'] is Map
        ? Map<String, dynamic>.from(job!['details'] as Map)
        : const <String, dynamic>{};
    // Prima i programmi da controllare; gli allegati che non sono
    // programmi (planimetria...) non si mostrano.
    final documents =
        (details['documents'] as List? ?? const [])
            .whereType<Map>()
            .where((doc) => doc['state']?.toString() != 'ignored')
            .map((doc) {
              final state = doc['state']?.toString() ?? 'ok';
              return PadletSyncDocument(
                doc['name']?.toString() ?? 'Programma',
                doc['text']?.toString() ?? '',
                state == 'attention' || state == 'error'
                    ? HealthLevel.attention
                    : HealthLevel.ok,
                accept: switch (_int(doc['accept'])) {
                  final int count when count > 0 => count,
                  _ => null,
                },
              );
            })
            .toList()
          ..sort(
            (a, b) => (a.state == HealthLevel.attention ? 0 : 1).compareTo(
              b.state == HealthLevel.attention ? 0 : 1,
            ),
          );

    if (lastRun == null) {
      return const PadletSyncState(
        HealthLevel.waiting,
        'In attesa del primo controllo.',
        [],
      );
    }
    // Il controllo è previsto due volte al giorno: oltre 14 ore è fermo.
    final stale = now.difference(lastRun) > const Duration(hours: 14);
    final checked = 'Ultimo controllo: ${_when(lastRun, now)}.';
    if (stale) {
      return PadletSyncState(
        HealthLevel.attention,
        'La sincronizzazione è ferma.\n$checked',
        documents,
      );
    }
    final healthy = status == 'ok' || (status == 'unknown' && message.isEmpty);
    return PadletSyncState(
      healthy ? HealthLevel.ok : HealthLevel.attention,
      [if (message.isNotEmpty) message, checked].join('\n'),
      documents,
    );
  }
}

class _PushState {
  final HealthLevel state;
  final String subtitle;

  const _PushState(this.state, this.subtitle);

  factory _PushState.from(Map<String, dynamic> health, DateTime now) {
    final job = health['push'] is Map
        ? Map<String, dynamic>.from(health['push'] as Map)
        : null;
    final people = _int(health['people_with_reminders']);
    final reach = people == 0
        ? 'Nessuno li riceve ancora: servono l’app installata e gli avvisi attivi.'
        : people == 1
        ? 'Li riceve 1 persona.'
        : 'Li ricevono $people persone.';
    final lastRun = _date(job?['last_run_at']);
    if (job == null || lastRun == null) {
      return _PushState(
        HealthLevel.waiting,
        'In attesa del primo controllo.\n$reach',
      );
    }
    // Il controllo avviene ogni minuto: dopo 15 minuti di silenzio è fermo.
    if (now.difference(lastRun) > const Duration(minutes: 15)) {
      return _PushState(
        HealthLevel.attention,
        'Fermi. Ultimo controllo: ${_when(lastRun, now)}.\n$reach',
      );
    }
    if (job['status']?.toString() == 'error') {
      final message = job['message']?.toString().trim() ?? '';
      return _PushState(
        HealthLevel.attention,
        [if (message.isNotEmpty) message, reach].join('\n'),
      );
    }
    final failures = _int(health['push_failures']);
    if (failures > 0) {
      return _PushState(
        HealthLevel.attention,
        failures == 1
            ? '1 promemoria non inviato negli ultimi 7 giorni.\n$reach'
            : '$failures promemoria non inviati negli ultimi 7 giorni.\n$reach',
      );
    }
    return _PushState(
      HealthLevel.ok,
      'Attivi · controllo ${_when(lastRun, now)}.\n$reach',
    );
  }
}

/// Segno dello stato: ✓ tutto bene, ! da guardare, orologio in attesa.
class HealthMark extends StatelessWidget {
  final HealthLevel state;
  final double size;

  const HealthMark({super.key, required this.state, this.size = 20});

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color, String label) = switch (state) {
      HealthLevel.ok => (
        Icons.check_circle_outline_rounded,
        accentColorOf(context),
        'Tutto a posto',
      ),
      HealthLevel.attention => (
        Icons.error_outline_rounded,
        destructiveColorOf(context),
        'Da controllare',
      ),
      HealthLevel.waiting => (
        Icons.schedule_rounded,
        secondaryTextColorOf(context),
        'In attesa',
      ),
    };
    return Semantics(
      label: label,
      child: Icon(icon, size: size, color: color),
    );
  }
}

// ----------------------------------------------------------
// Date
// ----------------------------------------------------------

int _int(Object? value) =>
    value is num ? value.toInt() : int.tryParse('${value ?? ''}') ?? 0;

DateTime? _date(Object? value) {
  final parsed = DateTime.tryParse('${value ?? ''}');
  return parsed?.toLocal();
}

String _two(int value) => value.toString().padLeft(2, '0');

/// "adesso", "3 min fa", "oggi alle 07:00", "ieri alle 18:00",
/// "27 novembre alle 07:00".
String _when(DateTime? date, DateTime now) {
  if (date == null) return '';
  final diff = now.difference(date);
  if (diff.inSeconds < 60) return 'adesso';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min fa';
  final time = '${_two(date.hour)}:${_two(date.minute)}';
  final days = -daysUntil(date, now);
  if (days == 0) return 'oggi alle $time';
  if (days == 1) return 'ieri alle $time';
  return '${date.day} ${italianMonths[date.month - 1]} alle $time';
}

/// "domani", "giovedì 3 dicembre".
String _dayLabel(DateTime date, DateTime now) {
  final label = relativeDayLabel(date, now);
  const weekdays = [
    'lunedì',
    'martedì',
    'mercoledì',
    'giovedì',
    'venerdì',
    'sabato',
    'domenica',
  ];
  final full =
      '${weekdays[date.weekday - 1]} ${date.day} ${italianMonths[date.month - 1]}';
  final lower = label.toLowerCase();
  return lower == 'oggi' || lower == 'domani' ? '$lower, $full' : full;
}
