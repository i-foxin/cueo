import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'theme.dart';

const _email = 'ansil@westgateithub.co.in';
const _site = 'cueo.westgateithub.com';

class SiteHelp extends StatelessWidget {
  const SiteHelp({super.key});

  Future<void> _open(BuildContext context, Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // The device may have no app registered for this link.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: SelectableText('Open this address yourself: $uri')),
    );
  }

  Widget _tip(IconData icon, String title, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
                color: cueSurface, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 20, color: cueSky)),
        const SizedBox(width: 14),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(text, style: const TextStyle(color: cueDim, height: 1.4)),
        ])),
      ]));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Help and privacy')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Padding(
                padding: const EdgeInsets.only(bottom: 22),
                child: Row(children: [
                  ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset('assets/studio-mark.png',
                          width: 46, height: 46, excludeFromSemantics: true)),
                  const SizedBox(width: 14),
                  const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Cueo Teleprompter',
                            style: TextStyle(
                                fontSize: 19, fontWeight: FontWeight.w800)),
                        Text('Read naturally. Record confidently.',
                            style: TextStyle(color: cueDim)),
                      ]),
                ])),
            _tip(Icons.mic_rounded, 'Voice follow',
                'Start reading and the script keeps up with you, lighting up each word. It waits when you pause. If it loses you, drag the script to where you are.'),
            _tip(Icons.notes_rounded, 'Notes in the script',
                'Text in [square brackets] is a note to yourself. It is shown in a different colour and Cueo never waits for you to say it.'),
            _tip(Icons.record_voice_over_rounded, 'Rehearse',
                'Practise without recording. Cueo times you and shows your reading pace, which you can then use as the Auto scroll speed.'),
            _tip(Icons.video_library_rounded, 'Your takes',
                'Recordings are kept inside Cueo on this phone. Use Save to Photos or Share to keep a copy elsewhere before you delete the app.'),
            _tip(Icons.lock_outline_rounded, 'Privacy',
                'Scripts and videos stay on your phone. Voice follow uses your phone’s speech recognition, which on some phones sends audio to Apple or Google to turn it into text.'),
            const Divider(color: cueLine),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Privacy policy'),
              trailing: const Icon(Icons.open_in_new_rounded, size: 18),
              onTap: () => _open(context, Uri.https(_site, '/privacy/')),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.help_outline_rounded),
              title: const Text('Support guide'),
              trailing: const Icon(Icons.open_in_new_rounded, size: 18),
              onTap: () => _open(context, Uri.https(_site, '/support/')),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.mail_outline_rounded),
              title: const Text('Email support'),
              subtitle: const SelectableText(_email),
              onTap: () => _open(context, Uri(scheme: 'mailto', path: _email)),
            ),
          ],
        ),
      );
}
