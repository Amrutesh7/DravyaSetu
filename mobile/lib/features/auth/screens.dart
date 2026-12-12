import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app.dart';
import '../../core/api.dart';
import '../../shared/widgets/common.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.spa_outlined, size: 48, color: forest),
          SizedBox(height: 12),
          Text(
            'DravyaSetu',
            style: TextStyle(fontFamily: 'Georgia', fontSize: 24, color: ink),
          ),
          SizedBox(height: 18),
          SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2, color: sage),
          ),
        ],
      ),
    ),
  );
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginScreen> {
  final email = TextEditingController(), password = TextEditingController();
  String? error;
  bool busy = false;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(26),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                brandMark(),
                const SizedBox(height: 35),
                const Text(
                  'WELCOME BACK',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1.3,
                    color: sage,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Sign in to your\nworkspace.',
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontSize: 38),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Pick up where your curiosity left off.',
                  style: TextStyle(color: muted),
                ),
                const SizedBox(height: 28),
                field(
                  'Email address',
                  email,
                  type: TextInputType.emailAddress,
                  hint: 'you@example.com',
                ),
                field('Password', password, secret: true),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => context.push('/forgot'),
                    child: const Text('Forgot password?'),
                  ),
                ),
                if (error != null) messageBox(error!),
                FilledButton(
                  onPressed: busy
                      ? null
                      : () async {
                          setState(() => busy = true);
                          await ref
                              .read(authProvider.notifier)
                              .signIn(email.text, password.text);
                          if (!mounted) return;
                          final a = ref.read(authProvider);
                          setState(() => busy = false);
                          if (a.hasError)
                            setState(() => error = a.error.toString());
                          else if (a.value != null)
                            context.go('/home');
                        },
                  child: Text(busy ? 'Signing in…' : 'Sign in'),
                ),
                Center(
                  child: TextButton(
                    onPressed: () => context.push('/register'),
                    child: const Text('New to DravyaSetu? Create an account'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterState();
}

class _RegisterState extends ConsumerState<RegisterScreen> {
  final email = TextEditingController(),
      pass = TextEditingController(),
      confirm = TextEditingController();
  String? error;
  bool busy = false, done = false;
  @override
  void dispose() {
    email.dispose();
    pass.dispose();
    confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        brandMark(),
        const SizedBox(height: 18),
        Text(
          'Begin with a question.',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(fontSize: 34),
        ),
        const SizedBox(height: 10),
        const Text(
          'Set up your account to access identification, the plant library, and the knowledge assistant.',
          style: TextStyle(color: muted, height: 1.5),
        ),
        const SizedBox(height: 20),
        if (done) ...[
          messageBox(
            'If registration was accepted, a verification code has been sent. Check your inbox to continue.',
            error: false,
          ),
          FilledButton.icon(
            onPressed: () => context.push(
              '/verify?email=${Uri.encodeComponent(email.text.trim())}',
            ),
            icon: const Icon(Icons.arrow_forward),
            label: const Text('Continue to verification'),
          ),
        ] else ...[
          field('Email address', email, type: TextInputType.emailAddress),
          field('Password', pass, secret: true, hint: 'At least 8 characters'),
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              '8–72 characters, with at least one letter and one digit.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ),
          field('Confirm password', confirm, secret: true),
          if (error != null) messageBox(error!),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    if (pass.text != confirm.text) {
                      setState(() => error = 'Your passwords do not match.');
                      return;
                    }
                    if (pass.text.length < 8 ||
                        pass.text.length > 72 ||
                        !RegExp(r'[A-Za-z]').hasMatch(pass.text) ||
                        !RegExp(r'\d').hasMatch(pass.text)) {
                      setState(
                        () => error = 'Use 8–72 characters, with at least one letter and one digit.',
                      );
                      return;
                    }
                    setState(() => busy = true);
                    try {
                      await ref
                          .read(apiProvider)
                          .register(email.text, pass.text);
                      if (mounted) setState(() => done = true);
                    } catch (e) {
                      setState(() => error = apiErrorMessage(e));
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  },
            child: Text(busy ? 'Creating account…' : 'Create account'),
          ),
        ],
        TextButton(
          onPressed: () => context.push('/login'),
          child: const Text('Already registered? Sign in'),
        ),
      ],
    ),
  );
}

class VerifyScreen extends ConsumerStatefulWidget {
  const VerifyScreen({super.key, required this.email});
  final String email;
  @override
  ConsumerState<VerifyScreen> createState() => _VerifyState();
}

class _VerifyState extends ConsumerState<VerifyScreen> {
  late final email = TextEditingController(text: widget.email);
  final otp = TextEditingController();
  String? error;
  bool done = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        brandMark(),
        const SizedBox(height: 20),
        Text(
          'One small step to get started.',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 14),
        const Text(
          'Enter the six-digit code sent to your email. Codes are valid for five minutes.',
          style: TextStyle(color: muted, height: 1.5),
        ),
        const SizedBox(height: 14),
        field('Email address', email),
        field(
          'Verification code',
          otp,
          type: TextInputType.number,
          hint: '000000',
        ),
        if (error != null) messageBox(error!),
        if (done)
          messageBox('Email verified. You can sign in now.', error: false)
        else
          FilledButton(
            onPressed: () async {
              try {
                await ref.read(apiProvider).verify(email.text, otp.text);
                setState(() => done = true);
              } catch (e) {
                setState(() => error = apiErrorMessage(e));
              }
            },
            child: const Text('Verify email'),
          ),
        TextButton(
          onPressed: () async {
            try {
              await ref.read(apiProvider).resend(email.text);
              setState(
                () => error =
                    'If eligible, a new verification email has been requested.',
              );
            } catch (e) {
              setState(() => error = apiErrorMessage(e));
            }
          },
          child: const Text('Resend verification code'),
        ),
        TextButton(
          onPressed: () => context.push('/login'),
          child: const Text('Return to sign in'),
        ),
      ],
    ),
  );
}

class ForgotScreen extends ConsumerStatefulWidget {
  const ForgotScreen({
    super.key,
    this.initialEmail = '',
    this.codeSent = false,
  });
  final String initialEmail;
  final bool codeSent;
  @override
  ConsumerState<ForgotScreen> createState() => _ForgotState();
}

class _ForgotState extends ConsumerState<ForgotScreen> {
  late final email = TextEditingController(text: widget.initialEmail);
  final otp = TextEditingController();
  String? ticket, error;
  bool sent = false;

  @override
  void initState() {
    super.initState();
    sent = widget.codeSent;
    if (sent)
      error = 'A password reset code has been sent to your registered email.';
  }

  @override
  void dispose() {
    email.dispose();
    otp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        brandMark(),
        const SizedBox(height: 20),
        Text(
          'Reset password',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        field('Email address', email),
        if (ticket == null)
          FilledButton(
            onPressed: () async {
              try {
                await ref.read(apiProvider).forgot(email.text);
                setState(() {
                  sent = true;
                  error = 'If the account can be recovered, a verification code has been sent to your email.';
                });
              } catch (e) {
                setState(() => error = apiErrorMessage(e));
              }
            },
            child: const Text('Request reset code'),
          ),
        if (error != null) messageBox(error!, error: false),
        field('Six-digit reset code', otp),
        if (ticket == null)
          FilledButton.tonal(
            onPressed: () async {
              try {
                final r = await ref
                    .read(apiProvider)
                    .verifyReset(email.text, otp.text);
                setState(() => ticket = r['reset_token'] as String?);
                if (ticket == null)
                  setState(
                    () => error = 'Reset ticket missing from server response.',
                  );
              } catch (e) {
                setState(() => error = apiErrorMessage(e));
              }
            },
            child: const Text('Verify code'),
          ),
        if (ticket != null)
          FilledButton(
            onPressed: () =>
                context.push('/reset?ticket=${Uri.encodeComponent(ticket!)}'),
            child: const Text('Continue'),
          ),
      ],
    ),
  );
}

class ResetScreen extends ConsumerStatefulWidget {
  const ResetScreen({super.key, required this.ticket});
  final String ticket;
  @override
  ConsumerState<ResetScreen> createState() => _ResetState();
}

class _ResetState extends ConsumerState<ResetScreen> {
  final a = TextEditingController(), b = TextEditingController();
  String? error;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Choose a new password',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        field('New password', a, secret: true),
        field('Confirm password', b, secret: true),
        if (error != null) messageBox(error!),
        FilledButton(
          onPressed: () async {
            try {
              await ref.read(apiProvider).reset(widget.ticket, a.text, b.text);
              if (context.mounted) context.go('/login');
            } catch (e) {
              setState(() => error = apiErrorMessage(e));
            }
          },
          child: const Text('Save password'),
        ),
      ],
    ),
  );
}
