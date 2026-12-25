import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';
import '../utils/date_labels.dart';
import '../widgets/common.dart';
import 'admin_health_section.dart';

/// Un documento letto in passato, com'è salvato sul server.
typedef PadletRow = Map<String, dynamic>;

/// Il nome del PDF come lo leggerebbe una persona (la stessa regola del
/// server, in supabase/functions/padlet-sync/health.ts).
String readableDocumentName(String name) => name
    .replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '')
    .replaceAll('_', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// I programmi letti in passato: uno per nome, il più recente, senza
/// quelli già elencati fra i programmi in bacheca e senza la planimetria.
List<PadletRow> olderPrograms(
  List<PadletRow> rows,
  Iterable<String> currentNames,
) {
  DateTime readAt(PadletRow row) =>
      DateTime.tryParse('${row['processed_at'] ?? ''}') ?? DateTime(2000);

  final current = {for (final name in currentNames) name.toLowerCase()};
  final newest = <String, PadletRow>{};
  for (final row in rows) {
    final name = readableDocumentName('${row['document_name'] ?? ''}');
    final key = name.toLowerCase();
    if (name.isEmpty || current.contains(key) || key.contains('planimetr')) {
      continue;
    }
    final known = newest[key];
    if (known == null || readAt(row).isAfter(readAt(known))) {
      newest[key] = row;
    }
  }
  return newest.values.toList()..sort((a, b) => readAt(b).compareTo(readAt(a)));
}

class AdminPadletSyncScreen extends StatefulWidget {
  const AdminPadletSyncScreen({super.key});

  @override
  State<AdminPadletSyncScreen> createState() => _AdminPadletSyncScreenState();
}

class _AdminPadletSyncScreenState extends State<AdminPadletSyncScreen> {
  final SupabaseClient _client = Supabase.instance.client;

  final TextEditingController _linkController = TextEditingController();

  bool _loading = true;
  bool _syncing = false;
  bool _importing = false;

  /// L'elenco non si è potuto leggere.
  String? _loadError;

  /// Com'è andata l'ultima cosa chiesta (sincronizzazione o PDF da link).
  String? _message;
  bool _messageIsError = false;

  Map<String, dynamic>? _health;
  List<PadletRow> _rows = [];

  bool get _busy => _syncing || _importing;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = _health == null && _rows.isEmpty;
        _loadError = null;
      });
    }

    try {
      final results = await Future.wait<dynamic>([
        _client.rpc('admin_backend_health_v1'),
        _client.rpc('admin_padlet_sync_status'),
      ]);
      if (!mounted) return;

      final health = results[0];
      final rows = results[1];
      setState(() {
        _health = health is Map ? Map<String, dynamic>.from(health) : null;
        _rows = [
          if (rows is List)
            for (final row in rows.whereType<Map>())
              Map<String, dynamic>.from(row),
        ];
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = friendlyErrorMessage(
          error,
          fallback: 'Non è stato possibile caricare i programmi. Riprova.',
        );
      });
    }
  }

  void _say(String text, {bool isError = false}) {
    setState(() {
      _message = text;
      _messageIsError = isError;
    });
  }

  PadletSyncState? get _sync => switch (_health) {
    final health? => PadletSyncState.from(health, DateTime.now()),
    null => null,
  };

  /// Un programma con molti incarichi in meno resta com'era finché un
  /// responsabile non dice che è giusto.
  Future<void> _confirmProgram(PadletSyncDocument program) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Confermare il programma?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Gli incarichi che non sono più nel PDF verranno tolti a chi '
          'li aveva.',
          style: TextStyle(height: 1.45, color: secondaryTextColorOf(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.buttonPurple,
              foregroundColor: Colors.white,
            ),
            child: const Text('Conferma'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _syncNow(confirmed: program);
    }
  }

  Future<void> _syncNow({PadletSyncDocument? confirmed}) async {
    if (_busy) return;
    setState(() {
      _syncing = true;
      _message = null;
    });

    try {
      await _client.functions.invoke(
        'padlet-sync',
        body: confirmed == null
            ? const {}
            : {
                'action': 'accept_program',
                'program': confirmed.name,
                'assignments': confirmed.accept,
              },
      );
      if (!mounted) return;
      // Se qualcosa è da controllare lo dicono lo stato e i programmi.
      await _load();
      if (!mounted) return;
      final waiting = _loadError != null
          ? null
          : (_sync?.documents ?? const <PadletSyncDocument>[])
                .where((doc) => doc.name == confirmed?.name)
                .firstOrNull
                ?.accept;
      _say(
        waiting == null
            ? 'Sincronizzazione completata.'
            : waiting == confirmed?.accept
            ? 'Il programma non è stato confermato. Riprova tra poco.'
            : 'Il programma è cambiato nel frattempo: controllalo di nuovo.',
        isError: waiting != null,
      );
    } catch (error) {
      if (!mounted) return;
      _say(
        friendlyErrorMessage(
          error,
          fallback: 'Sincronizzazione non riuscita. Riprova tra poco.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  /// Importazione di un singolo PDF da link: utile quando Padlet non
  /// permette alla sincronizzazione automatica di scaricare i file.
  Future<void> _importLink() async {
    if (_busy) return;
    _linkController.clear();
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          scrollable: true,
          title: const Text(
            'Importa un PDF da Padlet',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sulla bacheca Padlet apri il PDF in una nuova scheda del '
                'browser, copia l’indirizzo e incollalo qui. Remind lo legge '
                'subito e aggiorna gli incarichi.',
                style: TextStyle(height: 1.4),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _linkController,
                autofocus: true,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(hintText: 'https://…'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, _linkController.text.trim()),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.buttonPurple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Importa'),
            ),
          ],
        );
      },
    );
    if (url == null || url.isEmpty || !mounted) return;

    setState(() {
      _importing = true;
      _message = null;
    });

    try {
      final response = await _client.functions.invoke(
        'padlet-sync',
        body: {'action': 'import_link', 'url': url},
      );
      final data = response.data is Map ? response.data as Map : null;
      final document = data?['document'] is Map
          ? data!['document'] as Map
          : null;
      await _load();
      if (!mounted) return;

      final status = document?['status']?.toString() ?? '';
      final read =
          data?['status'] == 'completed' &&
          document != null &&
          status != 'error' &&
          status != 'cache_unverified';
      if (read) {
        final count = int.tryParse(
          '${document['recognized_assignments'] ?? document['existing_assignments'] ?? 0}',
        );
        final name = readableDocumentName('${document['document_name'] ?? ''}');
        _say(
          count == 1
              ? '$name: 1 incarico riconosciuto.'
              : '$name: ${count ?? 0} incarichi riconosciuti.',
        );
      } else {
        final reason = '${data?['error'] ?? document?['warning'] ?? ''}'.trim();
        _say(
          reason.isEmpty
              ? 'Il PDF non è stato importato. Controlla il link e riprova.'
              : 'Il PDF non è stato importato. $reason',
          isError: true,
        );
      }
    } catch (error) {
      if (!mounted) return;
      _say(
        friendlyErrorMessage(
          error,
          fallback:
              'Il PDF non è stato importato. Controlla il link e riprova.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return HeaderPage(
      title: 'Programmi da Padlet',
      trailing: IconButton(
        tooltip: 'Aggiorna',
        onPressed: _loading || _busy ? null : _load,
        icon: const Icon(Icons.refresh_rounded),
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(color: accentColorOf(context)),
            )
          : RefreshIndicator(
              onRefresh: _load,
              color: accentColorOf(context),
              backgroundColor: cardSurfaceColor(context),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: EdgeInsets.fromLTRB(
                  18,
                  18,
                  18,
                  30 + MediaQuery.viewPaddingOf(context).bottom,
                ),
                children: _content(context),
              ),
            ),
    );
  }

  List<Widget> _content(BuildContext context) {
    final sync = _sync;
    final current = sync?.documents ?? const <PadletSyncDocument>[];
    final older = olderPrograms(_rows, current.map((doc) => doc.name));

    return [
      if (_loadError != null) ...[
        Text(
          _loadError!,
          style: TextStyle(
            fontSize: 14,
            height: 1.4,
            fontWeight: FontWeight.w500,
            color: destructiveColorOf(context),
          ),
        ),
        const SizedBox(height: 16),
      ],
      if (sync != null) ...[
        GroupedSection(
          children: [
            GroupedRow(
              icon: Icons.sync_rounded,
              title: 'Sincronizzazione',
              subtitle: sync.subtitle,
              subtitleMaxLines: 4,
              trailing: HealthMark(state: sync.state),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
      PrimaryButton(
        text: 'Sincronizza adesso',
        loading: _syncing,
        onPressed: _syncNow,
      ),
      const SizedBox(height: 4),
      Center(
        child: TextButton.icon(
          onPressed: _busy ? null : _importLink,
          style: TextButton.styleFrom(foregroundColor: accentColorOf(context)),
          icon: _importing
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: accentColorOf(context),
                  ),
                )
              : const Icon(Icons.link_rounded, size: 19),
          label: Text(
            _importing ? 'Leggo il PDF…' : 'Importa un PDF da link',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ),
      if (_syncing || _message != null) ...[
        const SizedBox(height: 6),
        Text(
          _syncing ? 'Può richiedere un minuto.' : _message!,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.4,
            fontWeight: FontWeight.w500,
            color: !_syncing && _messageIsError
                ? destructiveColorOf(context)
                : secondaryTextColorOf(context),
          ),
        ),
      ],
      if (current.isNotEmpty) ...[
        const SizedBox(height: 22),
        GroupedSection(
          title: 'In bacheca adesso',
          children: [
            for (final doc in current) ...[
              GroupedRow(
                title: doc.name,
                subtitle: doc.text,
                subtitleMaxLines: 12,
                trailing: HealthMark(state: doc.state),
              ),
              if (doc.accept != null)
                GroupedRow(
                  title: 'È giusto così',
                  action: true,
                  onTap: _busy ? null : () => _confirmProgram(doc),
                ),
            ],
          ],
        ),
      ],
      if (older.isNotEmpty) ...[
        const SizedBox(height: 26),
        GroupedSection(
          title: current.isEmpty ? 'Programmi letti' : 'Letti in passato',
          children: [
            for (final row in older)
              GroupedRow(
                title: readableDocumentName('${row['document_name']}'),
                subtitle: _readLabel(row),
              ),
          ],
        ),
      ],
      if (current.isEmpty && older.isEmpty && _loadError == null) ...[
        const SizedBox(height: 40),
        Text(
          'Nessun programma letto finora.\n'
          'Alla prossima sincronizzazione compariranno qui.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.45,
            color: secondaryTextColorOf(context),
          ),
        ),
      ],
    ];
  }

  static String _readLabel(PadletRow row) {
    if (row['status'] == 'error') {
      return 'Non letto';
    }
    final date = DateTime.tryParse('${row['processed_at'] ?? ''}')?.toLocal();
    if (date == null) {
      return 'Letto';
    }
    return 'Letto ${theDayLabel(date.day)} ${italianMonths[date.month - 1]}';
  }
}
