import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0xFF0A3A2C),
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const QuranApp());
}

class SurahInfo {
  final int number;
  final String name;
  final int verses;
  final String type;
  final int startPage;

  const SurahInfo({
    required this.number,
    required this.name,
    required this.verses,
    required this.type,
    required this.startPage,
  });

  factory SurahInfo.fromJson(Map<String, dynamic> json) => SurahInfo(
        number: json['number'] as int,
        name: json['name'] as String,
        verses: json['verses'] as int,
        type: json['type'] as String,
        startPage: json['startPage'] as int,
      );
}

class VerseItem {
  final int surah;
  final int verse;
  final String text;

  const VerseItem({
    required this.surah,
    required this.verse,
    required this.text,
  });

  factory VerseItem.fromJson(Map<String, dynamic> json) => VerseItem(
        surah: json['surah'] as int,
        verse: json['verse'] as int,
        text: json['text'] as String,
      );
}

class QuranApp extends StatelessWidget {
  const QuranApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'قرآن كريم',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F4C3A),
          primary: const Color(0xFF0F4C3A),
          surface: const Color(0xFFFAF3E0),
        ),
        scaffoldBackgroundColor: const Color(0xFFFAF3E0),
      ),
      home: const MushafHomePage(),
    );
  }
}

class MushafHomePage extends StatefulWidget {
  const MushafHomePage({super.key});

  @override
  State<MushafHomePage> createState() => _MushafHomePageState();
}

class _MushafHomePageState extends State<MushafHomePage> {
  static const int _totalPages = 604;
  static const String _whatsappUrl = 'https://wa.me/967773332124';
  static const String _instagramUrl =
      'https://www.instagram.com/sjn5t?gwpx=OTA0N2N1c250dGU3';

  static const Color _primaryDark = Color(0xFF0A3A2C);
  static const Color _primaryGreen = Color(0xFF0F4C3A);
  static const Color _pageBg = Color(0xFFFAF3E0);
  static const Color _borderGold = Color(0xFFC5A869);

  late final PageController _pageController;
  List<SurahInfo> _surahs = [];
  Map<String, List<VerseItem>> _pagesVerses = {};
  int _currentPage = 1;
  int? _bookmarkedPage;
  double _fontSize = 22.0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _initData();
  }

  Future<void> _initData() async {
    try {
      final surahsRaw = await rootBundle.loadString('assets/data/surahs.json');
      final surahsDecoded = jsonDecode(surahsRaw) as List<dynamic>;
      final surahs = surahsDecoded
          .map((e) => SurahInfo.fromJson(e as Map<String, dynamic>))
          .toList();

      Map<String, List<VerseItem>> pagesMap = {};
      try {
        final pagesRaw =
            await rootBundle.loadString('assets/data/quran_pages.json');
        final pagesDecoded = jsonDecode(pagesRaw) as Map<String, dynamic>;
        pagesDecoded.forEach((key, value) {
          final list = (value as List<dynamic>)
              .map((e) => VerseItem.fromJson(e as Map<String, dynamic>))
              .toList();
          pagesMap[key] = list;
        });
      } catch (_) {
        pagesMap = {};
      }

      final prefs = await SharedPreferences.getInstance();
      final lastPage = prefs.getInt('last_page') ?? 1;
      final bookmark = prefs.getInt('bookmark_page');
      final fontSize = prefs.getDouble('font_size') ?? 22.0;

      if (!mounted) return;
      setState(() {
        _surahs = surahs;
        _pagesVerses = pagesMap;
        _currentPage = lastPage.clamp(1, _totalPages);
        _bookmarkedPage = bookmark;
        _fontSize = fontSize.clamp(16.0, 34.0);
        _isLoading = false;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(_currentPage - 1);
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveLastPage(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_page', page);
  }

  Future<void> _toggleBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    if (_bookmarkedPage == _currentPage) {
      await prefs.remove('bookmark_page');
      setState(() => _bookmarkedPage = null);
      _showMessage('تمت إزالة العلامة المرجعية');
    } else {
      await prefs.setInt('bookmark_page', _currentPage);
      setState(() => _bookmarkedPage = _currentPage);
      _showMessage('تم حفظ العلامة المرجعية عند صفحة $_currentPage');
    }
  }

  void _goToPage(int page) {
    final target = page.clamp(1, _totalPages);
    if (_pageController.hasClients) {
      _pageController.jumpToPage(target - 1);
    }
    setState(() => _currentPage = target);
    _saveLastPage(target);
  }

  int _juzForPage(int page) => (((page - 1) ~/ 20) + 1).clamp(1, 30);

  SurahInfo? _currentSurahForPage(int page) {
    if (_surahs.isEmpty) return null;
    SurahInfo current = _surahs.first;
    for (final s in _surahs) {
      if (s.startPage <= page) {
        current = s;
      } else {
        break;
      }
    }
    return current;
  }

  Future<void> _openExternalUrl(String urlString, String label) async {
    try {
      final uri = Uri.parse(urlString);
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      if (!launched) {
        _showMessage('تعذّر فتح $label، تأكد من الاتصال بالإنترنت');
      }
    } catch (_) {
      if (!mounted) return;
      _showMessage('تعذّر فتح $label');
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text, textAlign: TextAlign.center),
        backgroundColor: _primaryGreen,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showSurahIndex() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _pageBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollController) {
            return Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _borderGold,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'فهرس السور (114 سورة)',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: _primaryDark,
                        ),
                      ),
                      if (_bookmarkedPage != null)
                        TextButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _goToPage(_bookmarkedPage!);
                          },
                          icon: const Icon(Icons.bookmark, size: 18),
                          label: Text('صفحة $_bookmarkedPage'),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    itemCount: _surahs.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    itemBuilder: (_, index) {
                      final s = _surahs[index];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: _primaryGreen,
                          foregroundColor: Colors.white,
                          radius: 18,
                          child: Text(
                            '${s.number}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        title: Text(
                          'سورة ${s.name}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _primaryDark,
                          ),
                        ),
                        subtitle: Text(
                          '${s.type} • ${s.verses} آية',
                          style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                        ),
                        trailing: Text(
                          'ص ${s.startPage}',
                          style: const TextStyle(
                            color: _primaryGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          _goToPage(s.startPage);
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showSearchSheet() {
    final controller = TextEditingController();
    List<Map<String, dynamic>> results = [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _pageBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            void runSearch(String query) {
              final q = query.trim();
              if (q.length < 2) {
                setModalState(() => results = []);
                return;
              }
              final List<Map<String, dynamic>> found = [];
              _pagesVerses.forEach((pageKey, verses) {
                final pageNum = int.tryParse(pageKey) ?? 1;
                for (final v in verses) {
                  if (v.text.contains(q)) {
                    found.add({
                      'page': pageNum,
                      'surah': v.surah,
                      'verse': v.verse,
                      'text': v.text,
                    });
                    if (found.length >= 60) return;
                  }
                }
              });
              setModalState(() => results = found);
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                top: 12,
                left: 16,
                right: 16,
              ),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.72,
                child: Column(
                  children: [
                    TextField(
                      controller: controller,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'ابحث في الآيات المحفوظة...',
                        prefixIcon: const Icon(Icons.search, color: _primaryGreen),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _borderGold),
                        ),
                      ),
                      onChanged: runSearch,
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: results.isEmpty
                          ? Center(
                              child: Text(
                                controller.text.trim().length < 2
                                    ? 'اكتب حرفين أو أكثر للبحث'
                                    : 'لا توجد نتائج في الصفحات المتوفرة',
                                style: TextStyle(color: Colors.grey.shade700),
                              ),
                            )
                          : ListView.separated(
                              itemCount: results.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final item = results[i];
                                final surahNum = item['surah'] as int;
                                final surahName = _surahs
                                    .firstWhere(
                                      (s) => s.number == surahNum,
                                      orElse: () => const SurahInfo(
                                        number: 1,
                                        name: 'الفاتحة',
                                        verses: 7,
                                        type: 'مكية',
                                        startPage: 1,
                                      ),
                                    )
                                    .name;
                                return ListTile(
                                  title: Text(
                                    item['text'] as String,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    'سورة $surahName • آية ${item['verse']} • صفحة ${item['page']}',
                                    style: const TextStyle(color: _primaryGreen, fontSize: 12),
                                  ),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    _goToPage(item['page'] as int);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showFontSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _pageBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'حجم خط المصحف',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: _primaryDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Slider(
                    value: _fontSize,
                    min: 16,
                    max: 34,
                    activeColor: _primaryGreen,
                    onChanged: (v) async {
                      setModalState(() => _fontSize = v);
                      setState(() => _fontSize = v);
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setDouble('font_size', v);
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPageFrame(int pageNumber) {
    final verses = _pagesVerses['$pageNumber'] ?? const <VerseItem>[];
    final surah = _currentSurahForPage(pageNumber);
    final juz = _juzForPage(pageNumber);

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFDF8EC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderGold, width: 1.6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'الجزء $juz',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: _primaryDark),
                ),
                Text(
                  surah != null ? 'سورة ${surah.name}' : 'صفحة $pageNumber',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: _primaryGreen),
                ),
                Text(
                  'صفحة $pageNumber',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: _primaryDark),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _borderGold),
          Expanded(
            child: verses.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.menu_book_rounded, size: 48, color: _borderGold),
                          const SizedBox(height: 10),
                          Text(
                            'صفحة $pageNumber من 604',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: _primaryDark,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'أضف نصوص هذه الصفحة في assets/data/quran_pages.json لعرض الآيات كاملة بدون إنترنت.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: RichText(
                      textAlign: TextAlign.justify,
                      textDirection: TextDirection.rtl,
                      text: TextSpan(
                        children: verses
                            .map(
                              (v) => TextSpan(
                                text: '${v.text} ﴿${v.verse}﴾ ',
                                style: TextStyle(
                                  fontSize: _fontSize,
                                  height: 1.95,
                                  color: const Color(0xFF1F1A12),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isBookmarked = _bookmarkedPage == _currentPage;
    final juz = _juzForPage(_currentPage);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: _primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'فهرس السور',
          icon: const Icon(Icons.menu_book_rounded),
          onPressed: _showSurahIndex,
        ),
        title: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('قرآن كريم', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            Text('تطوير وبرمجة BASHAR', style: TextStyle(fontSize: 11, color: Color(0xFFD5E6DF))),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'حجم الخط',
            icon: const Icon(Icons.format_size_rounded),
            onPressed: _showFontSettings,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _primaryGreen))
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  color: _primaryGreen,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'مصحف المدينة المنورة • بدون إنترنت • جزء $juz',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFFF3E6C4), fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$_totalPages / $_currentPage',
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _totalPages,
                    onPageChanged: (index) {
                      final page = index + 1;
                      setState(() => _currentPage = page);
                      _saveLastPage(page);
                    },
                    itemBuilder: (_, index) => _buildPageFrame(index + 1),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Colors.grey.shade300)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: 'بحث',
                                icon: const Icon(Icons.search, color: _primaryDark),
                                onPressed: _showSearchSheet,
                              ),
                              IconButton(
                                tooltip: 'علامة مرجعية',
                                icon: Icon(
                                  isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                                  color: isBookmarked ? _borderGold : _primaryDark,
                                ),
                                onPressed: _toggleBookmark,
                              ),
                              IconButton(
                                tooltip: 'الصفحة السابقة',
                                icon: const Icon(Icons.chevron_right, color: _primaryDark),
                                onPressed: _currentPage > 1 ? () => _goToPage(_currentPage - 1) : null,
                              ),
                              Expanded(
                                child: Slider(
                                  value: _currentPage.toDouble(),
                                  min: 1,
                                  max: _totalPages.toDouble(),
                                  activeColor: _primaryGreen,
                                  inactiveColor: const Color(0xFFDCE5E1),
                                  onChanged: (v) => _goToPage(v.round()),
                                ),
                              ),
                              IconButton(
                                tooltip: 'الصفحة التالية',
                                icon: const Icon(Icons.chevron_left, color: _primaryDark),
                                onPressed: _currentPage < _totalPages ? () => _goToPage(_currentPage + 1) : null,
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _openExternalUrl(_whatsappUrl, 'واتساب'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF128C7E),
                                    side: const BorderSide(color: Color(0xFF128C7E)),
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  icon: const Icon(Icons.chat_rounded, size: 18),
                                  label: const Text('واتساب', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _openExternalUrl(_instagramUrl, 'إنستغرام'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFC13584),
                                    side: const BorderSide(color: Color(0xFFC13584)),
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  icon: const Icon(Icons.camera_alt_rounded, size: 18),
                                  label: const Text('إنستغرام', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
