import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/listing.dart';
import '../models/listing_filter.dart';
import 'listing_style.dart';

/// Buka bottom sheet filter. Mengembalikan filter baru, atau `null` kalau
/// ditutup tanpa menekan "Terapkan".
Future<ListingFilter?> showListingFilterSheet(
  BuildContext context,
  ListingFilter current,
) => showModalBottomSheet<ListingFilter>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  backgroundColor: const Color(0xFFFBF8F3),
  builder: (_) => ListingFilterSheet(initial: current),
);

class ListingFilterSheet extends StatefulWidget {
  const ListingFilterSheet({super.key, required this.initial});

  final ListingFilter initial;

  @override
  State<ListingFilterSheet> createState() => _ListingFilterSheetState();
}

class _ListingFilterSheetState extends State<ListingFilterSheet> {
  late Set<String> _sizes = {...widget.initial.sizes};
  late Set<String> _conditions = {...widget.initial.conditions};
  late Set<String> _tags = {...widget.initial.tags};
  late ListingSort _sort = widget.initial.sort;
  late final _priceMin = TextEditingController(
    text: widget.initial.priceMin?.toString() ?? '',
  );
  late final _priceMax = TextEditingController(
    text: widget.initial.priceMax?.toString() ?? '',
  );
  late final _city = TextEditingController(text: widget.initial.city);

  @override
  void dispose() {
    _priceMin.dispose();
    _priceMax.dispose();
    _city.dispose();
    super.dispose();
  }

  int? _parsePrice(String text) {
    final value = int.tryParse(text.trim());
    if (value == null) return null;
    return value.clamp(0, ListingChoices.maxPrice);
  }

  void _reset() => setState(() {
    _sizes = {};
    _conditions = {};
    _tags = {};
    _sort = ListingSort.terbaru;
    _priceMin.clear();
    _priceMax.clear();
    _city.clear();
  });

  void _apply() {
    var min = _parsePrice(_priceMin.text);
    var max = _parsePrice(_priceMax.text);
    // Sama seperti backend: kalau terbalik, tukar saja.
    if (min != null && max != null && min > max) (min, max) = (max, min);
    Navigator.of(context).pop(
      widget.initial.copyWith(
        sizes: _sizes,
        conditions: _conditions,
        tags: _tags,
        sort: _sort,
        priceMin: () => min,
        priceMax: () => max,
        city: _city.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Filter katalog',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(onPressed: _reset, child: const Text('Reset')),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _section('Urutkan'),
                  _chips(
                    [for (final s in ListingSort.values) s.label],
                    selected: (label) => _sort.label == label,
                    onTap: (label) => setState(
                      () => _sort = ListingSort.values.firstWhere(
                        (s) => s.label == label,
                      ),
                    ),
                  ),
                  _section('Ukuran'),
                  _chips(
                    ListingChoices.sizes,
                    selected: _sizes.contains,
                    onTap: (v) => setState(() => _toggle(_sizes, v)),
                  ),
                  _section('Kondisi'),
                  _chips(
                    ListingChoices.conditions,
                    selected: _conditions.contains,
                    onTap: (v) => setState(() => _toggle(_conditions, v)),
                  ),
                  _section('Harga (Rp)'),
                  Row(
                    children: [
                      Expanded(child: _priceField(_priceMin, 'Minimum')),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text('–'),
                      ),
                      Expanded(child: _priceField(_priceMax, 'Maksimum')),
                    ],
                  ),
                  _section('Kota'),
                  TextField(
                    controller: _city,
                    textInputAction: TextInputAction.done,
                    decoration: _decoration(
                      'Nama kota persis, mis. Kota Depok, Jawa Barat',
                    ),
                  ),
                  _section('Keberlanjutan'),
                  _chips(
                    ListingTag.labels.values.toList(),
                    selected: (label) => _tags.contains(_tagKey(label)),
                    onTap: (label) =>
                        setState(() => _toggle(_tags, _tagKey(label))),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: ListingColors.ink,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _apply,
                  child: const Text('Terapkan'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _tagKey(String label) =>
      ListingTag.labels.entries.firstWhere((e) => e.value == label).key;

  static void _toggle(Set<String> set, String value) =>
      set.contains(value) ? set.remove(value) : set.add(value);

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(
      title,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
    ),
  );

  Widget _chips(
    List<String> options, {
    required bool Function(String) selected,
    required void Function(String) onTap,
  }) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final option in options)
        FilterChip(
          label: Text(option),
          selected: selected(option),
          showCheckmark: false,
          selectedColor: ListingColors.ink,
          labelStyle: TextStyle(
            color: selected(option) ? Colors.white : ListingColors.ink,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
          backgroundColor: Colors.white,
          side: BorderSide(
            color: selected(option) ? ListingColors.ink : ListingColors.border,
          ),
          shape: const StadiumBorder(),
          onSelected: (_) => onTap(option),
        ),
    ],
  );

  Widget _priceField(TextEditingController controller, String hint) =>
      TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(9),
        ],
        decoration: _decoration(hint),
      );

  InputDecoration _decoration(String hint) => InputDecoration(
    hintText: hint,
    isDense: true,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: ListingColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: ListingColors.border),
    ),
  );
}
