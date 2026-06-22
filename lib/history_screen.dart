import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'widgets/readable_math_text.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme_provider.dart';
import 'result_screen.dart';
import 'settings_helper.dart';
import 'app_router.dart';
import 'theme/volterra_ui.dart';
import 'widgets/app_widgets.dart';
 

class HistoryEntry {
  final String id;
  final String equation;
  final List<String> solution;
  final DateTime timestamp;

  HistoryEntry({
    required this.id, required this.equation,
    required this.solution, required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'id': id, 'equation': equation,
    'solution': solution, 'timestamp': timestamp.toIso8601String(),
  };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
    id: j['id'] as String,
    equation: j['equation'] as String,
    solution: List<String>.from(j['solution'] as List),
    timestamp: DateTime.parse(j['timestamp'] as String),
  );
}

class HistoryStorage {
  static const _key = 'volterra_history';
  static SharedPreferences? _prefs;

  static Future<SharedPreferences> _preferences() async =>
      _prefs ??= await SharedPreferences.getInstance();

  static Future<List<HistoryEntry>> load() async {
    final prefs = await _preferences();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    final List decoded = jsonDecode(raw) as List;
    return decoded
        .map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  static Future<void> _save(List<HistoryEntry> entries) async {
    final prefs = await _preferences();
    await prefs.setString(
      _key,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }

  /// Adds entry — replaces any existing entry with the same equation
  /// so there is never a duplicate in the history list.
  static Future<void> add(HistoryEntry entry) async {
    final entries = await load();
    entries.removeWhere((e) =>
    e.equation.trim().toLowerCase() ==
        entry.equation.trim().toLowerCase());
    entries.insert(0, entry);
    if (entries.length > 50) entries.removeRange(50, entries.length);
    await _save(entries);
  }

  static Future<void> delete(String id) async {
    final entries = await load();
    entries.removeWhere((e) => e.id == id);
    await _save(entries);
  }

  static Future<void> clear() async {
    final prefs = await _preferences();
    await prefs.remove(_key);
  }
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<HistoryEntry> _entries = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final entries = await HistoryStorage.load();
    if (mounted) setState(() { _entries = entries; _loading = false; });
  }

  Future<void> _deleteOne(String id) async {
    await HistoryStorage.delete(id);
    setState(() => _entries.removeWhere((e) => e.id == id));
  }

  Future<void> _confirmDeleteOne(HistoryEntry entry) async {
    final theme = context.read<ThemeProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.surfaceColor,
        title: Text('Delete Entry', style: TextStyle(color: theme.primaryTextColor)),
        content: Text(
          'Remove this equation from history?\n\n"${entry.equation}"',
          style: TextStyle(color: theme.secondaryTextColor),
          maxLines: 4, overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: theme.subtleTextColor)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete',
                style: TextStyle(color: Colors.red.shade400, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirmed == true) _deleteOne(entry.id);
  }

  Future<void> _clearAll() async {
    final theme = context.read<ThemeProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.surfaceColor,
        title: Text('Clear All History', style: TextStyle(color: theme.primaryTextColor)),
        content: Text('This will delete all saved equations.',
            style: TextStyle(color: theme.secondaryTextColor)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: theme.subtleTextColor)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Clear All',
                style: TextStyle(color: Colors.red.shade400, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await HistoryStorage.clear();
      setState(() => _entries = []);
    }
  }

  String _formatDate(DateTime dt) {
    const months = ['Jan','Feb','Mar','Apr','May','Jun',
      'Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}  '
        '${dt.hour.toString().padLeft(2,'0')}:${dt.minute.toString().padLeft(2,'0')}';
  }

  /// Textbook-style math preview (same pipeline as the equation preview screen).
  Widget _equationPreview(String equation, ThemeProvider theme) {
    return ReadableMathText(
      source: equation,
      fontSize: 13,
      align: TextAlign.center,
      maxLines: 3,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: VolterraAppBar(
        title: 'History',
        actions: [
          if (_entries.isNotEmpty)
            IconButton(
              icon: Icon(Icons.delete_sweep, color: theme.appBarForeground),
              tooltip: 'Clear All',
              onPressed: _clearAll,
            ),
          const SettingsIconButton(),
        ],
      ),
      body: VolterraScreenBackdrop(
        child: _loading
          ? Center(child: CircularProgressIndicator(color: theme.accentColor))
          : _entries.isEmpty
          ? const EmptyState(
              icon: Icons.history_rounded,
              title: 'No saved equations yet',
              subtitle: 'Completed solutions appear here automatically.',
            )
          : ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _entries.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          final e = _entries[i];
          return Card(
            color: theme.surfaceColor,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: theme.borderColor.withValues(alpha: 0.45)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.push(context,
                AppRouter.scaleRoute(ResultScreen(
                  solutionSteps: e.solution,
                  equation: e.equation,
                  isFromHistory: true,
                )),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: VolterraUi.cardInner,
                        border: Border.all(
                          color: VolterraUi.teal.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          '∫',
                          style: TextStyle(
                            fontSize: 22,
                            color: VolterraUi.teal,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _equationPreview(e.equation, theme),
                        const SizedBox(height: 4),
                        Text(_formatDate(e.timestamp),
                            style: TextStyle(color: theme.subtleTextColor,
                                fontSize: 11)),
                      ],
                    )),
                    // Individual delete button
                    IconButton(
                      icon: Icon(Icons.delete_outline,
                          color: Colors.red.shade300, size: 22),
                      tooltip: 'Delete this entry',
                      onPressed: () => _confirmDeleteOne(e),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      ),
    );
  }
}