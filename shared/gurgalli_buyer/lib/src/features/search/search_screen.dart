import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../catalogue/product_tile.dart';
import '../../providers.dart';

/// The search terms the admin suggests, shown as chips.
final trendingSearchesProvider = StreamProvider<List<String>>(
  (ref) => ref.watch(settingsRepositoryProvider).watchTrendingSearches(),
);

/// Products matching a query. Results carry no price; the grid resolves
/// those through the price cache like every other product list.
final searchResultsProvider = FutureProvider.family<List<ProductModel>, String>(
  (ref, query) => ref.watch(productRepositoryProvider).search(query),
  // A failed search shows its error at once; the shopper retries by typing.
  retry: (retryCount, error) => null,
);

/// Search Results (Requirements doc, wireframe 14): a search box, trending
/// searches, and the matching products.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Searches a moment after the shopper stops typing, not on every key.
  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(text));
  }

  void _search(String text) {
    _debounce?.cancel();
    final query = text.trim();
    if (mounted && query != _query) setState(() => _query = query);
  }

  void _useSuggestion(String term) {
    _controller.text = term;
    FocusScope.of(context).unfocus();
    _search(term);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final trending =
        ref.watch(trendingSearchesProvider).value ?? const <String>[];
    final searchable = searchWords(_query).isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.lg),
          child: TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: _onChanged,
            onSubmitted: _search,
            decoration: InputDecoration(
              hintText: 'Search for atta, milk, fruits...',
              isDense: true,
              suffixIcon: _controller.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      tooltip: 'Clear search',
                      onPressed: () {
                        _controller.clear();
                        _search('');
                      },
                    ),
            ),
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (trending.isNotEmpty) ...[
            const SectionHeader(title: 'Trending Searches'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final term in trending)
                    ActionChip(
                      label: Text(term),
                      onPressed: () => _useSuggestion(term),
                    ),
                ],
              ),
            ),
          ],
          if (searchable) ...[
            const SectionHeader(title: 'Results'),
            Expanded(
              child: ref
                  .watch(searchResultsProvider(_query))
                  .when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, _) => const CatalogueMessage(
                      icon: Icons.cloud_off_outlined,
                      text: 'We could not search right now. Please try again.',
                    ),
                    data: (products) => products.isEmpty
                        ? CatalogueMessage(
                            icon: Icons.search_off,
                            text: 'Nothing found for “$_query”.',
                          )
                        : ProductGrid(products: products),
                  ),
            ),
          ] else
            Expanded(
              child: Center(
                child: Text(
                  'Type at least two letters to search.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
