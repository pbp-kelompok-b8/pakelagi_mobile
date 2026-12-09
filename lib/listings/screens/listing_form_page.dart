import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api_session.dart';
import '../../account/member_gate.dart';
import '../models/listing.dart';
import '../models/listing_input.dart';
import '../services/listing_service.dart';
import '../widgets/listing_image.dart';
import '../widgets/listing_style.dart';
import '../widgets/photo_upload_field.dart';

/// Penjelasan kondisi, sama dengan `CONDITION_OPTIONS` di form web.
const _conditionHints = {
  'Like New': 'Hampir tak terlihat pernah dipakai.',
  'Good': 'Tanda pakai wajar, tanpa cacat.',
  'Fair': 'Ada cacat kecil — sebutkan di deskripsi.',
  'Needs Repair': 'Perlu diperbaiki sebelum dipakai.',
};

/// Form pasang listing baru atau ubah listing (kalau [initial] diisi).
/// Mengembalikan [ListingDetail] hasil simpan lewat `Navigator.pop`.
class ListingFormPage extends StatefulWidget {
  const ListingFormPage({
    super.key,
    required this.service,
    this.initial,
    this.photoPicker = pickCompressedPhoto,
  });

  final ListingService service;
  final ListingDetail? initial;

  /// Pengambil foto untuk upload; test menggantinya dengan foto palsu.
  final PhotoPicker photoPicker;

  @override
  State<ListingFormPage> createState() => _ListingFormPageState();
}

class _ListingFormPageState extends State<ListingFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final ListingInput? _start = widget.initial == null
      ? null
      : ListingInput.fromDetail(widget.initial!);

  late final _title = TextEditingController(text: _start?.title);
  late final _brand = TextEditingController(text: _start?.brand);
  late final _price = TextEditingController(text: _start?.price.toString());
  late final _imageUrl = TextEditingController(text: _start?.imageUrl);
  late final _city = TextEditingController(text: _start?.city);
  late final _description = TextEditingController(text: _start?.description);

  late String? _category = _start?.category;
  late String? _size = _start?.size;
  late String? _condition = _start?.condition;
  late bool _repairable = _start?.isRepairable ?? false;
  late bool _upcycled = _start?.isUpcycled ?? false;
  late bool _local = _start?.isLocallyAvailable ?? true;
  late bool _extends = _start?.extendsClothingLife ?? true;
  late double? _latitude = _start?.latitude;
  late double? _longitude = _start?.longitude;

  late final ApiSession _session = widget.service.session;
  late final int _authenticationRevision;
  bool _invalidated = false;

  bool _saving = false;
  bool _showChoiceErrors = false;
  ApiException? _serverError;

  Timer? _locationDebounce;
  int _locationRequest = 0;
  List<LocationSuggestion> _suggestions = const [];
  String? _locationNote;
  String _attribution = '';
  bool _searchingLocation = false;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    _authenticationRevision = _session.authenticationRevision;
    _session.addListener(_onSessionChanged);
    _previewUrl = _imageUrl.text.trim();
    _imageUrl.addListener(_onImageChanged);
  }

  void _onSessionChanged() {
    if (_invalidated ||
        _authenticationRevision == _session.authenticationRevision) {
      return;
    }
    _locationDebounce?.cancel();
    _locationRequest++;
    setState(() {
      _invalidated = true;
      _saving = false;
      _serverError = null;
      _suggestions = const [];
    });
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    _locationDebounce?.cancel();
    _imageUrl.removeListener(_onImageChanged);
    for (final c in [_title, _brand, _price, _imageUrl, _city, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  String _previewUrl = '';
  void _onImageChanged() {
    final text = _imageUrl.text.trim();
    if (text != _previewUrl) setState(() => _previewUrl = text);
  }

  // ---------- Lokasi ----------

  void _onCityChanged(String text) {
    // Kota diketik manual: koordinat lama tidak lagi cocok.
    _latitude = null;
    _longitude = null;
    _locationDebounce?.cancel();
    final query = text.trim();
    if (query.length < 3) {
      setState(() {
        _suggestions = const [];
        _locationNote = null;
        _searchingLocation = false;
      });
      return;
    }
    _locationDebounce = Timer(
      const Duration(milliseconds: 700),
      () => _searchLocation(query),
    );
  }

  Future<void> _searchLocation(String query) async {
    final request = ++_locationRequest;
    setState(() => _searchingLocation = true);
    try {
      final result = await widget.service.searchLocations(query);
      if (!mounted || request != _locationRequest) return;
      setState(() {
        _searchingLocation = false;
        _suggestions = result.results.take(5).toList();
        _attribution = result.attribution;
        _locationNote = switch (result.status) {
          'ok' when result.results.isEmpty =>
            'Lokasi tidak ditemukan. Kota tetap bisa diisi manual.',
          'short' => 'Ketik minimal beberapa huruf nama kota.',
          'throttled' => 'Pencarian terlalu cepat, tunggu sebentar.',
          'unavailable' =>
            'Pencarian lokasi sedang tidak tersedia. Isi kota manual saja.',
          _ => null,
        };
      });
    } on ApiException catch (e) {
      if (!mounted || request != _locationRequest) return;
      setState(() {
        _searchingLocation = false;
        _suggestions = const [];
        _locationNote = e.message;
      });
    }
  }

  void _pickLocation(LocationSuggestion suggestion) {
    _locationDebounce?.cancel();
    _locationRequest++;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _city.text = suggestion.city.isEmpty ? suggestion.title : suggestion.city;
      _latitude = suggestion.latitude;
      _longitude = suggestion.longitude;
      _suggestions = const [];
      _locationNote = null;
      _searchingLocation = false;
    });
  }

  // ---------- Simpan ----------

  Future<void> _submit() async {
    if (_invalidated ||
        _authenticationRevision != _session.authenticationRevision) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    // Error server lama dibuang dulu supaya validasi lokal tidak terhalang.
    _serverError = null;
    final fieldsOk = _formKey.currentState?.validate() ?? false;
    final choicesOk = _category != null && _size != null && _condition != null;
    setState(() => _showChoiceErrors = !choicesOk);
    if (!fieldsOk || !choicesOk || _saving) {
      _toast('Masih ada isian yang perlu diperbaiki.');
      return;
    }

    final input = ListingInput(
      title: _title.text,
      description: _description.text,
      category: _category!,
      size: _size!,
      condition: _condition!,
      price: int.parse(_price.text.trim()),
      imageUrl: _imageUrl.text,
      city: _city.text,
      brand: _brand.text,
      latitude: _latitude,
      longitude: _longitude,
      isRepairable: _repairable,
      isUpcycled: _upcycled,
      isLocallyAvailable: _local,
      extendsClothingLife: _extends,
    );

    setState(() {
      _saving = true;
      _serverError = null;
    });
    try {
      final saved = _isEdit
          ? await widget.service.update(widget.initial!.id, input)
          : await widget.service.create(input);
      if (!mounted || _invalidated) return;
      Navigator.of(context).pop(saved);
    } on ApiException catch (e) {
      if (!mounted || (_invalidated && !_session.sessionExpired)) return;
      setState(() => _saving = false);
      if (showMemberAccessRecovery(
        context,
        _session,
        e,
        onReady: () async {
          if (mounted) Navigator.of(context).pop();
        },
      )) {
        setState(() => _invalidated = true);
        return;
      }
      if (_invalidated) return;
      setState(() => _serverError = e);
      // Error per field ditampilkan lewat validator, jadi validasi ulang.
      _formKey.currentState?.validate();
      _toast(e.message);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  String? _server(String field) => _serverError?.fieldError(field);

  // ---------- Validator lokal (cek awal; backend tetap memvalidasi) ----------

  String? _validateTitle(String? value) {
    final text = value?.trim() ?? '';
    if (text.length < 5) return 'Judul minimal 5 karakter.';
    if (text.length > 120) return 'Judul maksimal 120 karakter.';
    return _server('title');
  }

  String? _validatePrice(String? value) {
    final price = int.tryParse(value?.trim() ?? '');
    if (price == null) return 'Isi harga dalam rupiah.';
    if (price > ListingChoices.maxPrice) return 'Harga maksimal Rp100.000.000.';
    return _server('price');
  }

  String? _validateImage(String? value) {
    final uri = Uri.tryParse(value?.trim() ?? '');
    final ok =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    if (!ok) return 'Masukkan URL gambar yang diawali http:// atau https://';
    return _server('image_url');
  }

  String? _required(String? value, String field, String message) {
    if ((value?.trim() ?? '').isEmpty) return message;
    return _server(field);
  }

  // ---------- Tampilan ----------

  @override
  Widget build(BuildContext context) {
    if (_invalidated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Sesi berubah')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Sesi berubah. Buka formulir baru untuk melanjutkan.'),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Kembali'),
              ),
            ],
          ),
        ),
      );
    }
    final general = _serverError?.message;
    return PopScope<Object?>(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEdit ? 'Ubah Listing' : 'Pasang Listing Baru'),
          backgroundColor: const Color(0xFFFBF8F3),
          surfaceTintColor: Colors.transparent,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Form(
                key: _formKey,
                // Bukan ListView: field di luar layar harus tetap hidup supaya
                // pesan error dari server tidak hilang saat di-scroll.
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (general != null) _banner(general),
                      _label('Foto'),
                      _imagePreview(),
                      const SizedBox(height: 10),
                      PhotoUploadField(
                        service: widget.service,
                        picker: widget.photoPicker,
                        onUploaded: (url) => _imageUrl.text = url,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _imageUrl,
                        keyboardType: TextInputType.url,
                        decoration: _decoration(
                          'URL gambar',
                          hint: 'https://...',
                        ),
                        validator: _validateImage,
                      ),
                      _label('Detail barang'),
                      TextFormField(
                        controller: _title,
                        maxLength: 120,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: _decoration(
                          'Judul',
                          hint: 'mis. Kemeja flanel kotak merah',
                        ),
                        validator: _validateTitle,
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _brand,
                        maxLength: 80,
                        decoration: _decoration('Brand (opsional)'),
                        validator: (_) => _server('brand'),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _price,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(9),
                        ],
                        decoration: _decoration('Harga', prefix: 'Rp '),
                        validator: _validatePrice,
                      ),
                      _label('Kategori'),
                      _choiceChips(
                        ListingChoices.categories,
                        _category,
                        (v) => setState(() => _category = v),
                        error: _choiceError(
                          _category,
                          'category',
                          'Pilih kategori.',
                        ),
                      ),
                      _label('Ukuran'),
                      _choiceChips(
                        ListingChoices.sizes,
                        _size,
                        (v) => setState(() => _size = v),
                        error: _choiceError(_size, 'size', 'Pilih ukuran.'),
                      ),
                      _label('Kondisi'),
                      _conditionOptions(),
                      _label('Lokasi'),
                      _cityField(),
                      _label('Keberlanjutan'),
                      _switch(
                        'Bisa diperbaiki',
                        _repairable,
                        (v) => _repairable = v,
                      ),
                      _switch('Upcycled', _upcycled, (v) => _upcycled = v),
                      _switch('Tersedia lokal', _local, (v) => _local = v),
                      _switch(
                        'Memperpanjang usia pakaian',
                        _extends,
                        (v) => _extends = v,
                      ),
                      _label('Deskripsi'),
                      TextFormField(
                        controller: _description,
                        minLines: 4,
                        maxLines: 8,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: _decoration(
                          'Ceritakan kondisi, bahan, dan ukuran detail',
                          alignLabel: true,
                        ),
                        validator: (v) => _required(
                          v,
                          'description',
                          'Deskripsi wajib diisi.',
                        ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: ListingColors.brand,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        onPressed: _saving ? null : _submit,
                        child: _saving
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _isEdit
                                    ? 'Simpan perubahan'
                                    : 'Terbitkan listing',
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String? _choiceError(String? value, String field, String message) {
    if (_showChoiceErrors && value == null) return message;
    return _server(field);
  }

  Widget _banner(String message) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFF7E4E1),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(Icons.error_outline_rounded, color: Color(0xFF9A2E22)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: Color(0xFF9A2E22)),
          ),
        ),
      ],
    ),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    ),
  );

  Widget _imagePreview() => Center(
    child: SizedBox(
      width: 150,
      child: AspectRatio(
        aspectRatio: 0.8,
        child: ListingImage(url: _previewUrl),
      ),
    ),
  );

  InputDecoration _decoration(
    String label, {
    String? hint,
    String? prefix,
    bool alignLabel = false,
  }) => InputDecoration(
    labelText: label,
    hintText: hint,
    prefixText: prefix,
    alignLabelWithHint: alignLabel,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: ListingColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: ListingColors.border),
    ),
  );

  Widget _choiceChips(
    List<String> options,
    String? selected,
    ValueChanged<String> onSelected, {
    String? error,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final option in options)
            ChoiceChip(
              label: Text(option),
              selected: selected == option,
              showCheckmark: false,
              selectedColor: ListingColors.ink,
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: selected == option ? Colors.white : ListingColors.ink,
              ),
              side: BorderSide(
                color: selected == option
                    ? ListingColors.ink
                    : ListingColors.border,
              ),
              shape: const StadiumBorder(),
              onSelected: (_) => onSelected(option),
            ),
        ],
      ),
      if (error != null) _errorText(error),
    ],
  );

  Widget _errorText(String text) => Padding(
    padding: const EdgeInsets.only(top: 6, left: 4),
    child: Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.error,
        fontSize: 12,
      ),
    ),
  );

  Widget _conditionOptions() {
    final error = _choiceError(_condition, 'condition', 'Pilih kondisi.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final option in ListingChoices.conditions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: _condition == option
                  ? ListingColors.brandSoft
                  : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: _condition == option
                      ? ListingColors.brand
                      : ListingColors.border,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => setState(() => _condition = option),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _condition == option
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        size: 20,
                        color: _condition == option
                            ? ListingColors.brand
                            : ListingColors.subtle,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              option,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              _conditionHints[option] ?? '',
                              style: const TextStyle(
                                fontSize: 12,
                                color: ListingColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (error != null) _errorText(error),
      ],
    );
  }

  Widget _cityField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextFormField(
        controller: _city,
        maxLength: 100,
        onChanged: _onCityChanged,
        decoration:
            _decoration(
              'Kota atau area umum',
              hint: 'mis. Depok — bukan alamat rumah',
            ).copyWith(
              suffixIcon: _searchingLocation
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : (_latitude != null
                        ? const Tooltip(
                            message: 'Lokasi dari saran',
                            child: Icon(
                              Icons.place_rounded,
                              color: ListingColors.green,
                            ),
                          )
                        : null),
            ),
        validator: (v) => _required(v, 'city', 'Kota wajib diisi.'),
      ),
      if (_suggestions.isNotEmpty)
        // Material (bukan Container berwarna) supaya efek tap ListTile terlihat.
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: ListingColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final s in _suggestions)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.place_outlined),
                  title: Text(s.title),
                  subtitle: s.subtitle.isEmpty ? null : Text(s.subtitle),
                  onTap: () => _pickLocation(s),
                ),
              if (_attribution.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Text(
                    _attribution,
                    style: const TextStyle(
                      fontSize: 11,
                      color: ListingColors.subtle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      if (_locationNote != null)
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 4),
          child: Text(
            _locationNote!,
            style: const TextStyle(fontSize: 12, color: ListingColors.muted),
          ),
        ),
    ],
  );

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: const TextStyle(fontSize: 14)),
        value: value,
        activeTrackColor: ListingColors.green,
        onChanged: (v) => setState(() => onChanged(v)),
      );
}
