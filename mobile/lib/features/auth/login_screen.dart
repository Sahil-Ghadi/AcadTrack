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
                  Expanded(
                    child: Text(
                      'AcadTrack',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: AcadColors.textPrimary(context),
                      ),
                    ),
                  ),
                  const DarkModeToggleBtn(size: 48),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'Server settings',
                    child: CircleIconBtn(
                      icon: Icons.dns_outlined,
                      size: 48,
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
                  ),
                ],
              ),

              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: FadeSlideIn(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ExcludeSemantics(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: Image.asset(
                                'assets/campus-hero.jpg',
                                height: 132,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                color: Colors.black.withValues(
                                  alpha: isDark ? .25 : .06,
                                ),
                                colorBlendMode: BlendMode.darken,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Sign in',
                                style: AcadTheme.displayNum(
                                  context,
                                  size: 36,
                                ).copyWith(letterSpacing: -1.1),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AcadColors.card(context),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: AcadColors.border(context),
                                  ),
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
                                      switch (_apiHealthy) {
                                        true => 'Online',
                                        false => 'Offline',
                                        null => 'Checking',
                                      },
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: AcadColors.textMuted(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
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

                          _LoginRolePicker(
                            labels: [for (final demo in _demos) demo.label],
                            selected: _selectedDemo,
                            onSelected: _selectDemo,
                          ),
                          const SizedBox(height: 18),

                          TextField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Email address',
                              prefixIcon: Icon(
                                Icons.mail_outline_rounded,
                                size: 19,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _passCtrl,
                            obscureText: _obscure,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                                size: 19,
                              ),
                              suffixIcon: IconButton(
                                tooltip: _obscure
                                    ? 'Show password'
                                    : 'Hide password',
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

                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                              onPressed: _loading ? null : _submit,
                              icon: _loading
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.arrow_forward_rounded),
                              label: Text(
                                _loading
                                    ? 'Signing in…'
                                    : 'Sign In to AcadTrack',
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

class _LoginRolePicker extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  const _LoginRolePicker({
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: AcadColors.cardMuted(context),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final (index, label) in labels.indexed)
              Expanded(
                child: Semantics(
                  selected: index == selected,
                  button: true,
                  child: InkWell(
                    onTap: () => onSelected(index),
                    borderRadius: BorderRadius.circular(10),
                    child: Ink(
                      decoration: BoxDecoration(
                        color: index == selected ? colors.primary : null,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 8,
                        ),
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: index == selected
                                    ? colors.onPrimary
                                    : AcadColors.textMuted(context),
                              ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
