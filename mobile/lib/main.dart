import 'package:material_ui/material_ui.dart';
import 'core/services/api_client.dart';
import 'core/theme/app_theme.dart';
import 'features/admin/college_admin_shell.dart';
import 'features/admin/dept_admin_shell.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/faculty/faculty_shell.dart';
import 'features/student/student_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AcadTrackApp());
}

class AcadTrackApp extends StatefulWidget {
  final ApiClient? apiClient;
  final bool skipSplash;
  const AcadTrackApp({super.key, this.apiClient, this.skipSplash = false});

  @override
  State<AcadTrackApp> createState() => _AcadTrackAppState();
}

class _AcadTrackAppState extends State<AcadTrackApp> {
  late final ApiClient _api;
  late final AcadThemeController _themeCtrl;
  late bool _showSplash;
  late final ThemeData _lightTheme = AcadTheme.lightTheme();
  late final ThemeData _darkTheme = AcadTheme.darkTheme();

  @override
  void initState() {
    super.initState();
    _showSplash = !widget.skipSplash;
    _api = widget.apiClient ?? ApiClient();
    _themeCtrl = AcadThemeController();
    _themeCtrl.init();
    if (!_api.initialized) {
      _api.init();
    }
  }

  @override
  void dispose() {
    _themeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AcadThemeScope(
      controller: _themeCtrl,
      child: ListenableBuilder(
        listenable: Listenable.merge([_api, _themeCtrl]),
        builder: (context, _) {
          return MaterialApp(
            title: 'AcadTrack',
            debugShowCheckedModeBanner: false,
            theme: _lightTheme,
            darkTheme: _darkTheme,
            themeMode: _themeCtrl.themeMode,
            home: AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: _showSplash
                  ? StartupSplashScreen(
                      key: const ValueKey('splash'),
                      onFinished: () {
                        if (mounted) setState(() => _showSplash = false);
                      },
                    )
                  : KeyedSubtree(
                      key: ValueKey(_api.user?.role ?? 'guest'),
                      child: _buildHome(),
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHome() {
    if (!_api.initialized) {
      return Scaffold(
        backgroundColor: AcadColors.bg(context),
        body: Center(
          child: CircularProgressIndicator(
            color: AcadColors.textPrimary(context),
          ),
        ),
      );
    }

    final user = _api.user;
    if (user == null || !_api.isAuthenticated) {
      return LoginScreen(api: _api);
    }

    switch (user.role) {
      case 'student':
        return StudentShell(api: _api);
      case 'faculty':
        return FacultyShell(api: _api);
      case 'dept_admin':
        return DeptAdminShell(api: _api);
      case 'college_admin':
        return CollegeAdminShell(api: _api);
      default:
        return LoginScreen(api: _api);
    }
  }
}
