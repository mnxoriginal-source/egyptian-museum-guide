import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/localization/app_strings.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/ornaments.dart';
import '../../artifacts/application/catalog_controller.dart';
import '../../artifacts/presentation/widgets/artifact_widgets.dart';

class CategoryScreen extends ConsumerWidget {
  const CategoryScreen({super.key, required this.categoryId});
  final String categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final catalog = ref.watch(catalogProvider);
    final category = catalog.category(categoryId);
    final items = catalog.inCategory(categoryId);
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1000 ? 3 : (width >= 640 ? 2 : 1);

    if (category == null) {
      return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.category_outlined, title: s.nothingHere));
    }
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            title: Text(category.name(s)),
            backgroundColor: context.colors.surface,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const LotusDivider(width: 80),
                  const SizedBox(height: 8),
                  if (category.description(s).isNotEmpty) Text(category.description(s), style: context.text.bodyMedium),
                  Text(s.artifactCount(items.length), style: context.text.labelLarge?.copyWith(color: context.palette.gold)),
                ],
              ),
            ),
          ),
          if (items.isEmpty)
            SliverFillRemaining(hasScrollBody: false, child: EmptyState(icon: Icons.inventory_2_outlined, title: s.nothingHere))
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  mainAxisExtent: 340,
                ),
                itemCount: items.length,
                itemBuilder: (_, i) => ArtifactCard(artifact: items[i]),
              ),
            ),
        ],
      ),
    );
  }
}
