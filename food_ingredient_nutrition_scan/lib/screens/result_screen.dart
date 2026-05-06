import 'package:flutter/material.dart';
import '../app.dart';

import '../models/product_info.dart';
import '../models/scan_record.dart';
import '../services/health_score.dart';
import '../services/history_store.dart';
import '../services/open_food_facts_api.dart';
import '../services/voice_service.dart';
import '../services/gemini_service.dart';
import 'scan_screen.dart';
import 'chat_screen.dart';

class ResultArgs {
  const ResultArgs({this.barcode, this.ocrText});
  final String? barcode;
  final String? ocrText;
}

class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key});
  static const route = '/result';

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  final _api = OpenFoodFactsApi();
  final _history = HistoryStore();
  final _voice = VoiceService();

  ProductInfo? _product;
  Object? _error;
  bool _loading = true;
  bool _speaking = false;
  bool _savedFavorite = false;

  GeminiInsights? _geminiInsights;
  bool _geminiLoading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is ResultArgs) {
      _load(barcode: args.barcode, ocrText: args.ocrText);
    } else if (args is String) {
      _load(barcode: args);
    } else {
      _fail('Missing barcode or OCR argument');
    }
  }

  Future<void> _load({String? barcode, String? ocrText}) async {
    if (!_loading) return;
    setState(() => _loading = true);
    try {
      ProductInfo? product;
      if (ocrText != null) {
        product = ProductInfo(
          barcode: 'OCR-SCAN',
          name: 'Custom Product',
          brand: 'Scanned via Text Recognition',
          imageUrl: null,
          caloriesKcal: null,
          sugarG: null, fatG: null, saltG: null, proteinG: null,
          ingredientsText: ocrText,
          allergens: [],
        );
      } else if (barcode != null) {
        product = await _api.fetchByBarcode(barcode);
      }
      
      if (!mounted) return;
      if (product == null) { _fail('No product found for barcode $barcode'); return; }

      setState(() { _product = product; _loading = false; });
      
      final score = computeHealthScore(sugarG: product.sugarG, fatG: product.fatG, saltG: product.saltG, allergens: product.allergens);
      await _history.upsert(ScanRecord(
        barcode: product.barcode, name: product.displayName, brand: product.displayBrand,
        healthScore: score.score, ratingLabel: score.label,
        scannedAtMs: DateTime.now().millisecondsSinceEpoch, isFavorite: false,
      ));
      if (!mounted) return;
      setState(() {});

      // Fetch Gemini insights asynchronously
      _fetchGeminiInsights(product);
    } catch (e) {
      if (!mounted) return;
      _fail(e);
    }
  }

  Future<void> _fetchGeminiInsights(ProductInfo p) async {
    final insights = await GeminiService.instance.generateProductInsights(p);
    if (!mounted) return;
    setState(() {
      _geminiInsights = insights;
      _geminiLoading = false;
    });
  }

  void _fail(Object e) => setState(() { _error = e; _loading = false; });

  Future<void> _speakSummary(HealthScoreResult score) async {
    if (_product == null || _speaking) return;
    setState(() => _speaking = true);
    final p = _product!;
    final text = [
      p.displayName, 'Health score ${score.score}. ${score.label}.',
      if (p.allergens.isNotEmpty) 'Allergen warning: ${p.allergens.take(4).join(", ")}.',
      if (score.reasons.isNotEmpty) 'Reasons: ${score.reasons.take(3).join(". ")}.',
    ].join(' ');
    try { await _voice.speak(text); } finally { if (mounted) setState(() => _speaking = false); }
  }

  Future<void> _toggleFavorite() async {
    final p = _product; if (p == null) return;
    await _history.toggleFavorite(p.barcode);
    if (!mounted) return;
    setState(() => _savedFavorite = !_savedFavorite);
  }

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    final barcode = args is ResultArgs 
        ? (args.barcode ?? (args.ocrText != null ? 'OCR Scan' : '')) 
        : (args is String ? args : '');
    final p = _product;
    final score = p == null ? null : computeHealthScore(sugarG: p.sugarG, fatG: p.fatG, saltG: p.saltG, allergens: p.allergens);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Result'),
        actions: [
          IconButton(
            tooltip: 'Scan again',
            onPressed: () => Navigator.of(context).pushReplacementNamed(ScanScreen.route),
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
        ],
      ),
      body: _loading
          ? const _LoadingState()
          : _error != null
              ? _ErrorState(barcode: barcode, error: _error!, onRetry: () => Navigator.of(context).pushReplacementNamed(ScanScreen.route))
              : _ResultBody(
                  product: p!, score: score!, speaking: _speaking, savedFavorite: _savedFavorite, 
                  geminiInsights: _geminiInsights, geminiLoading: _geminiLoading,
                  onSpeak: () => _speakSummary(score), onFavorite: _toggleFavorite),
      floatingActionButton: _loading || _error != null || p == null ? null : FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(ChatScreen.route(p)),
        icon: const Icon(Icons.auto_awesome_rounded),
        label: const Text('Ask AI', style: TextStyle(fontWeight: FontWeight.w700)),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
    );
  }
}

// ─────────────────────── Loading ───────────────────────

class _LoadingState extends StatelessWidget {
  const _LoadingState();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 56, height: 56, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.primary)),
          const SizedBox(height: 20),
          const Text('Fetching product data…', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.ink)),
          const SizedBox(height: 6),
          const Text('Powered by OpenFoodFacts', style: TextStyle(fontSize: 12.5, color: AppColors.inkLight)),
        ],
      ),
    );
  }
}

// ─────────────────────── Result body ───────────────────────

class _ResultBody extends StatelessWidget {
  const _ResultBody({
    required this.product, required this.score, required this.speaking,
    required this.savedFavorite, required this.onSpeak, required this.onFavorite,
    required this.geminiInsights, required this.geminiLoading,
  });

  final ProductInfo product;
  final HealthScoreResult score;
  final GeminiInsights? geminiInsights;
  final bool geminiLoading;
  final bool speaking, savedFavorite;
  final VoidCallback onSpeak, onFavorite;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
      children: [
        if (geminiInsights?.isDietMismatch == true) ...[
          _AlertBanner(message: geminiInsights!.alertMessage),
          const SizedBox(height: 16),
        ],
        _HeroCard(product: product, score: score),
        const SizedBox(height: 16),
        // Eco-Score & Nutri-Score row
        if (product.ecoScoreGrade != null || product.nutriScoreGrade != null) ...[
          _SustainabilityCard(ecoScore: product.ecoScoreGrade, nutriScore: product.nutriScoreGrade),
          const SizedBox(height: 16),
        ],
        _NutritionCard(product: product),
        const SizedBox(height: 12),
        if (product.allergens.isNotEmpty) ...[
          _AllergenCard(allergens: product.allergens),
          const SizedBox(height: 12),
        ],
        if (product.ingredientsText != null && product.ingredientsText!.trim().isNotEmpty) ...[
          _ExpandableCard(
            icon: Icons.list_alt_rounded,
            iconColor: const Color(0xFF5D4037),
            iconBg: const Color(0xFFFFF3E0),
            title: 'Ingredients',
            child: Text(product.ingredientsText!, style: const TextStyle(fontSize: 13, color: AppColors.inkMid, height: 1.55)),
          ),
          const SizedBox(height: 12),
        ],
        _ScoringCard(score: score, geminiInsights: geminiInsights, geminiLoading: geminiLoading),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _ActionButton(
                icon: speaking ? Icons.stop_circle_outlined : Icons.volume_up_rounded,
                label: speaking ? 'Stop' : 'Read Aloud',
                onTap: onSpeak,
                isPrimary: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ActionButton(
                icon: savedFavorite ? Icons.favorite_rounded : Icons.favorite_outline_rounded,
                label: savedFavorite ? 'Saved ✓' : 'Save',
                onTap: onFavorite,
                isPrimary: false,
                accent: savedFavorite ? AppColors.danger : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'Data: OpenFoodFacts  •  Values per 100g  •  RDI based on 2000kcal/day',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10.5, color: AppColors.inkLight),
        ),
      ],
    );
  }
}

// ─────────────────────── Hero gradient card with animated gauge ───────────────────────

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.product, required this.score});
  final ProductInfo product;
  final HealthScoreResult score;

  @override
  Widget build(BuildContext context) {
    final c = score.color;
    final dark = Color.lerp(c, Colors.black, 0.20)!;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [c, dark],
        ),
        boxShadow: [BoxShadow(color: c.withValues(alpha: 0.40), blurRadius: 28, offset: const Offset(0, 10))],
      ),
      child: Stack(
        children: [
          // Decorative circles
          Positioned(top: -40, right: -40,
            child: Container(width: 180, height: 180, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.07)))),
          Positioned(bottom: -30, left: -30,
            child: Container(width: 120, height: 120, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.05)))),
          // Content
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Animated gauge
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: score.score.toDouble()),
                      duration: const Duration(milliseconds: 1400),
                      curve: Curves.easeOutCubic,
                      builder: (ctx, val, _) => SizedBox(
                        width: 108, height: 108,
                        child: CustomPaint(
                          painter: _GaugePainter(progress: val, barColor: Colors.white),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(val.round().toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 32, height: 1)),
                                Text('/100', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(score.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 26, letterSpacing: -0.5)),
                          const SizedBox(height: 4),
                          Text(product.displayName, maxLines: 2, overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.82), fontSize: 13.5, fontWeight: FontWeight.w500, height: 1.3)),
                          const SizedBox(height: 12),
                          Wrap(spacing: 6, runSpacing: 6, children: [
                            _HeroChip(label: score.score >= 70 ? '✅ Safe to eat' : score.score >= 40 ? '⚠️ Consume moderately' : '❌ Avoid'),
                            if (product.allergens.isNotEmpty)
                              _HeroChip(label: '🚨 ${product.allergens.length} allergen${product.allergens.length > 1 ? "s" : ""}'),
                          ]),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Bottom info row
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: Container(
                          width: 40, height: 40,
                          color: Colors.white.withValues(alpha: 0.18),
                          child: product.imageUrl == null
                              ? Icon(Icons.fastfood_rounded, size: 22, color: Colors.white.withValues(alpha: 0.8))
                              : Image.network(product.imageUrl!, fit: BoxFit.cover,
                                  errorBuilder: (ctx, e, s) => Icon(Icons.fastfood_rounded, size: 22, color: Colors.white.withValues(alpha: 0.8))),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(product.displayBrand, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                          Text('Barcode: ${product.barcode}', style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11)),
                        ]),
                      ),
                      if (score.reasons.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text('${score.reasons.length} flag${score.reasons.length != 1 ? "s" : ""}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                        ),
                    ],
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

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white.withValues(alpha: 0.28))),
    child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
  );
}

// ─────────────────────── Gauge painter (uses double for animation) ───────────────────────

class _GaugePainter extends CustomPainter {
  const _GaugePainter({required this.progress, required this.barColor});
  final double progress;
  final Color barColor;

  static const _start = 2.35;
  static const _sweep = 4.71;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 10;
    final rect = Rect.fromCircle(center: c, radius: r);

    canvas.drawArc(rect, _start, _sweep, false, Paint()
      ..color = barColor.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke ..strokeWidth = 10 ..strokeCap = StrokeCap.round);

    if (progress > 0) {
      canvas.drawArc(rect, _start, _sweep * progress / 100, false, Paint()
        ..color = barColor
        ..style = PaintingStyle.stroke ..strokeWidth = 10 ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_GaugePainter o) => o.progress != progress;
}

// ─────────────────────── Alert Banner ───────────────────────

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.danger,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: AppColors.danger.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
          child: const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Profile Alert', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 4),
          Text(message, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4)),
        ])),
      ]),
    );
  }
}

// ─────────────────────── Sustainability Card ───────────────────────

class _SustainabilityCard extends StatelessWidget {
  const _SustainabilityCard({this.ecoScore, this.nutriScore});
  final String? ecoScore;
  final String? nutriScore;

  Color _getScoreColor(String grade) {
    switch (grade.toLowerCase()) {
      case 'a': return const Color(0xFF1B5E20);
      case 'b': return const Color(0xFF689F38);
      case 'c': return const Color(0xFFFBC02D);
      case 'd': return const Color(0xFFF57C00);
      case 'e': return const Color(0xFFD32F2F);
      default: return Colors.grey;
    }
  }

  Widget _buildBadge(String title, String grade, IconData icon) {
    final color = _getScoreColor(grade);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withValues(alpha: 0.3))),
        child: Row(children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
            child: Center(child: Text(grade.toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 16))),
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 11, color: AppColors.inkMid)),
            Text('Grade', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color)),
          ])),
          Icon(icon, size: 16, color: color.withValues(alpha: 0.5)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (ecoScore != null && ecoScore != 'unknown')
          _buildBadge('Eco-Score', ecoScore!, Icons.eco_rounded),
        if (ecoScore != null && ecoScore != 'unknown' && nutriScore != null && nutriScore != 'unknown')
          const SizedBox(width: 12),
        if (nutriScore != null && nutriScore != 'unknown')
          _buildBadge('Nutri-Score', nutriScore!, Icons.monitor_heart_rounded),
      ],
    );
  }
}

// ─────────────────────── Nutrition card with progress bars ───────────────────────

class _NutritionCard extends StatelessWidget {
  const _NutritionCard({required this.product});
  final ProductInfo product;

  @override
  Widget build(BuildContext context) {
    return _BaseCard(
      icon: Icons.bar_chart_rounded,
      iconColor: const Color(0xFF2E7D32),
      iconBg: const Color(0xFFE8F5E9),
      title: 'Nutrition  ·  per 100g',
      child: Column(
        children: [
          _NutriBar(label: 'Calories', value: product.caloriesKcal, unit: 'kcal', rdi: 2000,
              icon: Icons.local_fire_department_rounded, color: const Color(0xFFE64A19), isPositive: false),
          _NutriBar(label: 'Protein',  value: product.proteinG,     unit: 'g',    rdi: 50,
              icon: Icons.fitness_center_rounded,        color: const Color(0xFF1565C0), isPositive: true),
          _NutriBar(label: 'Sugar',    value: product.sugarG,       unit: 'g',    rdi: 50,
              icon: Icons.bubble_chart_rounded,          color: const Color(0xFFF9A825), isPositive: false),
          _NutriBar(label: 'Fat',      value: product.fatG,         unit: 'g',    rdi: 70,
              icon: Icons.water_drop_rounded,            color: const Color(0xFF6A1B9A), isPositive: false),
          _NutriBar(label: 'Salt',     value: product.saltG,        unit: 'g',    rdi: 6,
              icon: Icons.grain_rounded,                 color: const Color(0xFF00838F), isPositive: false),
        ],
      ),
    );
  }
}

class _NutriBar extends StatelessWidget {
  const _NutriBar({required this.label, required this.value, required this.unit, required this.rdi,
      required this.icon, required this.color, required this.isPositive});
  final String label, unit;
  final double? value;
  final double rdi;
  final IconData icon;
  final Color color;
  final bool isPositive;

  @override
  Widget build(BuildContext context) {
    final pct = value == null ? 0.0 : (value! / rdi).clamp(0.0, 1.0);
    final pctInt = (pct * 100).round();
    final valStr = value == null ? '—' : value!.toStringAsFixed(unit == 'kcal' ? 0 : 1);

    final Color barColor;
    if (value == null) {
      barColor = Colors.grey.shade300;
    } else if (isPositive) {
      barColor = pct >= 0.4 ? const Color(0xFF2E7D32) : pct >= 0.2 ? const Color(0xFFF9A825) : const Color(0xFFBDBDBD);
    } else {
      barColor = pct >= 0.75 ? const Color(0xFFC62828) : pct >= 0.45 ? const Color(0xFFF9A825) : const Color(0xFF2E7D32);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(width: 34, height: 34,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 17)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  Row(children: [
                    Text('$valStr $unit', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: value == null ? Colors.grey.shade400 : barColor)),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(color: barColor.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(5)),
                      child: Text(value == null ? '—' : '$pctInt%  RDI', style: TextStyle(color: barColor, fontSize: 9.5, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ],
              ),
              const SizedBox(height: 5),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: pct),
                duration: const Duration(milliseconds: 1000),
                curve: Curves.easeOutCubic,
                builder: (ctx, v, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: 8,
                    backgroundColor: Colors.grey.shade200,
                    valueColor: AlwaysStoppedAnimation(barColor),
                  ),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────── Allergen card ───────────────────────

class _AllergenCard extends StatelessWidget {
  const _AllergenCard({required this.allergens});
  final List<String> allergens;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.red.shade200, width: 1.5),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 40, height: 40,
          decoration: BoxDecoration(color: Colors.red.shade100, shape: BoxShape.circle),
          child: Icon(Icons.warning_amber_rounded, color: Colors.red.shade700, size: 22)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Contains Allergens', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: Colors.red.shade800)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6,
            children: allergens.map((a) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.red.shade200)),
              child: Text(a.replaceAll('-', ' '), style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600, fontSize: 12)),
            )).toList()),
        ])),
      ]),
    );
  }
}

// ─────────────────────── Expandable card ───────────────────────

class _ExpandableCard extends StatefulWidget {
  const _ExpandableCard({required this.icon, required this.iconColor, required this.iconBg, required this.title, required this.child});
  final IconData icon;
  final Color iconColor, iconBg;
  final String title;
  final Widget child;

  @override
  State<_ExpandableCard> createState() => _ExpandableCardState();
}

class _ExpandableCardState extends State<_ExpandableCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.grey.shade100)),
      child: Column(children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(children: [
              Container(width: 36, height: 36,
                decoration: BoxDecoration(color: widget.iconBg, borderRadius: BorderRadius.circular(10)),
                child: Icon(widget.icon, color: widget.iconColor, size: 18)),
              const SizedBox(width: 12),
              Expanded(child: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
              AnimatedRotation(
                turns: _expanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                child: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade400),
              ),
            ]),
          ),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox.shrink(),
          secondChild: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: widget.child,
          ),
          crossFadeState: _expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 250),
        ),
      ]),
    );
  }
}

// ─────────────────────── Base card ───────────────────────

class _BaseCard extends StatelessWidget {
  const _BaseCard({required this.icon, required this.iconColor, required this.iconBg, required this.title, required this.child});
  final IconData icon;
  final Color iconColor, iconBg;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 36, height: 36, decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: iconColor, size: 18)),
          const SizedBox(width: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.ink)),
        ]),
        const SizedBox(height: 14),
        child,
      ]),
    );
  }
}

// ─────────────────────── Scoring card ───────────────────────

class _ScoringCard extends StatelessWidget {
  const _ScoringCard({required this.score, required this.geminiInsights, required this.geminiLoading});
  final HealthScoreResult score;
  final GeminiInsights? geminiInsights;
  final bool geminiLoading;

  @override
  Widget build(BuildContext context) {
    if (geminiLoading && GeminiService.instance.isReady) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.grey.shade100)),
        child: const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }
    
    final reasons = geminiInsights?.reasons ?? score.reasons;
    final suggestions = geminiInsights?.suggestions ?? score.suggestions;

    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.grey.shade100)),
      child: Column(children: [
        // Why this score
        Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: Row(children: [
          Container(width: 36, height: 36, decoration: BoxDecoration(color: const Color(0xFFF3E5F5), borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.analytics_outlined, color: Color(0xFF6A1B9A), size: 18)),
          const SizedBox(width: 10),
          const Text('Why this score?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        ])),
        const SizedBox(height: 12),
        if (reasons.isEmpty)
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text('Not enough nutrition data — score is a best-effort estimate.', style: TextStyle(color: Colors.grey.shade500, fontSize: 13)))
        else
          ...reasons.map((r) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.brightness_1, size: 8, color: Color(0xFF2E7D32)),
              const SizedBox(width: 8),
              Expanded(child: Text(r, style: const TextStyle(fontSize: 13, height: 1.45))),
            ]),
          )),
        // Suggestions
        if (suggestions.isNotEmpty) ...[
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFF1F8E9), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.lightbulb_rounded, size: 16, color: Color(0xFF558B2F)),
                const SizedBox(width: 6),
                const Text('AI Suggestions', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF33691E))),
              ]),
              const SizedBox(height: 8),
              ...suggestions.take(3).map((s) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.arrow_right_rounded, size: 18, color: Color(0xFF558B2F)),
                  Expanded(child: Text(s, style: const TextStyle(fontSize: 12.5, color: Color(0xFF2E4C1A), height: 1.4))),
                ]),
              )),
            ]),
          ),
        ],
        // Burn it off widget
        if (geminiInsights?.exerciseEquivalent.isNotEmpty == true) ...[
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(Icons.local_fire_department_rounded, size: 20, color: Color(0xFFE65100)),
              const SizedBox(width: 10),
              Expanded(child: Text('Burn 100g: ${geminiInsights!.exerciseEquivalent}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFFE65100)))),
            ]),
          ),
        ],
        const SizedBox(height: 16),
      ]),
    );
  }
}

// ─────────────────────── Action button ───────────────────────

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.onTap, required this.isPrimary, this.accent});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isPrimary;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isPrimary ? AppColors.primary : AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      elevation: 0,
      shape: isPrimary ? null : RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: AppColors.border)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 18, color: isPrimary ? Colors.white : (accent ?? AppColors.primary)),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14,
                color: isPrimary ? Colors.white : (accent ?? AppColors.ink))),
          ]),
        ),
      ),
    );
  }
}

// ─────────────────────── Error state ───────────────────────

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.barcode, required this.error, required this.onRetry});
  final String barcode;
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isNotFound = error.toString().toLowerCase().contains('no product');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 88, height: 88,
            decoration: BoxDecoration(color: const Color(0xFFFEF2F2), shape: BoxShape.circle),
            child: const Icon(Icons.search_off_rounded, size: 44, color: AppColors.danger),
          ),
          const SizedBox(height: 20),
          Text(
            isNotFound ? 'Product Not Found' : 'Something went wrong',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: AppColors.ink),
          ),
          const SizedBox(height: 8),
          Text(
            'Barcode: $barcode',
            style: const TextStyle(color: AppColors.inkMid, fontSize: 13, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 20),
          // Explanation card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFED7AA)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFFB45309)),
                  SizedBox(width: 6),
                  Text('Why did this happen?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF92400E))),
                ]),
                const SizedBox(height: 10),
                _Reason(text: 'This product may not be listed in OpenFoodFacts yet.'),
                _Reason(text: 'Indian regional products are sometimes missing from the global database.'),
                _Reason(text: 'Try scanning clearly — avoid glare or a blurry angle.'),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Contribute CTA
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(children: [
              Icon(Icons.volunteer_activism_rounded, size: 18, color: AppColors.primaryDark),
              SizedBox(width: 10),
              Expanded(child: Text(
                'You can add this product to OpenFoodFacts.org to help others!',
                style: TextStyle(fontSize: 12.5, color: AppColors.primaryDark, height: 1.4, fontWeight: FontWeight.w500),
              )),
            ]),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.camera_alt_rounded, size: 18),
            label: const Text('Scan another product'),
          ),
        ]),
      ),
    );
  }
}

class _Reason extends StatelessWidget {
  const _Reason({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(padding: EdgeInsets.only(top: 4), child: Icon(Icons.circle, size: 5, color: Color(0xFFB45309))),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, color: Color(0xFF92400E), height: 1.4))),
    ]),
  );
}
