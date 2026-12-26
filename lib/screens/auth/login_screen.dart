import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../providers/locale_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../admin/admin_login_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final success = await authProvider.signIn(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    if (success && mounted) {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
    } else if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authProvider.errorMessage ?? 'Login failed'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _showForgotPasswordDialog(bool isAmharic) async {
    final resetEmailController = TextEditingController(text: _emailController.text);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAmharic ? 'የይለፍ ቃል ዳግም አስጀምር' : 'Reset Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isAmharic
                  ? 'የይለፍ ቃል መቀየሪያ ሊንክ ለማግኘት ኢሜልዎን ያስገቡ፦'
                  : 'Enter your email address to receive a password reset link:',
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: resetEmailController,
              label: isAmharic ? 'ኢሜል' : 'Email Address',
              prefixIcon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isAmharic ? 'ሰርዝ' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final email = resetEmailController.text.trim();
              if (email.isEmpty || !email.contains('@')) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isAmharic ? 'እባክዎ ትክክለኛ ኢሜል ያስገቡ' : 'Please enter a valid email',
                    ),
                  ),
                );
                return;
              }
              Navigator.pop(ctx);
              final auth = Provider.of<AuthProvider>(context, listen: false);
              final sent = await auth.sendPasswordReset(email);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(sent
                        ? (isAmharic
                            ? 'የይለፍ ቃል መቀየሪያ ኢሜል ተልኳል! ኢንቦክስዎን ያረጋግጡ።'
                            : 'Password reset email sent! Check your inbox.')
                        : (auth.errorMessage ?? 'Failed to send reset email')),
                    backgroundColor: sent ? Colors.green : Colors.redAccent,
                  ),
                );
              }
            },
            child: Text(isAmharic ? 'ሊንክ ላክ' : 'Send Link'),
          ),
        ],
      ),
    );
    resetEmailController.dispose();
  }

  Widget _buildTrustPill(String label, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.08)
            : AppConstants.primaryColor.withOpacity(0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? Colors.white.withOpacity(0.14)
              : AppConstants.primaryColor.withOpacity(0.15),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.white.withOpacity(0.9) : AppConstants.primaryColor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final locale = Provider.of<LocaleProvider>(context);
    final isAmharic = locale.isAmharic;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = theme.cardTheme.color ??
        (isDark ? const Color(0xFF1E293B) : Colors.white);
    final canGoBack = Navigator.canPop(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top utility bar: Back / Browse + Language switch
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (canGoBack)
                          TextButton.icon(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back_rounded, size: 18),
                            label: Text(
                              isAmharic ? 'ገበያውን ይቀጥሉ' : 'Browse Shop',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          )
                        else
                          const SizedBox.shrink(),
                        OutlinedButton.icon(
                          onPressed: locale.toggleLanguage,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            minimumSize: Size.zero,
                            side: BorderSide(
                              color: isDark
                                  ? Colors.white.withOpacity(0.2)
                                  : AppConstants.primaryColor.withOpacity(0.25),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          icon: Text(
                            isAmharic ? '🇺🇸' : '🇪🇹',
                            style: const TextStyle(fontSize: 13),
                          ),
                          label: Text(
                            isAmharic ? 'English' : 'አማርኛ',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : AppConstants.primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Brand Illustrated Hero Banner + Floating Custom Emblem
                    Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.bottomCenter,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: 28),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: AppConstants.secondaryColor.withOpacity(0.45),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppConstants.primaryColor.withOpacity(isDark ? 0.35 : 0.22),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: AspectRatio(
                            aspectRatio: 16 / 9,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.asset(
                                  'assets/images/ethioconnect_hero.jpg',
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => Container(
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                    ),
                                  ),
                                ),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Colors.black.withOpacity(0.32),
                                      ],
                                      stops: const [0.65, 1.0],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppConstants.secondaryColor,
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.asset(
                            'assets/images/ethioconnect_logo.jpg',
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Container(
                              color: AppConstants.primaryColor,
                              child: const Icon(
                                Icons.storefront_rounded,
                                size: 30,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Text(
                      isAmharic
                          ? 'እንኳን ወደ ${AppConstants.appName} በደህና መጡ'
                          : 'Welcome to ${AppConstants.appName}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                        color: isDark ? Colors.white : AppConstants.primaryColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isAmharic
                          ? 'የኢትዮጵያ የማህበረሰብ ገበያ ለሁሉም 🇪🇹'
                          : AppConstants.appTagline,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppConstants.secondaryColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isAmharic
                          ? 'ከተረጋገጡ ሻጮች ጋር በቀጥታ ይደራደሩና በደህንነት ይገበያዩ'
                          : 'Buy, sell reels & bargain safely with verified sellers across Ethiopia',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark ? Colors.white70 : Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Customer Trust Highlights
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _buildTrustPill(
                          isAmharic ? '🛡️ የተረጋገጡ ሻጮች' : '🛡️ Verified Sellers',
                          isDark,
                        ),
                        _buildTrustPill(
                          isAmharic ? '🤝 ቀጥታ ድርድር' : '🤝 Live Bargain',
                          isDark,
                        ),
                        _buildTrustPill('💳 Telebirr / CBE', isDark),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // Elevated Login Card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withOpacity(0.1)
                              : Colors.grey.shade200,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CustomTextField(
                            controller: _emailController,
                            label: isAmharic ? 'ኢሜል አድራሻ' : 'Email Address',
                            hint: 'you@email.com (Gmail, Yahoo, etc.)',
                            prefixIcon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return isAmharic ? 'ኢሜል ያስፈልጋል' : 'Email is required';
                              }
                              if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,}$')
                                  .hasMatch(val.trim())) {
                                return isAmharic
                                    ? 'ትክክለኛ ኢሜል ያስገቡ'
                                    : 'Enter a valid email address';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          CustomTextField(
                            controller: _passwordController,
                            label: isAmharic ? 'የይለፍ ቃል' : 'Password',
                            hint: '••••••••',
                            prefixIcon: Icons.lock_outline_rounded,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submitLogin(),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                            validator: (val) {
                              if (val == null || val.isEmpty) {
                                return isAmharic ? 'የይለፍ ቃል ያስፈልጋል' : 'Password is required';
                              }
                              if (val.length < 6) {
                                return isAmharic
                                    ? 'የይለፍ ቃል ቢያንስ 6 ፊደላት መሆን አለበት'
                                    : 'Password must be at least 6 characters';
                              }
                              return null;
                            },
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => _showForgotPasswordDialog(isAmharic),
                              child: Text(
                                isAmharic ? 'የይለፍ ቃል ረሱ?' : 'Forgot Password?',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          CustomButton(
                            text: isAmharic ? 'ይግቡ' : 'Sign In',
                            loadingText: isAmharic ? 'በመግባት ላይ...' : 'Signing in...',
                            icon: Icons.login_rounded,
                            isLoading: auth.isLoading,
                            onPressed: _submitLogin,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Prominent Customer Registration CTA
                    Text(
                      isAmharic
                          ? 'ለ${AppConstants.appName} አዲስ ነዎት?'
                          : 'New to ${AppConstants.appName}?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark ? Colors.white70 : Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 8),
                    CustomButton(
                      text: isAmharic ? 'ነጻ መለያ ይፍጠሩ' : 'Create Free Account',
                      icon: Icons.person_add_alt_1_rounded,
                      isOutlined: true,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const RegisterScreen(),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 20),

                    // Subtle Admin Portal Entry
                    Center(
                      child: TextButton.icon(
                        icon: const Icon(
                          Icons.shield_outlined,
                          size: 16,
                          color: Color(0xFFD97706),
                        ),
                        label: Text(
                          isAmharic ? 'የአስተዳዳሪ መግቢያ' : 'Admin Portal',
                          style: const TextStyle(
                            color: Color(0xFFD97706),
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const AdminLoginScreen(),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
