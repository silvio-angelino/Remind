import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';

bool _isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

Color _pageBackground(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor;

Color _surfaceColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.surface : Colors.white;

Color _iconSurfaceColor(BuildContext context) => _isDarkTheme(context)
    ? const Color(0xFF2C2830)
    : const Color(0xFFF0EAF3);

Color _secondaryTextColor(BuildContext context) => _isDarkTheme(context)
    ? AppColors.textSecondary
    : const Color(0xFF6E6872);

Color _accentColor(BuildContext context) =>
    _isDarkTheme(context) ? AppColors.lightPurple : AppColors.purple;

Color _borderColor(BuildContext context) => _isDarkTheme(context)
    ? Colors.white.withValues(alpha: 0.07)
    : const Color(0xFFD9CFDE);

class AdminIssueReportsScreen extends StatefulWidget {
  const AdminIssueReportsScreen({super.key});

  @override
  State<AdminIssueReportsScreen> createState() =>
      _AdminIssueReportsScreenState();
}

class _AdminIssueReportsScreenState extends State<AdminIssueReportsScreen> {
  final SupabaseClient _client = Supabase.instance.client;

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _reports = [];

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
      final result = await _client.rpc('admin_issue_reports_v1');
      final loaded = <Map<String, dynamic>>[];

      if (result is List) {
        for (final item in result) {
          if (item is Map) {
            loaded.add(Map<String, dynamic>.from(item));
          }
        }
      }

      if (!mounted) return;

      setState(() {
        _reports = loaded;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'Non sono riuscito a caricare le segnalazioni.';
      });
    }
  }

  Future<void> _setResolved(
    Map<String, dynamic> report,
    bool resolved,
  ) async {
    final id = report['id']?.toString();
    if (id == null || id.isEmpty) return;

    try {
      await _client.rpc(
        'admin_set_issue_report_status_v1',
        params: {
          'p_report_id': id,
          'p_resolved': resolved,
        },
      );

      await _load();
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Non sono riuscito ad aggiornare la segnalazione.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final open = _reports.where((e) => e['status'] == 'open').toList();
    final resolved =
        _reports.where((e) => e['status'] == 'resolved').toList();

    return Scaffold(
      backgroundColor: _pageBackground(context),
      appBar: AppBar(
        backgroundColor: AppColors.purple,
        foregroundColor: Colors.white,
        title: const Text(
          'Segnalazioni',
          style: TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(
              Icons.refresh_rounded,
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _body(
          open,
          resolved,
        ),
      ),
    );
  }

  Widget _body(
    List<Map<String, dynamic>> open,
    List<Map<String, dynamic>> resolved,
  ) {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(
          color: _accentColor(context),
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: _accentColor(context),
                size: 36,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _secondaryTextColor(context),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _load,
                child: const Text('Riprova'),
              ),
            ],
          ),
        ),
      );
    }

    if (_reports.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.task_alt_rounded,
                size: 38,
                color: _accentColor(context),
              ),
              const SizedBox(height: 13),
              const Text(
                'Nessuna segnalazione',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Quando un utente segnala un malfunzionamento '
                'comparirà qui.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  height: 1.45,
                  color: _secondaryTextColor(context),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      color: _accentColor(context),
      backgroundColor: _surfaceColor(context),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(
          18,
          22,
          18,
          38,
        ),
        children: [
          _Summary(
            openCount: open.length,
            resolvedCount: resolved.length,
          ),
          const SizedBox(height: 24),
          if (open.isNotEmpty) ...[
            const _SectionTitle('Da gestire'),
            const SizedBox(height: 10),
            for (final report in open) ...[
              _ReportCard(
                report: report,
                resolved: false,
                onAction: () => _setResolved(
                  report,
                  true,
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
          if (resolved.isNotEmpty) ...[
            if (open.isNotEmpty)
              const SizedBox(height: 16),
            const _SectionTitle('Risolte'),
            const SizedBox(height: 10),
            for (final report in resolved) ...[
              _ReportCard(
                report: report,
                resolved: true,
                onAction: () => _setResolved(
                  report,
                  false,
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  final int openCount;
  final int resolvedCount;

  const _Summary({
    required this.openCount,
    required this.resolvedCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: _surfaceColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _borderColor(context),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.support_agent_rounded,
            color: _accentColor(context),
            size: 26,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$openCount da gestire',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$resolvedCount risolte',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: _secondaryTextColor(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final Map<String, dynamic> report;
  final bool resolved;
  final VoidCallback onAction;

  const _ReportCard({
    required this.report,
    required this.resolved,
    required this.onAction,
  });

  String _dateLabel() {
    final raw = report['created_at']?.toString();
    final date = raw == null
        ? null
        : DateTime.tryParse(raw)?.toLocal();

    if (date == null) return '';

    String two(int value) => value.toString().padLeft(2, '0');

    return '${two(date.day)}/${two(date.month)}/${date.year} · '
        '${two(date.hour)}:${two(date.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final first = report['first_name']?.toString() ?? '';
    final last = report['last_name']?.toString() ?? '';
    final name = '$first $last'.trim();
    final email = report['email']?.toString() ?? '';
    final message = report['message']?.toString() ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surfaceColor(context),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: _borderColor(context),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 39,
                height: 39,
                decoration: BoxDecoration(
                  color: _iconSurfaceColor(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  resolved
                      ? Icons.check_rounded
                      : Icons.bug_report_outlined,
                  color: _accentColor(context),
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Utente Remind' : name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      email.isNotEmpty ? email : _dateLabel(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: _secondaryTextColor(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (email.isNotEmpty)
                Text(
                  _dateLabel(),
                  style: TextStyle(
                    fontSize: 10.5,
                    color: _secondaryTextColor(context),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            message,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.48,
            ),
          ),
          const SizedBox(height: 15),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onAction,
              icon: Icon(
                resolved
                    ? Icons.refresh_rounded
                    : Icons.check_rounded,
                size: 18,
              ),
              label: Text(
                resolved ? 'Riapri' : 'Segna come risolto',
              ),
              style: TextButton.styleFrom(
                foregroundColor: _accentColor(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
