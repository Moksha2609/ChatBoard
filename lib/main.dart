import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'services.dart';

const _writeWait = Duration(seconds: 8);
const _primary = Color(0xFF4854D7);
const _dark = Color(0xFF1B2440);
const _emulator = bool.fromEnvironment('USE_EMULATOR');
const _emulatorHost = String.fromEnvironment(
  'EMULATOR_HOST', defaultValue: '10.0.2.2',
);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ChatBoardApp());
}

class ChatBoardApp extends StatelessWidget {
  const ChatBoardApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ChatBoard',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: _primary),
          scaffoldBackgroundColor: const Color(0xFFF7F8FE),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        home: const SplashScreen(),
      );
}

Future<void> _startFirebase() async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: _emulator
          ? const FirebaseOptions(
              apiKey: 'demo-api-key',
              appId: '1:123456789012:android:abcdef1234567890',
              messagingSenderId: '123456789012',
              projectId: 'demo-chatboard',
            )
          : DefaultFirebaseOptions.currentPlatform,
    );
  }
  if (_emulator) {
    await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
  }
  await Future<void>.delayed(const Duration(milliseconds: 650));
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late Future<void> _startup;
  @override
  void initState() {
    super.initState();
    _startup = _startFirebase();
  }
  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _startup,
        builder: (context, snapshot) {
          if (!snapshot.hasError &&
              snapshot.connectionState == ConnectionState.done) {
            return const AuthGate();
          }
          return Scaffold(
            backgroundColor: _dark,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: 112,
                      width: 112,
                      decoration: BoxDecoration(
                        color: _primary,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Icon(Icons.forum_rounded,
                          color: Colors.white, size: 64),
                    ),
                    const SizedBox(height: 25),
                    const Text('ChatBoard',
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        )),
                    const SizedBox(height: 8),
                    const Text('A little more connected.',
                        style: TextStyle(color: Color(0xFFC6CBE6))),
                    const SizedBox(height: 45),
                    if (snapshot.hasError) ...[
                      const Text(
                        'Firebase could not start. Check your configuration.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                          onPressed: () => setState(() {
                                _startup = _startFirebase();
                              }),
                          child: const Text('Retry')),
                    ] else
                      const CircularProgressIndicator(color: Colors.white),
                  ],
                ),
              ),
            ),
          );
        },
      );
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final AuthService auth = AuthService();
  final BoardService board = BoardService();
  late final Stream<User?> authStream = auth.authState;
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: authStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Scaffold(
                body: Center(child: Text('Authentication unavailable.')));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          final user = snapshot.data;
          if (user == null) return AuthScreen(auth: auth);
          return ProfileGate(
            key: ValueKey(user.uid),
            uid: user.uid,
            auth: auth,
            board: board,
          );
        },
      );
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.auth});
  final AuthService auth;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  final first = TextEditingController();
  final last = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool registering = false;
  bool busy = false;
  String? errorMessage;

  @override
  void dispose() {
    first.dispose();
    last.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      errorMessage = null;
    });
    try {
      if (registering) {
        await widget.auth.register(
          email: email.text,
          password: password.text,
          firstName: first.text,
          lastName: last.text,
        );
      } else {
        await widget.auth.signIn(email.text, password.text);
      }
    } catch (error) {
      if (mounted) setState(() => errorMessage = friendlyError(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 35),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 450),
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.forum_rounded,
                          size: 58, color: _primary),
                      const SizedBox(height: 19),
                      Text(
                        registering ? 'Join the conversation' : 'Welcome back',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: _dark,
                            fontSize: 29,
                            fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        registering
                            ? 'Create an account to get started.'
                            : 'Sign in to see what everyone is sharing.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 31),
                      if (registering) ...[
                        TextFormField(
                          controller: first,
                          maxLength: 60,
                          decoration: const InputDecoration(
                              labelText: 'First name',
                              prefixIcon: Icon(Icons.person_outline)),
                          validator: (value) =>
                              (value ?? '').trim().isEmpty
                                  ? 'First name is required'
                                  : null,
                        ),
                        const SizedBox(height: 9),
                        TextFormField(
                          controller: last,
                          maxLength: 60,
                          decoration: const InputDecoration(
                              labelText: 'Last name',
                              prefixIcon: Icon(Icons.person_outline)),
                          validator: (value) =>
                              (value ?? '').trim().isEmpty
                                  ? 'Last name is required'
                                  : null,
                        ),
                        const SizedBox(height: 9),
                      ],
                      TextFormField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                            labelText: 'Email address',
                            prefixIcon: Icon(Icons.mail_outline)),
                        validator: (value) => RegExp(
                          r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                        ).hasMatch((value ?? '').trim())
                            ? null
                            : 'Enter a valid email address',
                      ),
                      const SizedBox(height: 15),
                      TextFormField(
                        controller: password,
                        obscureText: true,
                        decoration: const InputDecoration(
                            labelText: 'Password',
                            prefixIcon: Icon(Icons.lock_outline)),
                        validator: (value) => (value ?? '').length >= 6
                            ? null
                            : 'Use at least six characters',
                      ),
                      if (errorMessage != null) ...[
                        const SizedBox(height: 15),
                        Text(errorMessage!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                      ],
                      const SizedBox(height: 25),
                      FilledButton(
                        onPressed: busy ? null : submit,
                        child: Text(busy
                            ? 'Please wait…'
                            : registering
                                ? 'Create account'
                                : 'Sign in'),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                  registering = !registering;
                                  errorMessage = null;
                                }),
                        child: Text(registering
                            ? 'Already have an account? Sign in'
                            : 'New to ChatBoard? Create an account'),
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

class ProfileGate extends StatefulWidget {
  const ProfileGate({
    super.key,
    required this.uid,
    required this.auth,
    required this.board,
  });
  final String uid;
  final AuthService auth;
  final BoardService board;
  @override
  State<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {
  late final Stream<UserProfile?> profileStream =
      widget.auth.watchProfile(widget.uid);
  @override
  Widget build(BuildContext context) => StreamBuilder<UserProfile?>(
        stream: profileStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(friendlyError(snapshot.error!)),
                    TextButton(
                        onPressed: widget.auth.signOut,
                        child: const Text('Sign out')),
                  ],
                ),
              ),
            );
          }
          if (!snapshot.hasData &&
              snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          final profile = snapshot.data;
          if (profile == null) {
            return ValueListenableBuilder<bool>(
              valueListenable: widget.auth.registering,
              builder: (context, registering, _) => registering
                  ? const Scaffold(
                      body: Center(child: CircularProgressIndicator()))
                  : FinishProfile(uid: widget.uid, auth: widget.auth),
            );
          }
          return BoardScreen(
            profile: profile,
            auth: widget.auth,
            board: widget.board,
          );
        },
      );
}

class FinishProfile extends StatefulWidget {
  const FinishProfile({super.key, required this.uid, required this.auth});
  final String uid;
  final AuthService auth;
  @override
  State<FinishProfile> createState() => _FinishProfileState();
}

class _FinishProfileState extends State<FinishProfile> {
  final form = GlobalKey<FormState>();
  final first = TextEditingController();
  final last = TextEditingController();
  bool busy = false;
  String? errorMessage;
  @override
  void dispose() {
    first.dispose();
    last.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      errorMessage = null;
    });
    try {
      await widget.auth.ensureProfile(UserProfile(
        uid: widget.uid,
        firstName: first.text.trim(),
        lastName: last.text.trim(),
      ));
    } catch (error) {
      if (mounted) setState(() => errorMessage = friendlyError(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Finish registration'),
          actions: [
            IconButton(
              tooltip: 'Sign out',
              onPressed: busy ? null : widget.auth.signOut,
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.person_add_alt_1_rounded,
                        size: 60, color: _primary),
                    const SizedBox(height: 18),
                    const Text('One last step',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 25, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    const Text(
                      'Your account exists, but the private profile was not saved. '
                      'Finish it before opening the board.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 26),
                    TextFormField(
                      controller: first,
                      maxLength: 60,
                      decoration:
                          const InputDecoration(labelText: 'First name'),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: last,
                      maxLength: 60,
                      decoration: const InputDecoration(labelText: 'Last name'),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Required' : null,
                    ),
                    if (errorMessage != null)
                      Text(errorMessage!,
                          style: const TextStyle(color: Colors.red)),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: busy ? null : save,
                      child: Text(busy ? 'Saving…' : 'Open the board'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class BoardScreen extends StatefulWidget {
  const BoardScreen({
    super.key,
    required this.profile,
    required this.auth,
    required this.board,
  });
  final UserProfile profile;
  final AuthService auth;
  final BoardService board;
  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  late final Stream<List<BoardMessage>> messageStream =
      widget.board.watchMessages();
  final draft = TextEditingController();
  bool busy = false;
  String? pendingId;
  String? pendingText;

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  Future<void> perform(Future<void> Function() operation) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await operation();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(error))),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> post() async {
    final content = draft.text.trim();
    if (busy || content.isEmpty || content.length > 1000) return;
    if (pendingText != content) {
      pendingText = content;
      pendingId = widget.board.newRequestId();
    }
    final id = pendingId!;
    await perform(() async {
      await widget.board.createMessage(
        requestId: id,
        author: widget.profile,
        text: content,
      );
      pendingId = null;
      pendingText = null;
      if (mounted) draft.clear();
    });
  }

  Future<void> edit(BoardMessage message) async {
    String content = message.text;
    final updated = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Edit your message'),
        content: TextFormField(
          initialValue: message.text,
          autofocus: true,
          maxLength: 1000,
          maxLines: 3,
          onChanged: (v) => content = v,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, content.trim()),
              child: const Text('Save changes')),
        ],
      ),
    );
    if (updated != null && updated.isNotEmpty && mounted) {
      await perform(() => widget.board
          .updateMessage(message.id, updated)
          .timeout(_writeWait));
    }
  }

  Future<void> remove(BoardMessage message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete message?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await perform(() => widget.board
          .deleteMessage(message.id)
          .timeout(_writeWait));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          title: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.forum_rounded, color: _primary),
            SizedBox(width: 10),
            Text('ChatBoard',
                style:
                    TextStyle(fontWeight: FontWeight.w800, color: _dark)),
          ]),
          actions: [
            IconButton(
              tooltip: 'Sign out',
              onPressed: busy ? null : () => perform(widget.auth.signOut),
              icon: const Icon(Icons.logout_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 17),
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Hey, ${widget.profile.firstName} 👋',
                        style: const TextStyle(
                            fontSize: 23,
                            color: _dark,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    const Text('Community board · Live updates',
                        style: TextStyle(color: Color(0xFF69728E))),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<List<BoardMessage>>(
                  stream: messageStream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                          child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(friendlyError(snapshot.error!)),
                      ));
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final messages = snapshot.data!;
                    if (messages.isEmpty) {
                      return const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.chat_bubble_outline_rounded,
                                size: 60, color: _primary),
                            SizedBox(height: 14),
                            Text('No messages yet',
                                style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold)),
                            SizedBox(height: 6),
                            Text('Start the conversation!'),
                          ],
                        ),
                      );
                    }
                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(13),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        final own = msg.authorUid == widget.profile.uid;
                        final date = msg.createdAt?.toDate().toLocal();
                        final stamp = date == null
                            ? 'Sending…'
                            : date.toString().substring(0, 16);
                        return Card(
                          color: Colors.white,
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(17),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  CircleAvatar(
                                    backgroundColor: own
                                        ? const Color(0xFFE5E7FF)
                                        : const Color(0xFFE4F2EA),
                                    child: Text(msg.authorName.isEmpty
                                        ? '?'
                                        : msg.authorName[0].toUpperCase()),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(msg.authorName,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: _dark)),
                                        Text(
                                          stamp +
                                              (msg.editedAt == null
                                                  ? ''
                                                  : ' · edited'),
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFF78819B)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (own)
                                    PopupMenuButton<String>(
                                      tooltip: 'Message actions',
                                      enabled: !busy,
                                      onSelected: (action) {
                                        if (action == 'edit') {
                                          edit(msg);
                                        } else if (action == 'delete') {
                                          remove(msg);
                                        }
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(
                                            value: 'edit', child: Text('Edit')),
                                        PopupMenuItem(
                                            value: 'delete',
                                            child: Text('Delete')),
                                      ],
                                    ),
                                ]),
                                const SizedBox(height: 13),
                                Text(msg.text,
                                    style: const TextStyle(
                                        fontSize: 15, height: 1.4)),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                color: Colors.white,
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: draft,
                      enabled: !busy,
                      minLines: 1,
                      maxLines: 3,
                      maxLength: 1000,
                      decoration: const InputDecoration(
                        hintText: 'Write something…',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  FilledButton.icon(
                    onPressed: busy ? null : post,
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: Text(busy ? 'Wait' : 'Post'),
                  ),
                ]),
              ),
            ],
          ),
        ),
      );
}
