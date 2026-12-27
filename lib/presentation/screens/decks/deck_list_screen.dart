import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/deck_repository.dart';
import '../../state/decks/deck_list_cubit.dart';
import '../../state/decks/deck_list_state.dart';
import '../../widgets/skeleton_list.dart';
import '../../widgets/undo_snackbar.dart';
import 'add_hsk_sheet.dart';

class DeckListScreen extends StatelessWidget {
  const DeckListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => DeckListCubit(context.read<DeckRepository>()),
      child: const _DeckListView(),
    );
  }
}

class _DeckListView extends StatelessWidget {
  const _DeckListView();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DeckListCubit>();
    return Scaffold(
      appBar: AppBar(title: const Text('Bộ từ')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Tạo bộ'),
        onPressed: () async {
          final id = await showNewDeckSheet(context, cubit);
          if (id != null && context.mounted) context.push('/decks/$id');
        },
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: TextField(
              onChanged: cubit.filterChanged,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Lọc bộ từ',
              ),
            ),
          ),
          Expanded(
            child: BlocBuilder<DeckListCubit, DeckListState>(
              builder: (context, s) {
                if (s.loading) return const SkeletonList();
                if (s.decks.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        s.filter.trim().isEmpty
                            ? 'Chưa có bộ từ nào.\n'
                                  'Bấm "Tạo bộ" để tạo bộ trống hoặc thêm bộ HSK.'
                            : 'Không có bộ nào khớp.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 88), // room for FAB
                  itemCount: s.decks.length,
                  itemBuilder: (_, i) => _DeckTile(s.decks[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DeckTile extends StatelessWidget {
  const _DeckTile(this.deck);

  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DeckListCubit>();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Dismissible(
      key: ValueKey(deck.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: scheme.errorContainer,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
      ),
      onDismissed: (_) {
        cubit.delete(deck.id);
        showUndoSnackBar(
          ScaffoldMessenger.of(context),
          'Đã xoá bộ "${deck.name}"',
          () => cubit.restore(deck.id),
        );
      },
      child: InkWell(
        onTap: () => context.push('/decks/${deck.id}'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deck.name,
                      style: text.titleLarge?.copyWith(fontFamily: 'serif'),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${deck.cardCount} thẻ',
                      style: text.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (deck.dueCount > 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${deck.dueCount}',
                      style: text.titleLarge?.copyWith(color: scheme.primary),
                    ),
                    Text(
                      'đến hạn',
                      style: text.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
