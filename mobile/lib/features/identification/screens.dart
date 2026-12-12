import 'dart:io';

import 'package:camera/camera.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../app/app.dart';
import '../../core/api.dart';
import '../../core/models.dart';
import '../../shared/widgets/common.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeState();
}

class _HomeState extends ConsumerState<HomeScreen> {
  Future<List<dynamic>>? data;
  @override
  void initState() {
    super.initState();
    data = Future.wait([
      ref.read(apiProvider).plants(),
      ref.read(apiProvider).page('/identifications'),
    ]);
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    kicker: 'YOUR BOTANICAL WORKSPACE',
    title:
        'Good ${_greeting()}, ${ref.watch(authProvider).value?.email.split('@').first ?? 'there'}.',
    subtitle: 'A thoughtful space to identify, explore, and learn.',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(21),
          decoration: const BoxDecoration(color: Color(0xffe9ecdf)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'A MOMENT TO LOOK CLOSER',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.1,
                  color: sage,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 9),
              const Text(
                'What are you curious about today?',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 23,
                  color: ink,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Start with an image, explore the supported catalogue, or ask the knowledge assistant.',
                style: TextStyle(color: muted, height: 1.5, fontSize: 12),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => context.push('/identify'),
                icon: const Icon(Icons.center_focus_weak),
                label: const Text('Identify a plant'),
              ),
              TextButton.icon(
                onPressed: () => context.push('/assistant'),
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Ask a question'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FutureBuilder<List<dynamic>>(
          future: data,
          builder: (c, s) {
            if (s.hasError)
              return messageBox(
                'Your overview could not be loaded. ${s.error}',
              );
            if (!s.hasData)
              return const Center(child: CircularProgressIndicator());
            final plants = s.data![0] as List<Plant>;
            final history = (s.data![1]['content'] as List? ?? const []);
            return Row(
              children: [
                _stat('SUPPORTED PLANTS', '${plants.length}'),
                const SizedBox(width: 10),
                _stat(
                  'YOUR IDENTIFICATIONS',
                  '${s.data![1]['totalElements'] ?? history.length}',
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 22),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(border: Border.all(color: line)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'LANGUAGES',
                style: TextStyle(fontSize: 9, letterSpacing: .7, color: muted),
              ),
              const SizedBox(height: 5),
              const Text(
                '05',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 25,
                  color: ink,
                ),
              ),
              const SizedBox(height: 10),
              const Wrap(
                spacing: 8,
                runSpacing: 5,
                children: [
                  Text('English', style: TextStyle(color: muted, fontSize: 11)),
                  Text('Hindi', style: TextStyle(color: muted, fontSize: 11)),
                  Text('Kannada', style: TextStyle(color: muted, fontSize: 11)),
                  Text('Tamil', style: TextStyle(color: muted, fontSize: 11)),
                  Text('Telugu', style: TextStyle(color: muted, fontSize: 11)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Recent identifications',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 19,
                  color: ink,
                ),
              ),
            ),
            TextButton(
              onPressed: () => context.push('/history'),
              child: const Text('View activity'),
            ),
          ],
        ),
        FutureBuilder<List<dynamic>>(
          future: data,
          builder: (c, s) {
            if (!s.hasData) return const SizedBox.shrink();
            final plants = s.data![0] as List<Plant>;
            final rows = (s.data![1]['content'] as List? ?? const []).take(3);
            if (rows.isEmpty)
              return const Text(
                'Your activity begins here. Completed identifications will be saved here for easy reference.',
                style: TextStyle(color: muted, height: 1.5),
              );
            return Column(
              children: [
                for (final row in rows.whereType<Map>())
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      row['status'] == 'KNOWN'
                          ? Icons.spa_outlined
                          : Icons.help_outline,
                      color: forest,
                    ),
                    title: Text(
                      _plantLabel(
                        row['plant_id'] as String?,
                        plants,
                        known: row['status'] == 'KNOWN',
                      ),
                    ),
                    subtitle: Text(
                      '${row['status'] ?? '—'} · ${(row['images'] as List?)?.length ?? 0} images',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: row['id'] is num
                        ? () => context.push('/saved/${row['id']}')
                        : null,
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        const Text(
          'EXPLORE',
          style: TextStyle(
            fontSize: 10,
            letterSpacing: 1.2,
            color: sage,
            fontWeight: FontWeight.bold,
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.menu_book_outlined, color: forest),
          title: const Text('Plant library'),
          subtitle: const Text('Search the supported catalogue'),
          onTap: () => context.push('/plants'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.history, color: forest),
          title: const Text('Recent identifications'),
          onTap: () => context.push('/history'),
        ),
      ],
    ),
  );
}

String _greeting() {
  final hour = DateTime.now().hour;
  return hour < 12
      ? 'morning'
      : hour < 18
      ? 'afternoon'
      : 'evening';
}

String _plantLabel(String? plantId, List<Plant> plants, {bool known = true}) {
  if (!known || plantId == null || plantId.isEmpty) return 'Unknown plant';
  for (final plant in plants) {
    if (plant.id == plantId || plant.identifier == plantId) {
      if (plant.commonName.isNotEmpty) return plant.commonName;
      if (plant.identifier.isNotEmpty) return plant.identifier;
    }
  }
  return 'Plant name unavailable';
}

Widget _stat(String label, String value) => Expanded(
  child: Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(border: Border.all(color: line)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 9, letterSpacing: .7, color: muted),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'Georgia',
            fontSize: 25,
            color: ink,
          ),
        ),
      ],
    ),
  ),
);

class IdentifyScreen extends StatefulWidget {
  const IdentifyScreen({super.key});
  @override
  State<IdentifyScreen> createState() => _IdentifyState();
}

class _IdentifyState extends State<IdentifyScreen> {
  final picker = ImagePicker();
  final files = <File>[];
  String? plantPart;
  bool busy = false;
  double progress = 0;
  String? error;
  Future<void> gallery() async {
    try {
      final images = await picker.pickMultiImage(imageQuality: 92);
      for (final x in images) {
        if (files.length == 5) break;
        if (!files.any((f) => f.path == x.path)) files.add(File(x.path));
      }
      setState(() => error = null);
    } catch (e) {
      setState(() => error = apiErrorMessage(e));
    }
  }

  Future<void> camera() async {
    final ok = await Permission.camera.request();
    if (!ok.isGranted) {
      setState(
        () => error = ok.isPermanentlyDenied
            ? 'Camera access is blocked. Enable it in Android Settings.'
            : 'Camera permission is needed to take plant photographs.',
      );
      return;
    }
    if (!mounted) return;
    final cameraVisibility = ProviderScope.containerOf(context)
        .read(cameraCaptureActiveProvider.notifier);
    cameraVisibility.setActive(true);
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CameraCapture(
            onCaptured: (x) {
              if (files.length < 5) setState(() => files.add(File(x.path)));
            },
          ),
        ),
      );
    } finally {
      cameraVisibility.setActive(false);
    }
  }

  Future<void> submit() async {
    if (files.isEmpty) return;
    setState(() => busy = true);
    try {
      final j = await ProviderScope.containerOf(context)
          .read(apiProvider)
          .identify(
            files,
            part: plantPart,
            progress: (sent, total) {
              if (mounted && total > 0) setState(() => progress = sent / total);
            },
          );
      if (mounted) context.push('/result', extra: Identification.fromJson(j));
    } catch (e) {
      if (mounted) setState(() => error = apiErrorMessage(e));
    } finally {
      if (mounted)
        setState(() {
          busy = false;
          progress = 0;
        });
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    kicker: 'IMAGE IDENTIFICATION',
    title: 'Look a little closer.',
    subtitle: 'Upload clear images of a plant to receive the backend’s identification and supporting visual evidence.',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: paper,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.file_upload_outlined, size: 19, color: forest),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add plant images',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Front and back views can provide useful context',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : camera,
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Take photo'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 58),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : gallery,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Choose gallery'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 58),
                      ),
                    ),
                  ),
                ],
              ),
              if (files.isEmpty) ...[
                const SizedBox(height: 10),
                const Text(
                  'Choose an image from your gallery or take one with your camera.',
                  style: TextStyle(color: muted, fontSize: 12, height: 1.5),
                ),
              ],
              if (files.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  '${files.length} of 5 images',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 9),
                SizedBox(
                  height: 126,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final f in files)
                        Stack(
                          children: [
                            Container(
                              width: 106,
                              height: 112,
                              margin: const EdgeInsets.only(right: 9),
                              clipBehavior: Clip.antiAlias,
                              decoration: const BoxDecoration(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(5),
                                ),
                              ),
                              child: Image.file(f, fit: BoxFit.cover),
                            ),
                            Positioned(
                              right: 12,
                              top: 4,
                              child: IconButton(
                                onPressed: () =>
                                    setState(() => files.remove(f)),
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                ),
                                style: IconButton.styleFrom(
                                  backgroundColor: deepForest,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: files.length < 5 ? camera : null,
                      child: const Text('Add photo'),
                    ),
                    TextButton(
                      onPressed: files.length < 5 ? gallery : null,
                      child: const Text('Add from gallery'),
                    ),
                    TextButton(
                      onPressed: () => setState(files.clear),
                      child: const Text('Clear all'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 7),
              DropdownButtonFormField<String?>(
                initialValue: plantPart,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Plant part (optional)',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: null, child: Text('Not specified')),
                  DropdownMenuItem(value: 'LEAF', child: Text('Leaf')),
                  DropdownMenuItem(value: 'FLOWER', child: Text('Flower')),
                  DropdownMenuItem(value: 'STEM', child: Text('Stem')),
                  DropdownMenuItem(value: 'ROOT', child: Text('Root')),
                  DropdownMenuItem(value: 'BARK', child: Text('Bark')),
                  DropdownMenuItem(value: 'FRUIT', child: Text('Fruit')),
                  DropdownMenuItem(value: 'SEED', child: Text('Seed')),
                ],
                onChanged: busy
                    ? null
                    : (value) => setState(() => plantPart = value),
              ),
              const SizedBox(height: 12),
              if (error != null) messageBox(error!),
              if (busy)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: LinearProgressIndicator(
                    value: progress > 0 ? progress : null,
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: busy || files.isEmpty ? null : submit,
                icon: busy
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.search),
                label: Text(
                  busy
                      ? (progress >= 1
                            ? 'Processing identification…'
                            : 'Uploading ${(progress * 100).toStringAsFixed(0)}%')
                      : 'Identify plant',
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'JPEG, PNG, WebP · Up to 5 images · 10 MiB each',
                style: TextStyle(fontSize: 11, color: muted, height: 1.5),
              ),
              const SizedBox(height: 7),
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.verified_user_outlined, size: 15, color: sage),
                  SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Your images are sent securely to DravyaSetu for analysis.',
                      style: TextStyle(fontSize: 11, color: muted, height: 1.5),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(color: Color(0xfff1f5ef)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'A CLEARER RESULT STARTS HERE',
                style: TextStyle(
                  color: sage,
                  fontSize: 10,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Small details make a difference.',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontSize: 23),
              ),
              const SizedBox(height: 12),
              const _CaptureTip(
                number: '01',
                title: 'Choose a focused image',
                description: 'Keep the plant in focus and avoid motion blur.',
              ),
              const _CaptureTip(
                number: '02',
                title: 'Use natural light',
                description:
                    'Even lighting makes visible features easier to read.',
              ),
              const _CaptureTip(
                number: '03',
                title: 'Show the whole leaf',
                description: 'Include the shape and edges when possible.',
              ),
              const SizedBox(height: 12),
              const Text(
                'AI identification is a starting point. Confirm important findings with a qualified expert.',
                style: TextStyle(color: muted, height: 1.5, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _CaptureTip extends StatelessWidget {
  const _CaptureTip({
    required this.number,
    required this.title,
    required this.description,
  });
  final String number, title, description;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          number,
          style: const TextStyle(
            color: sage,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(color: muted, fontSize: 12, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class CameraCapture extends StatefulWidget {
  const CameraCapture({super.key, required this.onCaptured});
  final ValueChanged<XFile> onCaptured;
  @override
  State<CameraCapture> createState() => _CameraCaptureState();
}

class _CameraCaptureState extends State<CameraCapture>
    with WidgetsBindingObserver {
  CameraController? controller;
  List<CameraDescription> cameras = [];
  XFile? shot;
  String? error;
  bool flash = false, busy = false;
  int selected = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    init();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final current = controller;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      controller = null;
      current?.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed &&
        cameras.isNotEmpty &&
        controller == null &&
        shot == null) {
      open(selected);
    }
  }

  Future<void> init() async {
    try {
      cameras = await availableCameras();
      if (cameras.isEmpty)
        throw Exception('No camera is available on this device.');
      await open(0);
    } catch (e) {
      if (mounted) setState(() => error = apiErrorMessage(e));
    }
  }

  Future<void> open(int index) async {
    final prev = controller;
    controller = null;
    await prev?.dispose();
    selected = index % cameras.length;
    final c = CameraController(
      cameras[selected],
      ResolutionPreset.high,
      enableAudio: false,
    );
    await c.initialize();
    if (mounted)
      setState(() => controller = c);
    else
      await c.dispose();
  }

  Future<void> capture() async {
    if (controller == null || busy) return;
    setState(() => busy = true);
    try {
      final x = await controller!.takePicture();
      setState(() => shot = x);
    } catch (e) {
      setState(() => error = 'Photo could not be captured. $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> toggleFlash() async {
    if (controller == null) return;
    flash = !flash;
    await controller!.setFlashMode(flash ? FlashMode.torch : FlashMode.off);
    setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: const Text('Take a plant photo'),
      actions: [
        if (controller != null)
          IconButton(
            onPressed: toggleFlash,
            icon: Icon(flash ? Icons.flash_on : Icons.flash_off),
          ),
        if (cameras.length > 1 && controller != null)
          IconButton(
            onPressed: () => open(
              (cameras.indexOf(controller!.description) + 1) % cameras.length,
            ),
            icon: const Icon(Icons.flip_camera_android),
          ),
      ],
    ),
    body: error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(error!, style: const TextStyle(color: Colors.white)),
            ),
          )
        : shot != null
        ? Column(
            children: [
              Expanded(
                child: Image.file(File(shot!.path), fit: BoxFit.contain),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() => shot = null),
                          child: const Text(
                            'Retake',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            widget.onCaptured(shot!);
                            Navigator.pop(context);
                          },
                          child: const Text('Use photo'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          )
        : controller == null
        ? const Center(child: CircularProgressIndicator())
        : Stack(
            fit: StackFit.expand,
            children: [
              CameraPreview(controller!),
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: GestureDetector(
                      onTap: capture,
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                        ),
                        child: const Center(
                          child: CircleAvatar(
                            radius: 27,
                            backgroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
  );
}

class ResultScreen extends ConsumerWidget {
  const ResultScreen({super.key, required this.result});
  final Identification result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final known = result.status == 'KNOWN' && result.plantId != null;
    final plant = known ? ref.read(apiProvider).plant(result.plantId!) : null;
    return PageFrame(
      kicker: 'IDENTIFICATION RESULT · ${result.status}',
      title: known ? 'Known species' : 'Unknown species',
      subtitle: result.images.length > 1
          ? 'Review the combined result and evidence from each submitted image.'
          : 'Review the returned plant identity and supporting visual evidence.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      known ? Icons.spa_outlined : Icons.help_outline,
                      color: forest,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      known ? 'PLANT MATCH' : 'NO CONFIDENT MATCH',
                      style: const TextStyle(
                        color: sage,
                        fontSize: 10,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    if (result.confidence != null)
                      _confidencePill(result.confidence!),
                  ],
                ),
                const SizedBox(height: 12),
                if (known)
                  FutureBuilder<Plant>(
                    future: plant,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Text(
                          'Plant name unavailable',
                          style: TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 22,
                            color: ink,
                          ),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: LinearProgressIndicator(),
                        );
                      }
                      final match = snapshot.data!;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            match.commonName.isNotEmpty
                                ? match.commonName
                                : match.identifier,
                            style: const TextStyle(
                              fontFamily: 'Georgia',
                              fontSize: 25,
                              color: ink,
                            ),
                          ),
                          if (match.scientificName.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              match.scientificName,
                              style: const TextStyle(
                                color: muted,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  )
                else
                  const Text(
                    'No plant identity was returned for these images.',
                    style: TextStyle(color: ink, fontSize: 16),
                  ),
                if (result.modelVersion?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Model ${result.modelVersion}',
                    style: const TextStyle(color: muted, fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final image in result.images)
            if (image.url != null || image.heatmaps.isNotEmpty)
              _imageEvidenceCard(context, image),
          if (result.heatmap != null) ...[
            const SizedBox(height: 12),
            _evidenceImageCard(
              context,
              title: 'Visual explanation',
              subtitle: 'Model focus across the submitted plant image',
              url: result.heatmap!,
            ),
          ],
          for (final warning in result.warnings)
            messageBox(warning, error: false),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(vertical: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xfff1f5ef),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'BOTANICAL FIELD NOTES',
                  style: TextStyle(
                    color: sage,
                    fontSize: 10,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  result.images.length > 1
                      ? 'Reviewing Multiple Plant Images'
                      : 'Understanding Your Identification',
                  style: const TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 19,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  result.images.length > 1
                      ? 'Compare leaf arrangement and shape, both leaf surfaces when visible, stem structure, and flowers or fruits. Lighting, angle, and image quality affect what is visible.'
                      : 'Consider leaf shape and arrangement, margins and venation, stem characteristics, and flowers or fruits. Treat an AI generated identification as an initial aid and review it alongside reliable botanical references.',
                  style: const TextStyle(
                    color: muted,
                    height: 1.5,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Similar species can be difficult to distinguish from photographs alone. Do not rely solely on an automated prediction for medicinal or practical decisions.',
                  style: TextStyle(
                    color: forest,
                    height: 1.45,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (result.alternatives.isNotEmpty) ...[
            _predictionSection(
              title: 'Other returned predictions',
              icon: Icons.alt_route,
              predictions: result.alternatives,
              scoreKey: 'confidence',
              scoreLabel: 'Confidence',
            ),
          ],
          if (result.similarSpecies.isNotEmpty) ...[
            _predictionSection(
              title: 'Similar species',
              icon: Icons.compare_arrows,
              predictions: result.similarSpecies,
              scoreKey: 'similarity',
              scoreLabel: 'Similarity',
            ),
          ],
          if (known)
            Wrap(
              spacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: () => context.push(
                    '/plant/${Uri.encodeComponent(result.plantId!)}',
                  ),
                  icon: const Icon(Icons.menu_book),
                  label: const Text('Plant details'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push(
                    '/assistant?plant=${Uri.encodeComponent(result.plantId!)}',
                  ),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('Ask assistant'),
                ),
              ],
            ),
          TextButton.icon(
            onPressed: () => context.pop(),
            icon: const Icon(Icons.refresh),
            label: const Text('Try another identification'),
          ),
        ],
      ),
    );
  }
}

Widget _confidencePill(double confidence) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  decoration: BoxDecoration(
    color: const Color(0xffe8efe5),
    borderRadius: BorderRadius.circular(20),
  ),
  child: Text(
    '${(confidence * 100).toStringAsFixed(1)}%',
    style: const TextStyle(color: forest, fontWeight: FontWeight.w700),
  ),
);

Widget _imageEvidenceCard(BuildContext context, PlantImage image) => Container(
  width: double.infinity,
  margin: const EdgeInsets.only(bottom: 12),
  padding: const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: paper,
    border: Border.all(color: line),
    borderRadius: BorderRadius.circular(16),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'IMAGE ${image.sequence}${image.part == null ? '' : ' · ${image.part}'}',
        style: const TextStyle(
          color: sage,
          fontSize: 10,
          letterSpacing: 1,
          fontWeight: FontWeight.w700,
        ),
      ),
      if (image.url != null) ...[
        const SizedBox(height: 10),
        _evidenceImageCard(
          context,
          title: 'Submitted plant photo',
          subtitle: 'Original image used for identification',
          url: image.url!,
        ),
      ],
      for (final heatmap in image.heatmaps) ...[
        const SizedBox(height: 10),
        _evidenceImageCard(
          context,
          title: 'Visual explanation',
          subtitle: 'Areas that contributed to this prediction',
          url: heatmap,
        ),
      ],
    ],
  ),
);

Widget _evidenceImageCard(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String url,
}) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
    const SizedBox(height: 2),
    Text(subtitle, style: const TextStyle(color: muted, fontSize: 11)),
    const SizedBox(height: 8),
    GestureDetector(
      onTap: () => _showEvidence(context, url, title),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ColoredBox(
            color: const Color(0xffeef1e9),
            child: CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.contain,
              errorWidget: (_, _, _) => _imageUnavailable(),
            ),
          ),
        ),
      ),
    ),
  ],
);

Widget _predictionSection({
  required String title,
  required IconData icon,
  required List<Json> predictions,
  required String scoreKey,
  required String scoreLabel,
}) => Container(
  width: double.infinity,
  margin: const EdgeInsets.only(top: 14),
  padding: const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: paper,
    border: Border.all(color: line),
    borderRadius: BorderRadius.circular(16),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      for (var i = 0; i < predictions.length; i++) ...[
        if (i > 0) const Divider(height: 18),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: sage),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    predictions[i]['common_name'] as String? ??
                        predictions[i]['name'] as String? ??
                        'Plant name unavailable',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if ((predictions[i]['scientific_name'] as String?)
                          ?.isNotEmpty ??
                      false)
                    Text(
                      predictions[i]['scientific_name'] as String,
                      style: const TextStyle(
                        color: muted,
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                ],
              ),
            ),
            if (predictions[i][scoreKey] is num) ...[
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${(((predictions[i][scoreKey] as num).toDouble()) * 100).toStringAsFixed(1)}%',
                    style: const TextStyle(
                      color: forest,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    scoreLabel,
                    style: const TextStyle(color: muted, fontSize: 9),
                  ),
                ],
              ),
            ],
          ],
        ),
      ],
    ],
  ),
);

Future<void> _showEvidence(BuildContext context, String url, String title) =>
    showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: const Color(0xff101a14),
        child: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: InteractiveViewer(
                  minScale: .7,
                  maxScale: 5,
                  child: CachedNetworkImage(
                    imageUrl: url,
                    fit: BoxFit.contain,
                    width: double.infinity,
                    errorWidget: (_, _, _) => _imageUnavailable(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

Widget _imageUnavailable() => Container(
  width: 200,
  height: 190,
  color: const Color(0xffeceee7),
  alignment: Alignment.center,
  child: const Text(
    'Image evidence unavailable',
    style: TextStyle(color: muted),
  ),
);

class SavedResultScreen extends ConsumerWidget {
  const SavedResultScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FutureBuilder<Json>(
    future: ref.read(apiProvider).identification(id),
    builder: (c, s) {
      if (s.hasError) {
        return Scaffold(
          body: Center(child: Text('Saved result unavailable. ${s.error}')),
        );
      }
      if (!s.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return ResultScreen(result: Identification.fromJson(s.data!));
    },
  );
}
