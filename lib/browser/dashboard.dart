part of 'workspace.dart';

extension Dashboard on Desk {
  Future<void> findAnything() async {
    var query = '';
    final result = await showDialog<VoidCallback>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, update) {
          bool match(String value) => value.toLowerCase().contains(query);
          final results = <(IconData, String, String, VoidCallback)>[
            for (final i in socialPages)
              if (match(i.label)) (i.icon, i.label, 'Go to', () => go(i)),
          ];
          return Dialog(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560, maxHeight: 485),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    TextField(
                      autofocus: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(LucideIcons.search, size: 18),
                        hintText: 'Find a destination',
                      ),
                      onChanged: (v) =>
                          update(() => query = v.trim().toLowerCase()),
                      onSubmitted: (_) {
                        if (results.isNotEmpty) {
                          Navigator.pop(d, results.first.$4);
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: results.isEmpty
                          ? Center(
                              child: hint('No matches. Try a shorter phrase.'),
                            )
                          : ListView.builder(
                              itemCount: results.length,
                              itemBuilder: (_, i) {
                                final (icon, label, kind, action) = results[i];
                                return ListTile(
                                  leading: Icon(icon, size: 18),
                                  title: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(kind),
                                  onTap: () => Navigator.pop(d, action),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (mounted && result != null) result();
  }
}
