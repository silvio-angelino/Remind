import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';

class AdminPadletSyncScreen extends StatefulWidget {
  const AdminPadletSyncScreen({
    super.key,
  });

  @override
  State<AdminPadletSyncScreen> createState() =>
      _AdminPadletSyncScreenState();
}

class _AdminPadletSyncScreenState
    extends State<AdminPadletSyncScreen> {
  final SupabaseClient _client =
      Supabase.instance.client;

  bool _loading = true;
  bool _syncing = false;

  String? _error;
  String? _syncMessage;

  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();

    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final result = await _client.rpc(
        'admin_padlet_sync_status',
      );

      final rows =
          List<Map<String, dynamic>>.from(
        (result as List).map(
          (item) => Map<String, dynamic>.from(
            item as Map,
          ),
        ),
      );

      if (!mounted) return;

      setState(() {
        _items = rows;
        _loading = false;
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error =
            'Non è stato possibile caricare lo stato della sincronizzazione.';
      });
    }
  }

  Future<void> _syncNow() async {
    if (_syncing) return;

    setState(() {
      _syncing = true;
      _syncMessage = null;
      _error = null;
    });

    try {
      final response =
          await _client.functions.invoke(
        'padlet-sync',
        body: const {},
      );

      if (!mounted) return;

      if (response.status >= 200 &&
          response.status < 300) {
        // La Edge Function può restituire HTTP 200 anche quando
        // una o più fonti sono in stato "partial". Non presentiamo
        // una sincronizzazione incompleta come completata.
        final data = response.data;
        final payload = data is Map ? data : null;
        final overallStatus = payload?['status']?.toString();
        final sources = payload?['results'];
        var problemDocuments = 0;
        var duplicateRecords = 0;
        if (sources is List) {
          for (final rawSource in sources) {
            if (rawSource is! Map) continue;
            duplicateRecords += int.tryParse(
              rawSource['duplicatesFound']?.toString() ?? '0',
            ) ?? 0;
            final documents = rawSource['documents'];
            if (documents is! List) continue;
            for (final rawDocument in documents) {
              if (rawDocument is! Map) continue;
              final status = rawDocument['status']?.toString() ?? '';
              final name = rawDocument['document_name']
                      ?.toString()
                      .toLowerCase() ??
                  '';
              // Un programma con incarichi che produce zero assegnazioni
              // oppure risulta illeggibile NON e' un successo.
              final isProgram = RegExp(
                r'infrasettiman|fine_settimana|microfon|uscier|pulizi|'
                r'testimonianz|servizio_di_campo|a_v|audio|video|tesori|scuola',
              ).hasMatch(name) &&
                  !name.contains('gruppi_di_servizio') &&
                  !name.contains('planimetr');
              final requiresAttention = status == 'error' ||
                  ((status == 'no_assignments' || status == 'needs_ocr') &&
                      isProgram);
              if (requiresAttention) problemDocuments++;
            }
          }
        }
        await _load();
        if (!mounted) return;

        setState(() {
          if (overallStatus == 'completed' &&
              problemDocuments == 0 && duplicateRecords == 0) {
            _syncMessage =
                'Sincronizzazione eseguita senza errori segnalati.';
          } else if (overallStatus == 'partial' ||
              problemDocuments > 0 || duplicateRecords > 0) {
            _error = problemDocuments > 0
                ? 'Sincronizzazione parziale: $problemDocuments documenti da controllare.'
                : duplicateRecords > 0
                    ? 'Sincronizzazione parziale: $duplicateRecords incarichi duplicati da verificare. Nessuna eliminazione automatica.'
                    : 'Sincronizzazione parziale: controlla il feed e i documenti Padlet.';
          } else {
            _error =
                'Sincronizzazione eseguita, ma il risultato non è stato confermato.';
          }
        });
      } else {
        setState(() {
          _error =
              'La sincronizzazione ha restituito lo stato ${response.status}.';
        });
      }
    } on FunctionException catch (error) {
      if (!mounted) return;

      setState(() {
        _error =
            'Errore sincronizzazione: ${error.reasonPhrase ?? 'errore Edge Function'}';
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error =
            'Non è stato possibile avviare la sincronizzazione.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _syncing = false;
        });
      }
    }
  }

  int get _importedCount {
    return _items.where(
      (item) {
        return item['status'] == 'imported';
      },
    ).length;
  }

  int get _errorCount {
    return _items.where(
      (item) {
        return item['status'] == 'error' ||
            item['status'] == 'needs_ocr' ||
            item['status'] == 'unsupported';
      },
    ).length;
  }

  int get _totalImportedAssignments {
    var total = 0;

    for (final item in _items) {
      final value =
          item['imported_assignments'];

      if (value is int) {
        total += value;
      } else if (value is num) {
        total += value.toInt();
      } else {
        total += int.tryParse(
              value?.toString() ?? '',
            ) ??
            0;
      }
    }

    return total;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.purple,
        foregroundColor: Colors.white,
        title: const Text(
          'Sincronizzazione Padlet',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Aggiorna',
            onPressed: _loading ? null : _load,
            icon: const Icon(
              Icons.refresh_rounded,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _buildBody(),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        14,
        16,
        14,
        12,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _StatBox(
                  label: 'Documenti importati',
                  value: _importedCount,
                  icon:
                      Icons.description_outlined,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _StatBox(
                  label: 'Incarichi creati',
                  value:
                      _totalImportedAssignments,
                  icon:
                      Icons.event_available_outlined,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _StatBox(
                  label: 'Da controllare',
                  value: _errorCount,
                  icon:
                      Icons.warning_amber_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed:
                  _syncing ? null : _syncNow,
              style: FilledButton.styleFrom(
                backgroundColor:
                    AppColors.buttonPurple,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(
                    16,
                  ),
                ),
              ),
              icon: _syncing
                  ? const SizedBox(
                      width: 19,
                      height: 19,
                      child:
                          CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.sync_rounded,
                    ),
              label: Text(
                _syncing
                    ? 'Sincronizzazione...'
                    : 'Sincronizza adesso',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (_syncMessage != null) ...[
            const SizedBox(height: 9),
            Text(
              _syncMessage!,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.lightPurple,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.lightPurple,
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(
            24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 44,
                color: AppColors.lightPurple,
              ),
              const SizedBox(height: 14),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color:
                      AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _load,
                style: FilledButton.styleFrom(
                  backgroundColor:
                      AppColors.buttonPurple,
                ),
                child: const Text(
                  'Riprova',
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics:
              const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 130),
            Icon(
              Icons.cloud_sync_outlined,
              size: 55,
              color:
                  AppColors.textSecondary,
            ),
            SizedBox(height: 16),
            Text(
              'Nessun documento elaborato',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 7),
            Padding(
              padding:
                  EdgeInsets.symmetric(
                horizontal: 34,
              ),
              child: Text(
                'Alla prossima sincronizzazione, i documenti trovati sul Padlet compariranno qui.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  height: 1.4,
                  color:
                      AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics:
            const AlwaysScrollableScrollPhysics(
          parent:
              BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(
          14,
          4,
          14,
          30,
        ),
        itemCount: _items.length,
        separatorBuilder: (
          context,
          index,
        ) {
          return const SizedBox(
            height: 10,
          );
        },
        itemBuilder: (
          context,
          index,
        ) {
          return _PadletItemCard(
            item: _items[index],
          );
        },
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;

  const _StatBox({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(
        12,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(
          16,
        ),
        border: Border.all(
          color: Colors.white.withAlpha(
            15,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 18,
            color: AppColors.lightPurple,
          ),
          const SizedBox(height: 9),
          Text(
            value.toString(),
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 2,
            style: const TextStyle(
              fontSize: 10,
              height: 1.2,
              color:
                  AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PadletItemCard
    extends StatelessWidget {
  final Map<String, dynamic> item;

  const _PadletItemCard({
    required this.item,
  });

  @override
  Widget build(BuildContext context) {
    final status =
        item['status']?.toString() ??
            'unknown';

    final postTitle =
        item['post_title']?.toString();

    final documentName =
        item['document_name']?.toString();

    final errorMessage =
        item['error_message']?.toString();

    final processedAt =
        _formatDateTime(
      item['processed_at']?.toString(),
    );

    final publishedAt =
        _formatDateTime(
      item['published_at']?.toString(),
    );

    final imported =
        _readInt(
      item['imported_assignments'],
    );

    final presentation =
        _statusPresentation(
      status,
    );

    return Container(
      padding: const EdgeInsets.all(
        15,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(
          18,
        ),
        border: Border.all(
          color: Colors.white.withAlpha(
            16,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(
                    0xFF2D2930,
                  ),
                  borderRadius:
                      BorderRadius.circular(
                    13,
                  ),
                ),
                child: Icon(
                  presentation.icon,
                  color: presentation.color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      postTitle == null ||
                              postTitle.isEmpty
                          ? 'Documento Padlet'
                          : postTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight:
                            FontWeight.w700,
                      ),
                    ),
                    if (documentName != null &&
                        documentName
                            .isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        documentName,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors
                              .textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(
                    0xFF302A34,
                  ),
                  borderRadius:
                      BorderRadius.circular(
                    20,
                  ),
                ),
                child: Text(
                  presentation.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight:
                        FontWeight.w700,
                    color:
                        presentation.color,
                  ),
                ),
              ),
              const Spacer(),
              if (imported > 0)
                Text(
                  '$imported incarichi',
                  style: const TextStyle(
                    fontSize: 12,
                    color:
                        AppColors.lightPurple,
                    fontWeight:
                        FontWeight.w600,
                  ),
                ),
            ],
          ),
          if (publishedAt != null) ...[
            const SizedBox(height: 12),
            _MetaRow(
              label: 'Pubblicato',
              value: publishedAt,
            ),
          ],
          if (processedAt != null) ...[
            const SizedBox(height: 5),
            _MetaRow(
              label: 'Elaborato',
              value: processedAt,
            ),
          ],
          if (errorMessage != null &&
              errorMessage.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(
                11,
              ),
              decoration: BoxDecoration(
                color: const Color(
                  0xFF2A272A,
                ),
                borderRadius:
                    BorderRadius.circular(
                  12,
                ),
              ),
              child: Text(
                errorMessage,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color:
                      AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;

  const _MetaRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color:
                  AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusPresentation {
  final String label;
  final IconData icon;
  final Color color;

  const _StatusPresentation({
    required this.label,
    required this.icon,
    required this.color,
  });
}

_StatusPresentation _statusPresentation(
  String status,
) {
  switch (status) {
    case 'imported':
      return const _StatusPresentation(
        label: 'Importato',
        icon:
            Icons.check_circle_outline_rounded,
        color: AppColors.lightPurple,
      );

    case 'no_assignments':
      return const _StatusPresentation(
        label:
            'Nessun incarico trovato',
        icon:
            Icons.search_off_rounded,
        color:
            AppColors.textSecondary,
      );

    case 'needs_ocr':
      return const _StatusPresentation(
        label: 'Richiede OCR',
        icon:
            Icons.document_scanner_outlined,
        color: Colors.white70,
      );

    case 'unsupported':
      return const _StatusPresentation(
        label:
            'Formato non supportato',
        icon:
            Icons.block_outlined,
        color: Colors.white70,
      );

    case 'error':
      return const _StatusPresentation(
        label: 'Errore',
        icon:
            Icons.error_outline_rounded,
        color: Colors.white70,
      );

    case 'discovered':
      return const _StatusPresentation(
        label: 'Da elaborare',
        icon:
            Icons.schedule_rounded,
        color:
            AppColors.textSecondary,
      );

    default:
      return const _StatusPresentation(
        label: 'Stato sconosciuto',
        icon:
            Icons.help_outline_rounded,
        color:
            AppColors.textSecondary,
      );
  }
}

int _readInt(
  dynamic value,
) {
  if (value is int) {
    return value;
  }

  if (value is num) {
    return value.toInt();
  }

  return int.tryParse(
        value?.toString() ?? '',
      ) ??
      0;
}

String? _formatDateTime(
  String? value,
) {
  if (value == null ||
      value.isEmpty) {
    return null;
  }

  final date =
      DateTime.tryParse(
    value,
  )?.toLocal();

  if (date == null) {
    return null;
  }

  final day =
      date.day
          .toString()
          .padLeft(
            2,
            '0',
          );

  final month =
      date.month
          .toString()
          .padLeft(
            2,
            '0',
          );

  final year =
      date.year.toString();

  final hour =
      date.hour
          .toString()
          .padLeft(
            2,
            '0',
          );

  final minute =
      date.minute
          .toString()
          .padLeft(
            2,
            '0',
          );

  return '$day/$month/$year · $hour:$minute';
}