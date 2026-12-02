import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_constants.dart';
import '../providers/auth_provider.dart';
import '../screens/auth/login_screen.dart';
import 'app_drawer.dart';

/// Theme-aware fallback screen shown when a user opens a protected view
/// without an active user profile (e.g., Demo Mode or temporary profile sync failure).
class AuthRequiredView extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;
  final int? drawerTabIndex;

  const AuthRequiredView({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.lock_outline_rounded,
    this.drawerTabIndex,
  });

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final hasFirebaseSession = auth.firebaseUser != null;

    return Scaffold(
      drawer: drawerTabIndex != null
          ? AppDrawer(currentTabIndex: drawerTabIndex!)
          : null,
      appBar: AppBar(
        leading: drawerTabIndex != null
            ? Builder(
                builder: (ctx) => IconButton(
                  icon: const Icon(Icons.menu_rounded, color: AppConstants.primaryColor),
                  tooltip: 'Menu Bar',
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                ),
              )
            : null,
        title: Text(title),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppConstants.primaryColor.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 52,
                    color: AppConstants.primaryColor,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  hasFirebaseSession ? 'Syncing Your Account' : message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  hasFirebaseSession
                      ? 'Your session is active, but your profile could not be loaded yet. Tap below to retry.'
                      : 'Sign in or create an EthioConnect account to continue.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[500],
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),
                if (hasFirebaseSession)
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry Loading Profile'),
                      onPressed: auth.isLoading ? null : () => auth.refreshProfile(),
                    ),
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.login_rounded),
                      label: const Text('Sign In / Register'),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
