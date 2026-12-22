import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

/// An operator reviews requests. The app has no administrative credentials.
Future<void> accountRequest(BuildContext context, SupabaseClient db) async {
  final owner = db.auth.currentUser?.id;
  if (owner == null) return;
  final table = db.from('account_deletion_requests');
  Future<void> status(String message) async {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Account deletion'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  try {
    final pending =
        await table.select('owner').eq('owner', owner).maybeSingle() != null;
    if (!context.mounted || owner != db.auth.currentUser?.id) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          pending ? 'Deletion requested' : 'Request account deletion?',
        ),
        content: Text(
          pending
              ? 'Your request is waiting for review. You can withdraw it before processing.'
              : 'An administrator will review your request to permanently delete your account and associated cloud data. Export your records first. Local copies must be removed separately.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Back'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(pending ? 'Withdraw request' : 'Request deletion'),
          ),
        ],
      ),
    );
    if (accepted != true || owner != db.auth.currentUser?.id) return;
    if (pending) {
      await table.delete().eq('owner', owner).select('owner').single();
    } else {
      await table.insert({'owner': owner});
    }
    await status(
      pending
          ? 'Request withdrawn.'
          : 'Request submitted for administrator review.',
    );
  } catch (_) {
    await status(
      'Could not verify your request. Check your connection and contact the account administrator.',
    );
  }
}
