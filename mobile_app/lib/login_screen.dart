import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:local_auth/local_auth.dart';

import 'home_page.dart';

// ---- Vigilon brand palette ----
const Color kBackground = Color(0xFF10182B);
const Color kFieldBg = Color(0xFFFFFFFF);
const Color kAmber = Color(0xFFE8A33D);
const Color kAmberLight = Color(0xFFF2B24A);
const Color kMutedGrey = Color(0xFF8A93A6);
const Color kBorderGrey = Color(0xFF2B3550);

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool isSignup = false;
  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _isFaceIdLoading = false;

  final TextEditingController emailController =
      TextEditingController();

  final TextEditingController passwordController =
      TextEditingController();

  final TextEditingController phoneController =
      TextEditingController();

  final TextEditingController nameController =
      TextEditingController();

  // ============================================================
  // NORMAL LOGIN
  // ============================================================

  Future<void> loginUser() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Enter email and password"),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Make sure Firebase authentication succeeded.
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception("Firebase authentication failed");
      }

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const HomePage(),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message = "Login failed";

      if (e.code == 'user-not-found') {
        message = "No account found with this email";
      } else if (e.code == 'wrong-password') {
        message = "Incorrect password";
      } else if (e.code == 'invalid-credential') {
        message = "Invalid email or password";
      } else if (e.code == 'invalid-email') {
        message = "Invalid email address";
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Login failed"),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // SIGN UP
  // ============================================================

  Future<void> registerUser() async {
    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final password = passwordController.text.trim();
    final phone = phoneController.text.trim();

    if (name.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please fill all fields"),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final cred =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      await cred.user!.updateDisplayName(name);

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const HomePage(),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message = "Sign up failed";

      if (e.code == 'email-already-in-use') {
        message = "This email is already registered";
      } else if (e.code == 'weak-password') {
        message = "Password is too weak";
      } else if (e.code == 'invalid-email') {
        message = "Invalid email address";
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Sign up failed"),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // FACE ID
  // ============================================================

  Future<void> _signInWithFaceId() async {
    if (_isFaceIdLoading) return;

    setState(() {
      _isFaceIdLoading = true;
    });

    final LocalAuthentication auth = LocalAuthentication();

    try {
      // --------------------------------------------------------
      // 1. Check Face ID availability
      // --------------------------------------------------------

      final bool canCheckBiometrics =
          await auth.canCheckBiometrics;

      final bool isDeviceSupported =
          await auth.isDeviceSupported();

      if (!canCheckBiometrics && !isDeviceSupported) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Face ID is not available on this device",
            ),
          ),
        );

        return;
      }

      // --------------------------------------------------------
      // 2. Check enrolled biometrics
      // --------------------------------------------------------

      final List<BiometricType> availableBiometrics =
          await auth.getAvailableBiometrics();

      if (availableBiometrics.isEmpty) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Please set up Face ID on your iPhone first",
            ),
          ),
        );

        return;
      }

      // --------------------------------------------------------
      // 3. Authenticate with Face ID
      // --------------------------------------------------------

      final bool authenticated = await auth.authenticate(
        localizedReason: 'Use Face ID to access VIGILON',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );

      if (!authenticated) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Face ID authentication cancelled",
            ),
          ),
        );

        return;
      }

      // --------------------------------------------------------
      // 4. IMPORTANT:
      // Face ID is successful, but Firebase also needs
      // an authenticated user for Firestore access.
      //
      // If a Firebase user already exists, keep that user.
      // Otherwise create an anonymous Firebase user.
      // --------------------------------------------------------

      User? firebaseUser =
          FirebaseAuth.instance.currentUser;

      if (firebaseUser == null) {
        final UserCredential credential =
            await FirebaseAuth.instance.signInAnonymously();

        firebaseUser = credential.user;
      }

      // --------------------------------------------------------
      // 5. Make absolutely sure Firebase authentication exists
      // --------------------------------------------------------

      if (firebaseUser == null) {
        throw Exception(
          "Could not authenticate with Firebase",
        );
      }

      // --------------------------------------------------------
      // 6. Now Firebase Firestore requests are authenticated
      // --------------------------------------------------------

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const HomePage(),
        ),
      );
    } on LocalAuthException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Face ID failed: ${e.code}",
          ),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message =
          "Firebase authentication failed";

      if (e.code == 'operation-not-allowed') {
        message =
            "Anonymous authentication is not enabled in Firebase";
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Face ID authentication failed",
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isFaceIdLoading = false;
        });
      }
    }
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    phoneController.dispose();
    nameController.dispose();

    super.dispose();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: 28,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),

              _buildLogo(),

              const SizedBox(height: 20),

              _buildSystemProtectedBadge(),

              const SizedBox(height: 16),

              Text(
                'VIGILON',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                'SEE IT. STOP IT. BEFORE IT STARTS.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  color: kAmber,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2,
                ),
              ),

              const SizedBox(height: 36),

              // ==================================================
              // SIGN UP FIELDS
              // ==================================================

              AnimatedSize(
                duration: const Duration(
                  milliseconds: 400,
                ),
                curve: Curves.easeInOut,
                alignment: Alignment.topCenter,
                child: isSignup
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildLabel('FULL NAME'),

                          const SizedBox(height: 8),

                          _buildTextField(
                            controller: nameController,
                            hint: 'Your name',
                            icon: Icons.person_outline,
                          ),

                          const SizedBox(height: 20),

                          _buildLabel('PHONE'),

                          const SizedBox(height: 8),

                          _buildTextField(
                            controller: phoneController,
                            hint: '01xxxxxxxxx',
                            icon: Icons.phone_outlined,
                            keyboardType:
                                TextInputType.phone,
                          ),

                          const SizedBox(height: 20),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),

              // ==================================================
              // EMAIL
              // ==================================================

              _buildLabel('EMAIL ADDRESS'),

              const SizedBox(height: 8),

              _buildTextField(
                controller: emailController,
                hint: 'your@email.com',
                icon: Icons.mail_outline,
                keyboardType:
                    TextInputType.emailAddress,
              ),

              const SizedBox(height: 20),

              // ==================================================
              // PASSWORD
              // ==================================================

              _buildLabel('PASSWORD'),

              const SizedBox(height: 8),

              _buildTextField(
                controller: passwordController,
                hint: '••••••••',
                icon: Icons.lock_outline,
                obscureText: _obscurePassword,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: Colors.grey.shade600,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword =
                          !_obscurePassword;
                    });
                  },
                ),
              ),

              // ==================================================
              // FORGOT PASSWORD
              // ==================================================

              if (!isSignup) ...[
                const SizedBox(height: 10),

                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      // Password reset can be added later.
                    },
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 0),
                      tapTargetSize:
                          MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Forgot password?',
                      style: TextStyle(
                        color: kAmber,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 22),

              // ==================================================
              // NORMAL LOGIN BUTTON
              // ==================================================

              _buildPrimaryButton(),

              // ==================================================
              // FACE ID
              // ==================================================

              if (!isSignup) ...[
                const SizedBox(height: 22),

                _buildDivider(),

                const SizedBox(height: 18),

                _buildFaceIdButton(),
              ],

              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // LOGO
  // ============================================================

  Widget _buildLogo() {
    return Center(
      child: Container(
        width: 110,
        height: 110,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: kBackground,
          border: Border.all(
            color: kAmber,
            width: 1.5,
          ),
        ),
        padding: const EdgeInsets.all(20),
        child: Image.asset(
          'assets/vigilon_logo.png',
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  // ============================================================
  // SYSTEM PROTECTED
  // ============================================================

  Widget _buildSystemProtectedBadge() {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _PulsingDot(),

        SizedBox(width: 8),

        Text(
          'SYSTEM PROTECTED',
          style: TextStyle(
            color: kMutedGrey,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // LABEL
  // ============================================================

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: kMutedGrey,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
      ),
    );
  }

  // ============================================================
  // TEXT FIELD
  // ============================================================

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffixIcon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: kFieldBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        style: const TextStyle(
          color: Colors.black87,
          fontSize: 15,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: Colors.grey.shade500,
          ),
          prefixIcon: Icon(
            icon,
            color: Colors.grey.shade600,
            size: 20,
          ),
          suffixIcon: suffixIcon,
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(
            vertical: 16,
            horizontal: 4,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // PRIMARY BUTTON
  // ============================================================

  Widget _buildPrimaryButton() {
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: _isLoading
            ? null
            : (isSignup
                ? registerUser
                : loginUser),
        style: ElevatedButton.styleFrom(
          backgroundColor: kAmberLight,
          foregroundColor: Colors.black,
          disabledBackgroundColor:
              kAmberLight.withOpacity(0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          elevation: 0,
        ),
        child: _isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: Colors.black,
                ),
              )
            : Text(
                isSignup
                    ? 'Create account'
                    : 'Sign in',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }

  // ============================================================
  // DIVIDER
  // ============================================================

  Widget _buildDivider() {
    return Row(
      children: [
        const Expanded(
          child: Divider(
            color: kBorderGrey,
            thickness: 1,
          ),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
          ),
          child: Text(
            'or sign in with',
            style: TextStyle(
              color: kMutedGrey.withOpacity(0.8),
              fontSize: 12.5,
            ),
          ),
        ),

        const Expanded(
          child: Divider(
            color: kBorderGrey,
            thickness: 1,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // FACE ID BUTTON
  // ============================================================

  Widget _buildFaceIdButton() {
    return SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        onPressed:
            _isFaceIdLoading
                ? null
                : _signInWithFaceId,
        style: OutlinedButton.styleFrom(
          side: const BorderSide(
            color: kBorderGrey,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: _isFaceIdLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(
                Icons.face_retouching_natural,
                color: Colors.white,
                size: 20,
              ),
        label: Text(
          _isFaceIdLoading
              ? 'Authenticating...'
              : 'Continue with Face ID',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

// ============================================================
// PULSING DOT
// ============================================================

class _PulsingDot extends StatefulWidget {
  const _PulsingDot();

  @override
  State<_PulsingDot> createState() =>
      _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(
    vsync: this,
    duration: const Duration(
      milliseconds: 1200,
    ),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(
        begin: 0.35,
        end: 1.0,
      ).animate(
        CurvedAnimation(
          parent: _controller,
          curve: Curves.easeInOut,
        ),
      ),
      child: Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: kAmber,
        ),
      ),
    );
  }
}