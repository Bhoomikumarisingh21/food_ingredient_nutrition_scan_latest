import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app.dart';
import '../state/session.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  static const route = '/login';
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final _nameCtrl = TextEditingController();
  bool _loading = false;
  late final AnimationController _slideCtrl;
  late final Animation<Offset> _slideAnim;
  late final Animation<double> _fadeAnim;

  final List<String> _availableConditions = [
    'Vegan', 'Vegetarian', 'Gluten-Free', 'Dairy-Free', 'Keto', 'Diabetic', 'Nut Allergy'
  ];
  final Set<String> _selectedConditions = {};

  String _selectedLanguage = 'en-US';
  final Map<String, String> _availableLanguages = {
    'en-US': 'English',
    'hi-IN': 'Hindi',
    'es-ES': 'Spanish',
    'fr-FR': 'French',
  };

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));
    _slideCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero)
        .animate(CurvedAnimation(parent: _slideCtrl, curve: Curves.easeOutCubic));
    _fadeAnim = Tween<double>(begin: 0, end: 1)
        .animate(CurvedAnimation(parent: _slideCtrl, curve: const Interval(0, 0.7)));
    if (Session.instance.displayName != null) _nameCtrl.text = Session.instance.displayName!;
    _selectedConditions.addAll(Session.instance.healthConditions);
    _selectedLanguage = Session.instance.ttsLanguage;
    Future.delayed(const Duration(milliseconds: 100), () => _slideCtrl.forward());
  }

  @override
  void dispose() { _nameCtrl.dispose(); _slideCtrl.dispose(); super.dispose(); }

  Future<void> _continue() async {
    setState(() => _loading = true);
    Session.instance.displayName = _nameCtrl.text.trim().isEmpty ? null : _nameCtrl.text.trim();
    Session.instance.healthConditions = _selectedConditions.toList();
    Session.instance.ttsLanguage = _selectedLanguage;
    await Session.instance.save();
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(HomeScreen.route);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // ── Hero header ──
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(28, 80, 28, 44),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF065F46), Color(0xFF059669)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 56, height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                  ),
                  child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 28),
                ),
                const SizedBox(height: 24),
                const Text('Welcome to\nNutriScan', style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, height: 1.15, letterSpacing: -1)),
                const SizedBox(height: 10),
                Text('Know exactly what\'s in your food.',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 15, fontWeight: FontWeight.w500)),
              ],
            ),
          ),

          // ── Form card ──
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
              child: FadeTransition(
                opacity: _fadeAnim,
                child: SlideTransition(
                  position: _slideAnim,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Let\'s personalise', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink, letterSpacing: -0.5)),
                      const SizedBox(height: 6),
                      const Text('Enter your name for a tailored experience.\nYou can skip this step.', style: TextStyle(color: AppColors.inkMid, fontSize: 14, height: 1.55)),
                      const SizedBox(height: 28),
                      TextField(
                        controller: _nameCtrl,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _continue(),
                        textCapitalization: TextCapitalization.words,
                        style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink),
                        decoration: const InputDecoration(
                          labelText: 'Your name',
                          hintText: 'e.g. Abhinav',
                          prefixIcon: Icon(Icons.person_outline_rounded, size: 20, color: AppColors.primary),
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text('Dietary Profile & Allergies', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8, runSpacing: 8,
                        children: _availableConditions.map((c) {
                          final selected = _selectedConditions.contains(c);
                          return FilterChip(
                            label: Text(c),
                            selected: selected,
                            onSelected: (val) {
                              setState(() {
                                if (val) {
                                  _selectedConditions.add(c);
                                } else {
                                  _selectedConditions.remove(c);
                                }
                              });
                            },
                            selectedColor: AppColors.primaryLight,
                            checkmarkColor: AppColors.primaryDark,
                            labelStyle: TextStyle(
                              color: selected ? AppColors.primaryDark : AppColors.inkMid,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 24),
                      const Text('AI Voice Language', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 8),
                      const Text('Select the language you want the AI Dietitian to speak and write in.', style: TextStyle(color: AppColors.inkMid, fontSize: 13, height: 1.4)),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedLanguage,
                            isExpanded: true,
                            dropdownColor: Colors.white,
                            style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600, fontSize: 15, fontFamily: 'Inter'),
                            icon: const Icon(Icons.language_rounded, color: AppColors.primary),
                            items: _availableLanguages.entries.map((e) {
                              return DropdownMenuItem(value: e.key, child: Text(e.value));
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _selectedLanguage = val);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton(
                          onPressed: _loading ? null : _continue,
                          child: _loading
                              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                              : const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Text('Get Started'),
                                  SizedBox(width: 8),
                                  Icon(Icons.arrow_forward_rounded, size: 18),
                                ]),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Trust badges
                      Row(
                        children: [
                          _Badge(icon: Icons.lock_outline_rounded, label: 'Private'),
                          const SizedBox(width: 12),
                          _Badge(icon: Icons.wifi_off_rounded, label: 'Works offline'),
                          const SizedBox(width: 12),
                          _Badge(icon: Icons.verified_rounded, label: 'Free'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.primaryLight,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 13, color: AppColors.primaryDark),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.primaryDark)),
    ]),
  );
}
