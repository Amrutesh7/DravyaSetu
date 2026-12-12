import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app.dart';
import '../../core/api.dart';
import '../../core/models.dart';
import '../../shared/widgets/common.dart';
import 'plant_photos.dart';

class PlantsScreen extends ConsumerStatefulWidget {
  const PlantsScreen({super.key});
  @override
  ConsumerState<PlantsScreen> createState() => _PlantsState();
}

class _PlantsState extends ConsumerState<PlantsScreen> {
  final search = TextEditingController();
  Timer? timer;
  Future<List<Plant>>? results;
  @override
  void initState() {
    super.initState();
    results = ref.read(apiProvider).plants();
  }

  void query(String s) {
    timer?.cancel();
    timer = Timer(
      const Duration(milliseconds: 350),
      () => setState(() => results = ref.read(apiProvider).plants(s)),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    kicker: 'SUPPORTED CATALOGUE',
    title: 'Plant library',
    subtitle:
        'Search common, scientific, regional names, or shared plant code.',
    child: Column(
      children: [
        TextField(
          controller: search,
          onChanged: query,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Try Tulasi, Holy Basil, or PLANT_033',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<Plant>>(
          future: results,
          builder: (c, s) {
            if (s.hasError)
              return messageBox('Plants could not be loaded. ${s.error}');
            if (!s.hasData)
              return const Center(child: CircularProgressIndicator());
            if (s.data!.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 30),
                child: Column(
                  children: [
                    const Icon(Icons.search, size: 32, color: sage),
                    const SizedBox(height: 10),
                    const Text(
                      'No matching plants',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 20,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Try a common name, a regional name, a scientific name, or a full plant code.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, height: 1.5),
                    ),
                    TextButton(
                      onPressed: () {
                        search.clear();
                        query('');
                      },
                      child: const Text('Clear search'),
                    ),
                  ],
                ),
              );
            }
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${s.data!.length} result${s.data!.length == 1 ? '' : 's'}',
                        style: const TextStyle(color: muted, fontSize: 11),
                      ),
                      const Text(
                        'Supported plant identities',
                        style: TextStyle(color: muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                for (final p in s.data!)
                  Card(
                    color: paper,
                    elevation: 0,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                      side: BorderSide(color: line),
                    ),
                    child: InkWell(
                      onTap: () =>
                          context.push('/plant/${Uri.encodeComponent(p.id)}'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _PlantCardPhoto(plant: p),
                          if (plantPhotos[p.id] case final photo?)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 5, 12, 0),
                              child: Text(
                                photo.attribution,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.all(13),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.commonName.isEmpty
                                      ? p.identifier
                                      : p.commonName,
                                  style: const TextStyle(
                                    fontFamily: 'Georgia',
                                    fontSize: 19,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  p.scientificName,
                                  style: const TextStyle(
                                    fontStyle: FontStyle.italic,
                                    color: muted,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  p.regionalNames.isEmpty
                                      ? p.identifier
                                      : '${p.identifier} · ${p.regionalNames.take(2).join(' · ')}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Row(
                                  children: [
                                    Text(
                                      'View identity',
                                      style: TextStyle(
                                        color: forest,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                    SizedBox(width: 4),
                                    Icon(
                                      Icons.arrow_forward,
                                      size: 14,
                                      color: forest,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class PlantDetailScreen extends ConsumerWidget {
  const PlantDetailScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(),
    body: FutureBuilder<Plant>(
      future: ref.read(apiProvider).plant(id),
      builder: (c, s) {
        if (s.hasError)
          return Center(
            child: Text('Plant details could not be loaded. ${s.error}'),
          );
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final p = s.data!;
        return ListView(
          padding: const EdgeInsets.all(22),
          children: [
            TextButton.icon(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Align(
                alignment: Alignment.centerLeft,
                child: Text('Back to plant library'),
              ),
            ),
            const SizedBox(height: 18),
            _PlantDetailPhoto(plant: p),
            if (plantPhotos[p.id] case final photo?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        photo.attribution,
                        style: const TextStyle(color: muted, fontSize: 10),
                      ),
                    ),
                    TextButton(
                      onPressed: () => launchUrl(
                        Uri.parse(photo.source),
                        mode: LaunchMode.externalApplication,
                      ),
                      child: const Text('View photo source ↗'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            const Text(
              'PLANT IDENTITY',
              style: TextStyle(
                color: sage,
                fontSize: 10,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              p.commonName.isEmpty ? p.identifier : p.commonName,
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontSize: 32),
            ),
            Text(
              p.scientificName,
              style: const TextStyle(fontStyle: FontStyle.italic, color: muted),
            ),
            const Divider(height: 34),
            detailRow('Canonical name', p.identifier),
            detailRow('Shared plant code', p.id),
            detailRow(
              'Regional names',
              p.regionalNames.isEmpty
                  ? 'Not provided'
                  : p.regionalNames.join(', '),
            ),
            Container(
              margin: const EdgeInsets.symmetric(vertical: 12),
              padding: const EdgeInsets.all(13),
              decoration: const BoxDecoration(color: Color(0xfff1f5ef)),
              child: const Text(
                'The current plant endpoint supplies identity and name fields only. Additional medicinal uses and safety information are not included in this record.',
                style: TextStyle(color: muted, height: 1.5, fontSize: 12),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () =>
                  context.push('/assistant?plant=${Uri.encodeComponent(p.id)}'),
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text('Ask about this plant'),
            ),
          ],
        );
      },
    ),
  );
}

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});
  @override
  ConsumerState<HistoryScreen> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<HistoryScreen> {
  int page = 0;
  static const pageSize = 10;
  late Future<List<dynamic>> data;

  @override
  void initState() {
    super.initState();
    data = _load();
  }

  Future<List<dynamic>> _load() => Future.wait([
    ref.read(apiProvider).page('/identifications', page: page, size: pageSize),
    ref.read(apiProvider).plants().catchError((_) => <Plant>[]),
  ]);

  void _changePage(int nextPage) {
    setState(() {
      page = nextPage;
      data = _load();
    });
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    kicker: 'SAVED RESULTS',
    title: 'Your activity',
    subtitle: 'Return to an identification and review its saved image links.',
    child: FutureBuilder<List<dynamic>>(
      future: data,
      builder: (c, s) {
        if (s.hasError)
          return messageBox('History could not be loaded. ${s.error}');
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final pageData = s.data![0] as Json;
        final plants = s.data![1] as List<Plant>;
        final records = (pageData['content'] as List? ?? const [])
            .whereType<Map>()
            .map((x) => Map<String, dynamic>.from(x));
        if (records.isEmpty)
          return const Padding(
            padding: EdgeInsets.all(28),
            child: Text(
              'Completed identifications will appear here.',
              style: TextStyle(color: muted),
            ),
          );
        return Column(
          children: [
            for (final r in records)
              Card(
                color: paper,
                elevation: 0,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.zero,
                  side: BorderSide(color: line),
                ),
                child: ListTile(
                  leading: Icon(
                    (r['status'] == 'KNOWN')
                        ? Icons.spa_outlined
                        : Icons.help_outline,
                    color: forest,
                  ),
                  title: Text(
                    _historyPlantLabel(
                      r['plant_id'] as String?,
                      plants,
                      known: r['status'] == 'KNOWN',
                    ),
                  ),
                  subtitle: Text(
                    '${r['status'] ?? '—'} · ${r['created_at'] ?? 'Date unavailable'} · ${((r['images'] as List?) ?? const []).length} image${((r['images'] as List?) ?? const []).length == 1 ? '' : 's'}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      r['id'] is num ? context.push('/saved/${r['id']}') : null,
                ),
              ),
            if ((pageData['totalPages'] as num? ?? 0) > 1)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: page > 0 ? () => _changePage(page - 1) : null,
                      icon: const Icon(Icons.chevron_left),
                      tooltip: 'Previous page',
                    ),
                    Text('Page ${page + 1} of ${pageData['totalPages']}'),
                    IconButton(
                      onPressed:
                          page + 1 < (pageData['totalPages'] as num).toInt()
                          ? () => _changePage(page + 1)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                      tooltip: 'Next page',
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}

String _historyPlantLabel(
  String? plantId,
  List<Plant> plants, {
  required bool known,
}) {
  if (!known || plantId == null || plantId.isEmpty) return 'Unknown plant';
  for (final plant in plants) {
    if (plant.id == plantId || plant.identifier == plantId) {
      if (plant.commonName.isNotEmpty) return plant.commonName;
      if (plant.identifier.isNotEmpty) return plant.identifier;
    }
  }
  return 'Plant name unavailable';
}

class _PlantCardPhoto extends StatelessWidget {
  const _PlantCardPhoto({required this.plant});
  final Plant plant;

  @override
  Widget build(BuildContext context) {
    final photo = plantPhotos[plant.id];
    return SizedBox(
      height: 132,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (photo == null)
            const ColoredBox(
              color: Color(0xffe9eee5),
              child: Icon(Icons.spa_outlined, size: 48, color: sage),
            )
          else
            CachedNetworkImage(
              imageUrl: photo.url,
              fit: BoxFit.cover,
              placeholder: (_, __) => const ColoredBox(
                color: Color(0xffe9eee5),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
              errorWidget: (_, __, ___) => const ColoredBox(
                color: Color(0xffe9eee5),
                child: Icon(Icons.spa_outlined, size: 48, color: sage),
              ),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x44000000), Colors.transparent],
              ),
            ),
          ),
          Positioned(
            top: 10,
            left: 11,
            child: Text(
              photo == null ? 'PLANT IDENTITY' : 'FIELD PHOTOGRAPH',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                letterSpacing: 1,
                fontWeight: FontWeight.w700,
                shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
              ),
            ),
          ),
          Positioned(
            right: 11,
            bottom: 9,
            child: Text(
              plant.id,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlantDetailPhoto extends StatelessWidget {
  const _PlantDetailPhoto({required this.plant});
  final Plant plant;

  @override
  Widget build(BuildContext context) {
    final photo = plantPhotos[plant.id];
    final image = photo == null
        ? const ColoredBox(
            color: Color(0xffe9eee5),
            child: Center(
              child: Icon(Icons.spa_outlined, size: 94, color: sage),
            ),
          )
        : CachedNetworkImage(
            imageUrl: photo.url,
            fit: BoxFit.cover,
            placeholder: (_, __) => const ColoredBox(
              color: Color(0xffe9eee5),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            errorWidget: (_, __, ___) => const ColoredBox(
              color: Color(0xffe9eee5),
              child: Center(
                child: Icon(Icons.spa_outlined, size: 94, color: sage),
              ),
            ),
          );
    return SizedBox(
      height: 190,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (photo == null)
            image
          else
            GestureDetector(
              onTap: () => showDialog<void>(
                context: context,
                builder: (dialogContext) => Dialog(
                  backgroundColor: paper,
                  insetPadding: const EdgeInsets.all(18),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Align(
                          alignment: Alignment.topRight,
                          child: IconButton(
                            tooltip: 'Close enlarged photograph',
                            onPressed: () => Navigator.pop(dialogContext),
                            icon: const Icon(Icons.close),
                          ),
                        ),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: CachedNetworkImage(
                            imageUrl: photo.url,
                            fit: BoxFit.contain,
                            height: MediaQuery.sizeOf(context).height * .56,
                            width: double.infinity,
                            placeholder: (_, __) => const SizedBox(
                              height: 200,
                              child: Center(child: CircularProgressIndicator()),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          photo.attribution,
                          style: const TextStyle(color: muted, fontSize: 11),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => launchUrl(
                              Uri.parse(photo.source),
                              mode: LaunchMode.externalApplication,
                            ),
                            child: const Text('View photo source ↗'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              child: image,
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x44000000), Colors.transparent],
              ),
            ),
          ),
          const Positioned(
            top: 13,
            left: 14,
            child: Text(
              'SUPPORTED IDENTITY',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
                shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
              ),
            ),
          ),
          Positioned(
            top: 13,
            right: 14,
            child: Text(
              plant.id,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
              ),
            ),
          ),
          const Positioned(
            bottom: 12,
            left: 14,
            child: Text(
              'DRAVYASETU · FIELD GUIDE',
              style: TextStyle(
                color: Colors.white,
                fontSize: 9,
                letterSpacing: 1,
                shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
              ),
            ),
          ),
          if (photo != null)
            const Positioned(
              bottom: 10,
              right: 12,
              child: Icon(Icons.open_in_full, color: Colors.white, size: 16),
            ),
        ],
      ),
    );
  }
}
