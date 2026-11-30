import 'package:material_ui/material_ui.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';

class _DemoAccount {
  final String label;
  final String email;
  final String password;

  const _DemoAccount({
    required this.label,
    required this.email,
    required this.password,
  });
}

/// Minimalistic first screen with clean spacing, compact role pills, and smooth entrance.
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
      email: '24b.co.049@acadtrack.test',
      password: 'Acad@24B-CO-049',
    ),
    _DemoAccount(
      label: 'Faculty',
      email: 'manisha.gaonkar@acadtrack.test',
      password: 'Staff@EMP-CO-001',
    ),
    _DemoAccount(
      label: 'HOD',
      email: 'hod.co@acadtrack.test',
      password: 'Password@123',
    ),
    _DemoAccount(
      label: 'Admin',
      email: 'admin@acadtrack.test',
      password: 'Password@123',
    ),
  ];

  final _emailCtrl = TextEditingController(text: _demos[0].email);
  final _passCtrl = TextEditingController(text: _demos[0].password);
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
      _passCtrl.text = _demos[idx].password;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AcadColors.isDark(context);
    return Scaffold(
      backgroundColor: AcadColors.bg(context),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Minimal Top Bar
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isDark ? AcadColors.lime : AcadColors.obsidian,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'AT',
                      style: TextStyle(
                        color: isDark ? AcadColors.obsidian : AcadColors.lime,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'AcadTrack',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: AcadColors.textPrimary(context),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AcadColors.card(context),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AcadColors.border(context)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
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
                        const SizedBox(width: 6),
                        Text(
                          _apiHealthy == true ? 'Online' : 'Server',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AcadColors.textMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const DarkModeToggleBtn(size: 38),
                  const SizedBox(width: 8),
                  CircleIconBtn(
                    icon: Icons.dns_outlined,
                    size: 38,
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

              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: FadeSlideIn(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sign in',
                            style: AcadTheme.displayNum(context, size: 36)
                                .copyWith(letterSpacing: -1.1),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Attendance, internal marks & eligibility.',
                            style: TextStyle(
                              fontSize: 14,
                              color: AcadColors.textMuted(context),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 26),

                          // Compact single-row role selector pill
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AcadColors.card(context),
                              borderRadius: BorderRadius.circular(999),
                              border:
                                  Border.all(color: AcadColors.border(context)),
                            ),
                            child: Row(
                              children: List.generate(_demos.length, (i) {
                                final active = i == _selectedDemo;
                                return Expanded(
                                  child: GestureDetector(
                                    onTap: () => _selectDemo(i),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 200),
                                      curve: Curves.easeOutCubic,
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 9),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? (isDark
                                                ? AcadColors.lime
                                                : AcadColors.obsidian)
                                            : Colors.transparent,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        _demos[i].label,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: active
                                              ? (isDark
                                                  ? AcadColors.obsidian
                                                  : AcadColors.lime)
                                              : AcadColors.textMuted(context),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                          const SizedBox(height: 18),

                          TextField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              hintText: 'Email address',
                              prefixIcon:
                                  Icon(Icons.mail_outline_rounded, size: 19),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _passCtrl,
                            obscureText: _obscure,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              hintText: 'Password',
                              prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                  size: 19),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 19,
                                ),
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                              ),
                            ),
                          ),

                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AcadColors.dangerBg,
                                borderRadius: BorderRadius.circular(16),
                              ),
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

                          const SizedBox(height: 22),

                          GestureDetector(
                            onTap: _loading ? null : _submit,
                            child: Container(
                              height: 54,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: AcadColors.obsidian,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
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
                                            size: 20,
                                            color: AcadColors.obsidian,
                                          ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      _loading
                                          ? 'Signing in...'
                                          : 'Sign In to AcadTrack',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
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
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
