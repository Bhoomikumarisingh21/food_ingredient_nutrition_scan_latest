import 'package:flutter/material.dart';
import '../app.dart';
import '../state/session.dart';
import '../models/scan_record.dart';
import '../services/history_store.dart';
import 'history_screen.dart';
import 'scan_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  static const route = '/home';

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final HistoryStore _historyStore = HistoryStore();
  List<ScanRecord> _todayScans = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTodayStats();
  }

  Future<void> _loadTodayStats() async {
    final all = await _historyStore.load();
    final now = DateTime.now();
    final today = all.where((r) {
      final dt = DateTime.fromMillisecondsSinceEpoch(r.scannedAtMs);
      return dt.year == now.year && dt.month == now.month && dt.day == now.day;
    }).toList();

    if (mounted) {
      setState(() {
        _todayScans = today;
        _isLoading = false;
      });
    }
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 5)  return 'Good night';
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final name = Session.instance.displayName;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: CustomScrollView(
        slivers: [
          // ── Premium hero header ──
          SliverToBoxAdapter(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF065F46), Color(0xFF059669)],
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top bar
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 16, 0),
                      child: Row(
                        children: [
                          // App icon
                          Container(
                            width: 38, height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Text('NutriScan', style: TextStyle(color: Colors.white.withValues(alpha: 0.95), fontSize: 16, fontWeight: FontWeight.w700)),
                          const Spacer(),
                          IconButton(
                            onPressed: () => Navigator.of(context).pushNamed(HistoryScreen.route),
                            icon: const Icon(Icons.history_rounded, color: Colors.white),
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white.withValues(alpha: 0.18),
                              padding: const EdgeInsets.all(8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Greeting
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${_greeting()}${name != null ? ', $name' : ''} 👋',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 14, fontWeight: FontWeight.w500)),
                          const SizedBox(height: 4),
                          const Text('What are you\neating today?',
                              style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, height: 1.2, letterSpacing: -0.8)),
                        ],
                      ),
                    ),
                    // Primary scan CTA
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                      child: _PrimaryScanCard(
                        onScan: () => Navigator.of(context).pushNamed(ScanScreen.route),
                        onUpload: () => Navigator.of(context).pushNamed(ScanScreen.route, arguments: true),
                      ),
                    ),
                    const SizedBox(height: 0),
                  ],
                ),
              ),
            ),
          ),

          // ── Quick stats strip ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: Row(
                children: [
                  _StatChip(icon: Icons.verified_rounded, label: 'OpenFoodFacts', color: AppColors.primary),
                  const SizedBox(width: 8),
                  _StatChip(icon: Icons.auto_awesome_rounded, label: 'Gemini AI Insights', color: AppColors.purple),
                ],
              ),
            ),
          ),

          // ── Daily Tracking ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
              child: _isLoading ? const SizedBox(height: 100, child: Center(child: CircularProgressIndicator())) : _DailyTrackerCard(scans: _todayScans),
            ),
          ),

          // ── Section: Features ──
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 28, 20, 12),
              child: Text('What we analyse', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.ink, letterSpacing: -0.3)),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid.count(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.1,
              children: const [
                _FeatureCard(icon: Icons.monitor_heart_outlined,  color: AppColors.primary,  title: 'Health Score', subtitle: 'AI-powered\n0–100 rating'),
                _FeatureCard(icon: Icons.warning_amber_rounded,   color: AppColors.danger,   title: 'Allergens',    subtitle: 'Detect hidden\ntriggers instantly'),
                _FeatureCard(icon: Icons.bar_chart_rounded,       color: AppColors.info,     title: 'Nutrition',    subtitle: 'Full macro &\nmicro breakdown'),
                _FeatureCard(icon: Icons.volume_up_rounded,       color: AppColors.purple,   title: 'Voice Assist', subtitle: 'Audio readout\nfor accessibility'),
              ],
            ),
          ),

          // ── How it works ──
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 28, 20, 12),
              child: Text('How it works', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.ink, letterSpacing: -0.3)),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Column(
                  children: [
                    _StepRow(step: '1', icon: Icons.camera_alt_rounded, title: 'Scan or Upload', subtitle: 'Point your camera at any barcode or pick a photo from gallery.'),
                    Divider(height: 1, indent: 64),
                    _StepRow(step: '2', icon: Icons.cloud_download_outlined, title: 'Fetch Data', subtitle: 'We instantly query OpenFoodFacts with 3M+ products.'),
                    Divider(height: 1, indent: 64),
                    _StepRow(step: '3', icon: Icons.insights_rounded, title: 'Get Insights', subtitle: 'See health score, allergens, nutrients and personalised tips.'),
                  ],
                ),
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 48)),
        ],
      ),
    );
  }
}

// ─────────────────────── Widgets ───────────────────────

class _DailyTrackerCard extends StatelessWidget {
  const _DailyTrackerCard({required this.scans});
  final List<ScanRecord> scans;

  @override
  Widget build(BuildContext context) {
    if (scans.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.border)),
        child: Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle), child: const Icon(Icons.monitor_weight_outlined, color: AppColors.inkLight)),
          const SizedBox(width: 16),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("No scans today", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppColors.ink)),
            SizedBox(height: 4),
            Text("Start scanning to track your daily health score.", style: TextStyle(fontSize: 13, color: AppColors.inkLight)),
          ])),
        ]),
      );
    }

    final avgScore = scans.fold(0, (sum, r) => sum + r.healthScore) / scans.length;
    final color = avgScore >= 70 ? AppColors.primary : avgScore >= 40 ? AppColors.warning : AppColors.danger;
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white, 
        borderRadius: BorderRadius.circular(20), 
        border: Border.all(color: color.withValues(alpha: 0.3)),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(children: [
        SizedBox(
          width: 56, height: 56,
          child: Stack(fit: StackFit.expand, children: [
            CircularProgressIndicator(
              value: avgScore / 100,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation(color),
              strokeWidth: 6,
            ),
            Center(child: Text(avgScore.round().toString(), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: color))),
          ]),
        ),
        const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text("Today's Health Average", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.ink)),
          const SizedBox(height: 4),
          Text("Based on ${scans.length} item${scans.length == 1 ? '' : 's'} scanned today.", style: const TextStyle(fontSize: 12.5, color: AppColors.inkMid)),
        ])),
      ]),
    );
  }
}

class _PrimaryScanCard extends StatefulWidget {
  const _PrimaryScanCard({required this.onScan, required this.onUpload});
  final VoidCallback onScan, onUpload;
  @override
  State<_PrimaryScanCard> createState() => _PrimaryScanCardState();
}

class _PrimaryScanCardState extends State<_PrimaryScanCard> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);

  @override
  void dispose() { _pulse.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Scan button
          GestureDetector(
            onTap: widget.onScan,
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (context, child) => Container(
                width: double.infinity,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.08 + 0.06 * _pulse.value), blurRadius: 20 + 8 * _pulse.value, offset: const Offset(0, 8)),
                  ],
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.qr_code_scanner_rounded, color: AppColors.primaryDark, size: 24),
                    SizedBox(width: 12),
                    Text('Scan Barcode', style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w800, fontSize: 16)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Row: divider + upload
          InkWell(
            onTap: widget.onUpload,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.image_outlined, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Text('Upload from gallery', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppColors.border),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 13, color: color),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.inkMid)),
    ]),
  );
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.icon, required this.color, required this.title, required this.subtitle});
  final IconData icon;
  final Color color;
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4))],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: color, size: 20),
        ),
        const Spacer(),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.ink, letterSpacing: -0.2)),
        const SizedBox(height: 3),
        Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.inkMid, height: 1.4)),
      ],
    ),
  );
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, required this.icon, required this.title, required this.subtitle});
  final String step, title, subtitle;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36, height: 36,
          decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(10)),
          child: Center(child: Text(step, style: const TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w800, fontSize: 15))),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 15, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.ink)),
          ]),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontSize: 12.5, color: AppColors.inkMid, height: 1.4)),
        ])),
      ],
    ),
  );
}
