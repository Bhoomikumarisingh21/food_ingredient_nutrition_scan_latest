import 'package:flutter/material.dart';
import '../app.dart';
import '../models/scan_record.dart';
import '../services/history_store.dart';
import 'result_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  static const route = '/history';

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _store = HistoryStore();
  late Future<List<ScanRecord>> _future;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _future = _store.load();
  }

  Future<void> _reload() async => setState(() { _future = _store.load(); });

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Clear all history?'),
        content: const Text('All scan records will be permanently deleted. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade600),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) { await _store.clear(); await _reload(); }
  }

  // ── Date grouping ──
  Map<String, List<ScanRecord>> _group(List<ScanRecord> items) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final result = <String, List<ScanRecord>>{};
    for (final r in items) {
      final dt = DateTime.fromMillisecondsSinceEpoch(r.scannedAtMs);
      final day = DateTime(dt.year, dt.month, dt.day);
      final diff = today.difference(day).inDays;
      final key = diff == 0 ? 'Today' : diff == 1 ? 'Yesterday' : diff < 7 ? 'This Week' : 'Earlier';
      result.putIfAbsent(key, () => []).add(r);
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          IconButton(tooltip: 'Clear all', onPressed: _confirmClear, icon: const Icon(Icons.delete_outline_rounded)),
        ],
      ),
      body: FutureBuilder<List<ScanRecord>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF10B981)));
          }
          final all = snap.data ?? const <ScanRecord>[];

          if (all.isEmpty) return _EmptyState();

          // Filter by search
          final filtered = _searchQuery.isEmpty
              ? all
              : all.where((r) =>
                  r.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                  r.brand.toLowerCase().contains(_searchQuery.toLowerCase())).toList();

          final favorites = filtered.where((x) => x.isFavorite).toList();
          final others = filtered.where((x) => !x.isFavorite).toList();
          final groups = _group(others);
          const groupOrder = ['Today', 'Yesterday', 'This Week', 'Earlier'];

          return RefreshIndicator(
            onRefresh: _reload,
            color: AppColors.primary,
            child: CustomScrollView(
              slivers: [
                // Search bar
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: TextField(
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: InputDecoration(
                        hintText: 'Search products…',
                        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                        prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF10B981), size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => setState(() => _searchQuery = ''))
                            : null,
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.grey.shade200)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.grey.shade200)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF10B981), width: 1.5)),
                      ),
                    ),
                  ),
                ),

                // Results count
                if (_searchQuery.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 16, 0),
                      child: Text('${filtered.length} result${filtered.length != 1 ? "s" : ""}',
                          style: TextStyle(fontSize: 12.5, color: Colors.grey.shade500, fontWeight: FontWeight.w500)),
                    ),
                  ),

                // Favorites section
                if (favorites.isNotEmpty) ...[
                  _SectionHeader(icon: Icons.favorite_rounded, label: 'Favourites ❤️', color: AppColors.danger),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => _RecordTile(record: favorites[i],
                          onOpen: () => Navigator.of(context).pushNamed(ResultScreen.route, arguments: ResultArgs(barcode: favorites[i].barcode)),
                          onToggleFavorite: () async { await _store.toggleFavorite(favorites[i].barcode); if (mounted) await _reload(); }),
                        childCount: favorites.length,
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
                ],

                // Date-grouped sections
                for (final key in groupOrder)
                  if (groups.containsKey(key) && groups[key]!.isNotEmpty) ...[
                    _SectionHeader(icon: _iconForGroup(key), label: key, color: AppColors.primaryDark),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (_, i) {
                            final r = groups[key]![i];
                            return _RecordTile(record: r,
                              onOpen: () => Navigator.of(context).pushNamed(ResultScreen.route, arguments: ResultArgs(barcode: r.barcode)),
                              onToggleFavorite: () async { await _store.toggleFavorite(r.barcode); if (mounted) await _reload(); });
                          },
                          childCount: groups[key]!.length,
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 16)),
                  ],

                // No results for search
                if (filtered.isEmpty && _searchQuery.isNotEmpty)
                  SliverFillRemaining(
                    child: Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.search_off_rounded, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text('No results for "$_searchQuery"', style: TextStyle(color: Colors.grey.shade500)),
                      ]),
                    ),
                  ),

                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          );
        },
      ),
    );
  }

  IconData _iconForGroup(String key) {
    return switch (key) {
      'Today' => Icons.today_rounded,
      'Yesterday' => Icons.history_toggle_off_rounded,
      'This Week' => Icons.date_range_rounded,
      _ => Icons.calendar_month_rounded,
    };
  }
}

// ── Section header ──
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(_) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
      child: Row(children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: color)),
      ]),
    ),
  );
}

// ── Empty state ──
class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 80, height: 80,
          decoration: BoxDecoration(color: const Color(0xFFF0FDF4), borderRadius: BorderRadius.circular(20)),
          child: const Icon(Icons.qr_code_scanner_rounded, size: 40, color: Color(0xFF10B981))),
        const SizedBox(height: 24),
        const Text('No scans yet', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: Color(0xFF111827))),
        const SizedBox(height: 8),
        Text('Scan your first product to see it here.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: Colors.grey.shade500, height: 1.5)),
      ]),
    );
  }
}

// ── Record tile ──
class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record, required this.onOpen, required this.onToggleFavorite});
  final ScanRecord record;
  final VoidCallback onOpen, onToggleFavorite;

  Color get _scoreColor {
    if (record.ratingLabel == 'Good') return const Color(0xFF10B981);
    if (record.ratingLabel == 'Moderate') return const Color(0xFFF59E0B);
    if (record.ratingLabel == 'Avoid') return const Color(0xFFEF4444);
    return Colors.grey;
  }

  String _timeAgo(int ms) {
    final diff = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    const m = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${m[d.month]}';
  }

  @override
  Widget build(BuildContext context) {
    final c = _scoreColor;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
          child: Row(children: [
            // Score badge
            Container(
              width: 54, height: 54,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [c.withValues(alpha: 0.12), c.withValues(alpha: 0.06)]),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: c.withValues(alpha: 0.30), width: 1.5),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('${record.healthScore}', style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 17, height: 1)),
                Text('/100', style: TextStyle(color: c.withValues(alpha: 0.65), fontSize: 9, fontWeight: FontWeight.w600)),
              ]),
            ),
            const SizedBox(width: 14),
            // Info
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(record.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF1B2C1E))),
                const SizedBox(height: 4),
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(color: c.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(6)),
                    child: Text(record.ratingLabel, style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 10.5))),
                  const SizedBox(width: 7),
                  Expanded(child: Text(record.brand, style: TextStyle(color: Colors.grey.shade500, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ]),
                const SizedBox(height: 4),
                Row(children: [
                  Icon(Icons.access_time_rounded, size: 11, color: Colors.grey.shade400),
                  const SizedBox(width: 3),
                  Text(_timeAgo(record.scannedAtMs), style: TextStyle(color: Colors.grey.shade400, fontSize: 11)),
                ]),
              ]),
            ),
            // Favorite
            IconButton(
              tooltip: record.isFavorite ? 'Remove favourite' : 'Add favourite',
              onPressed: onToggleFavorite,
              icon: Icon(record.isFavorite ? Icons.favorite_rounded : Icons.favorite_outline_rounded,
                  color: record.isFavorite ? Colors.red.shade400 : Colors.grey.shade300, size: 22),
            ),
          ]),
        ),
      ),
    );
  }
}
