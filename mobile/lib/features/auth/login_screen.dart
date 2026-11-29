import 'package:material_ui/material_ui.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';

class _DemoAccount {
  final String label;
  final String subtitle;
  final String email;
  final IconData icon;

  const _DemoAccount({
    required this.label,
    required this.subtitle,
    required this.email,
    required this.icon,
  });
}

class LoginScreen extends StatefulWidget {
  final ApiClient api;
  const LoginScreen({super.key, required this.api});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _demos = [
    _DemoAccount(
      label: 'Student',
      subtitle: 'Sahil Ghadi',
      email: 'sahil@acadtrack.test',
      icon: Icons.school_rounded,
    ),
    _DemoAccount(
      label: 'Faculty',
      subtitle: 'Dr. Meera (DBMS)',
      email: 'faculty1@acadtrack.test',
      icon: Icons.co_present_rounded,
    ),
    _DemoAccount(
      label: 'HOD',
      subtitle: 'Computer Eng.',
      email: 'hod.co@acadtrack.test',
      icon: Icons.calendar_month_rounded,
    ),
    _DemoAccount(
      label: 'Admin',
      subtitle: 'College Admin',
      email: 'admin@acadtrack.test',
      icon: Icons.admin_panel_settings_rounded,
    ),
  ];

  final _emailCtrl = TextEditingController(text: 'sahil@acadtrack.test');
  final _passCtrl = TextEditingController(text: 'Password@123');
  int _selectedDemo = 0;
  bool _obscure = true;
  bool _loading = false;
  bool? _apiHealthy;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkHealth();
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkHealth() async {
    final ok = await widget.api.checkHealth();
    if (mounted) setState(() => _apiHealthy = ok);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.api.login(_emailCtrl.text, _passCtrl.text);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _selectDemo(int idx) {
    setState(() {
      _selectedDemo = idx;
      _emailCtrl.text = _demos[idx].email;
      _passCtrl.text = 'Password@123';
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AcadColors.canvasLight,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top bar with AT badge + live API status + server config gear
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: AcadColors.obsidian,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'AT',
                      style: TextStyle(
                        color: AcadColors.lime,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'AcadTrack',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                        ),
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _apiHealthy == null
                                    ? AcadColors.inkSubtle
                                    : (_apiHealthy!
                                        ? AcadColors.dotTeal
                                        : AcadColors.dotRed),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                _apiHealthy == null
                                    ? 'Checking API...'
                                    : (_apiHealthy!
                                        ? 'API Connected'
                                        : 'API Offline (${widget.api.baseUrl})'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AcadColors.inkMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  CircleIconBtn(
                    icon: Icons.dns_outlined,
                    onTap: () async {
                      await showServerConfigDialog(
                        context,
                        currentUrl: widget.api.baseUrl,
                        onSave: (url) async {
                          await widget.api.setBaseUrl(url);
                          _checkHealth();
                        },
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Signature Lime-Glow Hero Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AcadColors.limeHeroStart,
                      AcadColors.limeHeroMid,
                      AcadColors.limeHeroEnd,
                    ],
                  ),
                  border: Border.all(color: const Color(0xFFD8EBA0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(
                        color: AcadColors.obsidian,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified_user_rounded,
                              size: 13, color: AcadColors.lime),
                          SizedBox(width: 5),
                          Text(
                            'University Academic Portal',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Attendance,\nMarks & Eligibility.',
                      style: AcadTheme.displayNum(context, size: 32)
                          .copyWith(height: 1.08, letterSpacing: -1.0),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Sign in to track locked lecture logs, internal test scores, and live 75% exam clearance.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: AcadColors.inkMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // Quick Demo Role Switcher
              const Text(
                'QUICK ROLE FILL',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: AcadColors.inkMuted,
                ),
              ),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _demos.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.45,
                ),
                itemBuilder: (context, i) {
                  final d = _demos[i];
                  final active = i == _selectedDemo;
                  return GestureDetector(
                    onTap: () => _selectDemo(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: active ? AcadColors.obsidian : AcadColors.cardLight,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: active
                              ? AcadColors.obsidian
                              : AcadColors.borderLight,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: active
                                  ? AcadColors.lime
                                  : AcadColors.cardSoft,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              d.icon,
                              size: 16,
                              color: AcadColors.obsidian,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  d.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: active
                                        ? Colors.white
                                        : AcadColors.inkPrimary,
                                  ),
                                ),
                                Text(
                                  d.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: active
                                        ? AcadColors.darkTextMuted
                                        : AcadColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),

              // Email & Password Inputs
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'University Email',
                  prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passCtrl,
                obscureText: _obscure,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AcadColors.dangerBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                        color: AcadColors.dotRed.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          color: AcadColors.dangerText, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AcadColors.dangerText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 18),

              // Obsidian Pill Sign-In CTA matching reference bottom CTA
              GestureDetector(
                onTap: _loading ? null : _submit,
                child: Container(
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AcadColors.obsidian,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: AcadColors.lime,
                          shape: BoxShape.circle,
                        ),
                        child: _loading
                            ? const Padding(
                                padding: EdgeInsets.all(10),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: AcadColors.obsidian,
                                ),
                              )
                            : const Icon(
                                Icons.arrow_forward_rounded,
                                color: AcadColors.obsidian,
                              ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          _loading ? 'Signing in...' : 'Sign In to AcadTrack',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(right: 12),
                        child: Text(
                          'JWT Auth',
                          style: TextStyle(
                            fontSize: 12,
                            color: AcadColors.darkTextMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
