import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/providers.dart';
import '../../../core/storage/local_cache.dart';
import '../../../core/widgets/common.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../artifacts/domain/catalog.dart';
import '../../artifacts/presentation/widgets/artifact_widgets.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initialQuery = ''});
  final String initialQuery;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final _controller = TextEditingController(text: widget.initialQuery);
  String? _category;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _remember(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    final cache = ref.read(localCacheProvider);
    final list = [q, ...cache.readList(LocalCache.recentSearchesKey).where((e) => e != q)].take(6).toList();
    cache.writeList(LocalCache.recentSearchesKey, list);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final catalog = ref.watch(catalogProvider);
    final results = searchArtifacts(catalog.artifacts, _controller.text, categoryId: _category);
    final recentSearches = ref.read(localCacheProvider).readList(LocalCache.recentSearchesKey);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: widget.initialQuery.isEmpty,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          onSubmitted: _remember,
          decoration: InputDecoration(
            hintText: s.searchHint,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _controller.text.isEmpty
                ? null
                : IconButton(tooltip: s.clearSearch, icon: const Icon(Icons.close_rounded), onPressed: () => setState(_controller.clear)),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
        actions: const [SizedBox(width: 12)],
      ),
      body: ReadableWidth(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: 64,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(label: Text(s.allCategories), selected: _category == null, onSelected: (_) => setState(() => _category = null)),
                    ),
                    for (final c in catalog.categories)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(label: Text(c.name(s)), selected: _category == c.id, onSelected: (_) => setState(() => _category = _category == c.id ? null : c.id)),
                      ),
                  ],
                ),
              ),
            ),
            if (_controller.text.isEmpty && recentSearches.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final q in recentSearches)
                      InputChip(avatar: const Icon(Icons.history_rounded, size: 18), label: Text(q), onPressed: () => setState(() => _controller.text = q)),
                  ]),
                ),
              ),
            if (results.isEmpty)
              SliverFillRemaining(hasScrollBody: false, child: EmptyState(icon: Icons.search_off_rounded, title: s.noResults))
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: SliverList.separated(
                  itemCount: results.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => ArtifactTile(
                    artifact: results[i],
                    leadingBadge: VerificationBadge(status: results[i].verification, compact: true),
                    onTap: null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
