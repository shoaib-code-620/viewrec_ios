import 'package:flutter/material.dart';
import '../models.dart';
import '../repo.dart';
import '../theme.dart';
import '../widgets.dart';

/// What the review page and the public business page say. Kept on the phone until the website API takes these fields.
class PageDraft {
  static String headline = 'Share your experience';
  static String description = 'Your words help other people decide. It only takes a minute, and you can write or record - whichever feels easier.';
  static int brandColor = 0xFF1FC9A4;
  static bool acceptVideo = true, starRating = true, live = true;

  static String oneLine = '';
  static String city = '', country = '', address = '', phone = '', email = '', trading = '';
  static String category = '';
  static bool showPhone = true, showAddress = true, showEmail = false, listPublicly = true;
}

const pageCategories = [
  'Home & Trades', 'Health & Medical', 'Beauty & Wellness', 'Food & Restaurants', 'Education & Training', 'IT & Software',
  'Marketing & Design', 'Finance & Legal', 'Property & Real Estate', 'Automotive', 'Travel & Events', 'Retail & E-commerce',
  'Construction', 'Logistics & Transport', 'Professional Services', 'Pets & Animals', 'Sports & Fitness', 'Arts & Entertainment',
  'Bars & Nightlife', 'Hotels & Stays', 'Community & Religion', 'Local Services', 'Farming & Agriculture', 'Manufacturing & Industry',
  'Public & Government', 'Media & Publishing', 'Something else',
];

const _brandColors = [0xFF1FC9A4, 0xFF3E94F5, 0xFF7A5CFF, 0xFFE4513F, 0xFFF2A100, 0xFF0B1B3A, 0xFFFF6B5E, 0xFF2F6FE0];

class _SampleNote extends StatelessWidget {
  const _SampleNote();
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: InfoBanner('Saved on this phone for now. It reaches your public page once the website accepts these fields.', icon: Icons.science_outlined),
      );
}

/// Business name, headline, description, website, brand colour and what clients can do.
class ReviewPageEditor extends StatefulWidget {
  const ReviewPageEditor({super.key});
  @override
  State<ReviewPageEditor> createState() => _ReviewPageEditorState();
}

class _ReviewPageEditorState extends State<ReviewPageEditor> {
  final name = TextEditingController(), headline = TextEditingController(text: PageDraft.headline);
  final desc = TextEditingController(text: PageDraft.description), site = TextEditingController();
  int color = PageDraft.brandColor;
  bool acceptVideo = PageDraft.acceptVideo, stars = PageDraft.starRating, live = PageDraft.live;
  BusinessProfile? profile;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    repo.profile().then((p) {
      if (!mounted) return;
      setState(() {
        profile = p;
        name.text = p.name;
        site.text = p.website;
      });
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in [name, headline, desc, site]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (name.text.trim().length < 2) return showMsg(context, 'Please enter your business name');
    setState(() => saving = true);
    try {
      final p = profile;
      if (p != null) {
        p.name = name.text.trim();
        p.website = site.text.trim();
        await repo.saveProfile(p);
      }
      PageDraft.headline = headline.text.trim();
      PageDraft.description = desc.text.trim();
      PageDraft.brandColor = color;
      PageDraft.acceptVideo = acceptVideo;
      PageDraft.starRating = stars;
      PageDraft.live = live;
      if (mounted) {
        showMsg(context, 'Page saved');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) showMsg(context, "Couldn't save. Try again.");
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SubPage('Edit your review page', children: [
        const _SampleNote(),
        const Muted('What your client sees when they open the link.'),
        const SizedBox(height: 12),
        Field('Business name', controller: name),
        Field('Headline', controller: headline, hint: 'Share your experience'),
        Field('Description', controller: desc, lines: 4),
        Field('Your website (optional)', controller: site, hint: 'https://', keyboard: TextInputType.url),
        const Muted('Read once, then cached for 30 days, so AI-written scripts name what you actually do. Nothing is published from it.', size: 12.5),
        const SizedBox(height: 14),
        const Text('Brand colour', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final c in _brandColors)
            GestureDetector(
              onTap: () => setState(() => color = c),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: color == c ? C.text : Colors.transparent, width: 2.5)),
                child: color == c ? const Icon(Icons.check_rounded, color: Colors.white, size: 20) : null,
              ),
            ),
        ]),
        const SectionHeader('What clients can do'),
        const Muted('Disabled options are hidden from the public page entirely.', size: 12.5),
        const SizedBox(height: 6),
        AppCard(
          child: Column(children: [
            SwitchTile('Accept video reviews', acceptVideo, (v) => setState(() => acceptVideo = v), subtitle: 'Clients record in the browser with the words on screen. Turning this off closes the page.'),
            Divider(color: C.border),
            SwitchTile('Star rating', stars, (v) => setState(() => stars = v), subtitle: 'Ask for a 1 to 5 rating alongside the testimonial.'),
            Divider(color: C.border),
            SwitchTile('Page is live', live, (v) => setState(() => live = v), subtitle: 'Turn off to stop accepting new testimonials.'),
          ]),
        ),
        const SizedBox(height: 16),
        AppButton('Save changes', icon: Icons.check_rounded, loading: saving, onTap: _save),
        const SizedBox(height: 80),
      ]);
}

/// The public business page: category, one line, where to find you, what people can see, and listing.
class BusinessPageEditor extends StatefulWidget {
  const BusinessPageEditor({super.key});
  @override
  State<BusinessPageEditor> createState() => _BusinessPageEditorState();
}

class _BusinessPageEditorState extends State<BusinessPageEditor> {
  final one = TextEditingController(text: PageDraft.oneLine), city = TextEditingController(text: PageDraft.city);
  final country = TextEditingController(text: PageDraft.country), address = TextEditingController(text: PageDraft.address);
  final phone = TextEditingController(text: PageDraft.phone), email = TextEditingController(text: PageDraft.email);
  final trading = TextEditingController(text: PageDraft.trading);
  String category = PageDraft.category;
  bool showPhone = PageDraft.showPhone, showAddress = PageDraft.showAddress, showEmail = PageDraft.showEmail, listPublicly = PageDraft.listPublicly;
  BusinessProfile? profile;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    repo.profile().then((p) {
      if (!mounted) return;
      setState(() {
        profile = p;
        if (category.isEmpty) category = pageCategories.contains(p.category) ? p.category : '';
        if (phone.text.isEmpty) phone.text = p.phone;
        if (email.text.isEmpty) email.text = p.email;
        if (one.text.isEmpty) one.text = p.about;
        if (city.text.isEmpty) city.text = p.area;
      });
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in [one, city, country, address, phone, email, trading]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => saving = true);
    try {
      final p = profile;
      if (p != null) {
        p.category = category;
        p.phone = phone.text.trim();
        p.email = email.text.trim();
        p.about = one.text.trim();
        p.area = city.text.trim();
        await repo.saveProfile(p);
      }
      PageDraft.category = category;
      PageDraft.oneLine = one.text.trim();
      PageDraft.city = city.text.trim();
      PageDraft.country = country.text.trim();
      PageDraft.address = address.text.trim();
      PageDraft.phone = phone.text.trim();
      PageDraft.email = email.text.trim();
      PageDraft.trading = trading.text.trim();
      PageDraft.showPhone = showPhone;
      PageDraft.showAddress = showAddress;
      PageDraft.showEmail = showEmail;
      PageDraft.listPublicly = listPublicly;
      if (mounted) {
        showMsg(context, 'Business page saved');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) showMsg(context, "Couldn't save. Try again.");
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SubPage('Edit your business page', children: [
        const _SampleNote(),
        const Text('What you do', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 4),
        const Muted('This is how somebody browsing by trade finds you.', size: 13),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in pageCategories)
            ChoiceChip(
              label: Text(c, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: category == c ? Colors.white : C.text)),
              selected: category == c,
              selectedColor: C.primary,
              backgroundColor: C.surface2,
              showCheckmark: false,
              onSelected: (_) => setState(() => category = c),
            ),
        ]),
        const SizedBox(height: 6),
        Muted(category.isEmpty ? 'Pick a category first. "Plumbing" tells a stranger something. "Home & Trades" barely does.' : 'Chosen: $category', size: 12.5),
        const SizedBox(height: 12),
        Field('One line about the business', controller: one, lines: 2),
        const SectionHeader('Where to find you'),
        Row(children: [
          Expanded(child: Field('City', controller: city)),
          const SizedBox(width: 10),
          Expanded(child: Field('Country', controller: country)),
        ]),
        Field('Address', controller: address),
        Field('Phone', controller: phone, keyboard: TextInputType.phone),
        Field('Email for the public page', controller: email, keyboard: TextInputType.emailAddress, hint: 'Not the address you sign in with'),
        Field('Trading since', controller: trading, hint: '2014', keyboard: TextInputType.number),
        const SectionHeader('What people can see'),
        const Muted('Anything switched off is left out of your public page entirely, not hidden behind a blur.', size: 12.5),
        const SizedBox(height: 6),
        AppCard(
          child: Column(children: [
            SwitchTile('Your phone number', showPhone, (v) => setState(() => showPhone = v), subtitle: phone.text.isEmpty ? 'No number saved above' : phone.text),
            Divider(color: C.border),
            SwitchTile('Your address', showAddress, (v) => setState(() => showAddress = v), subtitle: address.text.isEmpty ? 'No address saved above' : address.text),
            Divider(color: C.border),
            SwitchTile('An email address', showEmail, (v) => setState(() => showEmail = v), subtitle: email.text.isEmpty ? 'Add one above for people to write to' : email.text),
            Divider(color: C.border),
            SwitchTile('List us publicly', listPublicly, (v) => setState(() => listPublicly = v),
                subtitle: 'Turn this off and your page stops being reachable and you drop out of the list. Your reviews are untouched.'),
          ]),
        ),
        const SectionHeader('Your badges'),
        const Muted('These show on your listing and on every page a customer lands on. Each one says what earned it.', size: 12.5),
        const SizedBox(height: 6),
        AppCard(
          child: Column(children: const [
            Tile(icon: Icons.fact_check_rounded, title: 'Documents checked', subtitle: 'Earned when your documents are verified'),
            Tile(icon: Icons.workspace_premium_rounded, title: 'Subscribed', subtitle: 'Earned on a paid plan'),
            Tile(icon: Icons.thumb_up_alt_rounded, title: 'Recommended by ViewRec', subtitle: 'Next: needs 10 more reviews', divider: false),
          ]),
        ),
        const SizedBox(height: 16),
        AppButton('Save', icon: Icons.check_rounded, loading: saving, onTap: _save),
        const SizedBox(height: 80),
      ]);
}
