import 'package:material_ui/material_ui.dart';
import 'core/services/api_client.dart';
import 'core/theme/app_theme.dart';
import 'features/admin/college_admin_shell.dart';
import 'features/admin/dept_admin_shell.dart';
import 'features/auth/login_screen.dart';
import 'features/faculty/faculty_shell.dart';
import 'features/student/student_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AcadTrackApp());
}

class AcadTrackApp extends StatefulWidget {
  final ApiClient? apiClient;
  const AcadTrackApp({super.key, this.apiClient});

  @override
  State<AcadTrackApp> createState() => _AcadTrackAppState();
}

class _AcadTrackAppState extends State<AcadTrackApp> {
  late final ApiClient _api;

  @override
  void initState() {
    super.initState();
    _api = widget.apiClient ?? ApiClient();
    if (!_api.initialized) {
      _api.init();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _api,
      builder: (context, _) {
        return MaterialApp(
          title: 'AcadTrack',
          debugShowCheckedModeBanner: false,
          theme: AcadTheme.lightTheme(),
          home: _buildHome(),
        );
      },
    );
  }

  Widget _buildHome() {
    if (!_api.initialized) {
      return const Scaffold(
        backgroundColor: AcadColors.canvasLight,
        body: Center(
          child: CircularProgressIndicator(color: AcadColors.obsidian),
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
