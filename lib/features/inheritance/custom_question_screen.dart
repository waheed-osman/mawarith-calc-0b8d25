import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class _SavedQuestion {
  final String id;
  final String category;
  final String question;
  final String contextSummary;
  final String? answer;
  final String createdAt;

  _SavedQuestion({
    required this.id,
    required this.category,
    required this.question,
    required this.contextSummary,
    this.answer,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'question': question,
        'contextSummary': contextSummary,
        'answer': answer,
        'createdAt': createdAt,
      };

  factory _SavedQuestion.fromJson(Map<String, dynamic> j) => _SavedQuestion(
        id: (j['id'] ?? '').toString(),
        category: (j['category'] ?? 'أخرى').toString(),
        question: (j['question'] ?? '').toString(),
        contextSummary: (j['contextSummary'] ?? '').toString(),
        answer: j['answer']?.toString(),
        createdAt: (j['createdAt'] ?? '').toString(),
      );
}

class CustomQuestionScreen extends StatefulWidget {
  final String initialContext;
  final String? initialCategory;
  final String? initialQuestion;

  const CustomQuestionScreen({
    super.key,
    this.initialContext = '',
    this.initialCategory,
    this.initialQuestion,
  });

  @override
  State<CustomQuestionScreen> createState() => _CustomQuestionScreenState();
}

class _CustomQuestionScreenState extends State<CustomQuestionScreen> {
  static const _prefsQuestionsKey = 'mawarith_saved_questions_v1';
  static const _prefsApiKey = 'mawarith_gemini_api_key';

  static const _categories = <String>[
    'وصية واجبة',
    'مقاسمة الجد مع الإخوة',
    'مناسخات',
    'ذوو أرحام',
    'حمل أو مفقود',
    'موانع إرث',
    'ديون وتجهيز ووصية',
    'أخرى',
  ];

  final _questionCtrl = TextEditingController();
  late String _category;
  bool _includeContext = true;
  bool _loadingAi = false;
  String? _aiAnswer;
  String? _aiError;
  String _apiKey = '';
  List<_SavedQuestion> _saved = [];

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory != null && _categories.contains(widget.initialCategory)
        ? widget.initialCategory!
        : 'أخرى';
    if (widget.initialQuestion != null && widget.initialQuestion!.trim().isNotEmpty) {
      _questionCtrl.text = widget.initialQuestion!;
    }
    _includeContext = widget.initialContext.trim().isNotEmpty;
    _loadPrefs();
  }

  @override
  void dispose() {
    _questionCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getString(_prefsApiKey) ?? '';
    final rawList = prefs.getStringList(_prefsQuestionsKey) ?? [];
    final items = <_SavedQuestion>[];
    for (final raw in rawList) {
      try {
        items.add(_SavedQuestion.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _apiKey = key;
      _saved = items;
    });
  }

  Future<void> _saveQuestionsList() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _prefsQuestionsKey,
      _saved.map((e) => jsonEncode(e.toJson())).toList(),
    );
  }

  Future<void> _openApiKeyDialog() async {
    final ctrl = TextEditingController(text: _apiKey);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مفتاح المساعد الذكي (اختياري)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'أدخل مفتاح Gemini API الخاص بك لتفعيل الإجابة الفورية على الأسئلة غير الواردة في الحاسبة. يُحفظ المفتاح على جهازك فقط. ويمكنك حفظ الأسئلة ونسخها بدون مفتاح.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Gemini API Key',
                hintText: 'AIza...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('حفظ')),
        ],
      ),
    );
    ctrl.dispose();
    if (res == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsApiKey, res);
    if (!mounted) return;
    setState(() => _apiKey = res);
    _snack(res.isEmpty ? 'تم مسح المفتاح.' : 'تم حفظ المفتاح على جهازك.');
  }

  String _composeFullText() {
    final q = _questionCtrl.text.trim();
    final ctx = (_includeContext && widget.initialContext.trim().isNotEmpty)
        ? '\n\nبيانات الحالة المدخلة في الحاسبة:\n${widget.initialContext.trim()}'
        : '';
    return 'تصنيف المسألة: $_category\nالسؤال:\n$q$ctx';
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _snack('تم نسخ النص.');
  }

  Future<void> _saveCurrentQuestion() async {
    final q = _questionCtrl.text.trim();
    if (q.isEmpty) {
      _snack('اكتب السؤال أولًا قبل الحفظ.');
      return;
    }
    final now = DateTime.now();
    final dateStr =
        '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final item = _SavedQuestion(
      id: now.microsecondsSinceEpoch.toString(),
      category: _category,
      question: q,
      contextSummary: _includeContext ? widget.initialContext.trim() : '',
      answer: _aiAnswer,
      createdAt: dateStr,
    );
    setState(() => _saved.insert(0, item));
    await _saveQuestionsList();
    if (!mounted) return;
    _snack('تم حفظ السؤال في القائمة.');
  }

  Future<void> _deleteSaved(String id) async {
    setState(() => _saved.removeWhere((e) => e.id == id));
    await _saveQuestionsList();
  }

  Future<void> _askAi() async {
    final q = _questionCtrl.text.trim();
    if (q.isEmpty) {
      _snack('اكتب السؤال أو وصف الحالة أولًا.');
      return;
    }
    if (_apiKey.trim().isEmpty) {
      await _openApiKeyDialog();
      if (_apiKey.trim().isEmpty) return;
    }
    setState(() {
      _loadingAi = true;
      _aiError = null;
      _aiAnswer = null;
    });
    final prompt =
        'أنت مساعد قانوني وشرعي متخصص في المواريث المصرية.\n'
        'أجب باللغة العربية الواضحة والمنظمة وفق قانون المواريث المصري رقم 77 لسنة 1943 '
        'وقانون الوصية الواجبة رقم 71 لسنة 1946 والفقه الإسلامي المعمول به في المحاكم المصرية.\n'
        'اذكر خطوات الحل والكسور والنسب وسبب كل نصيب أو حجب، واختم بتنبيه مختصر بضرورة المراجعة الرسمية قبل الاعتماد القضائي.\n\n'
        '${_composeFullText()}';
    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=${_apiKey.trim()}',
      );
      final resp = await http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': prompt}
                  ]
                }
              ],
            }),
          )
          .timeout(const Duration(seconds: 35));
      if (resp.statusCode != 200) {
        setState(() {
          _aiError = 'تعذر الحصول على رد (رمز ${resp.statusCode}). تأكد من صحة المفتاح والاتصال بالإنترنت.';
        });
        return;
      }
      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      final candidates = body['candidates'] as List?;
      final text = candidates != null && candidates.isNotEmpty
          ? (candidates.first['content']?['parts']?[0]?['text']?.toString() ?? '')
          : '';
      if (text.trim().isEmpty) {
        setState(() => _aiError = 'لم يرجع المساعد الذكي نصًا. جرّب صياغة السؤال بشكل أوضح.');
        return;
      }
      setState(() => _aiAnswer = text.trim());
    } catch (_) {
      setState(() => _aiError = 'حدث خطأ في الاتصال بالإنترنت. يمكنك حفظ السؤال ومراجعته لاحقًا.');
    } finally {
      if (mounted) setState(() => _loadingAi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasContext = widget.initialContext.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('سؤال لم يرد في الحاسبة'),
        actions: [
          IconButton(
            tooltip: 'إعداد مفتاح المساعد الذكي',
            icon: Icon(
              _apiKey.isEmpty ? Icons.key_off_outlined : Icons.key,
              color: _apiKey.isEmpty ? null : scheme.primary,
            ),
            onPressed: _openApiKeyDialog,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('اختر تصنيف الحالة:', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in _categories)
                        ChoiceChip(
                          label: Text(c, style: const TextStyle(fontSize: 12)),
                          selected: _category == c,
                          onSelected: (_) => setState(() => _category = c),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _questionCtrl,
                    maxLines: 5,
                    minLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'اكتب سؤالك أو تفاصيل المسألة',
                      hintText: 'مثال: توفي رجل عن زوجة وأب وابن متوفى قبله وله ابنان، كيف تُحسب الوصية الواجبة؟',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (hasContext) ...[
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('إرفاق بيانات الورثة المدخلة في الحاسبة تلقائيًا', style: TextStyle(fontSize: 13)),
                      value: _includeContext,
                      onChanged: (v) => setState(() => _includeContext = v),
                    ),
                    if (_includeContext)
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          widget.initialContext.trim(),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _loadingAi ? null : _askAi,
                        icon: _loadingAi
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.auto_awesome),
                        label: Text(_loadingAi ? 'جارٍ التحليل...' : 'تحليل بالذكاء الاصطناعي'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _saveCurrentQuestion,
                        icon: const Icon(Icons.bookmark_add_outlined),
                        label: const Text('حفظ السؤال'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          if (_questionCtrl.text.trim().isEmpty) {
                            _snack('اكتب السؤال أولًا.');
                            return;
                          }
                          final extra = _aiAnswer != null ? '\n\nالإجابة المقترحة:\n$_aiAnswer' : '';
                          _copyText('${_composeFullText()}$extra');
                        },
                        icon: const Icon(Icons.copy),
                        label: const Text('نسخ'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_aiError != null) ...[
            const SizedBox(height: 10),
            Card(
              color: Colors.red.withValues(alpha: 0.1),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_aiError!, style: const TextStyle(fontSize: 13)),
              ),
            ),
          ],
          if (_aiAnswer != null) ...[
            const SizedBox(height: 10),
            Card(
              color: scheme.primaryContainer.withValues(alpha: 0.35),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.auto_awesome, size: 18, color: scheme.primary),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text('الإجابة الاسترشادية', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        IconButton(
                          tooltip: 'نسخ الإجابة',
                          icon: const Icon(Icons.copy, size: 18),
                          onPressed: () => _copyText(_aiAnswer!),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SelectableText(_aiAnswer!, style: const TextStyle(fontSize: 13, height: 1.5)),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              const Text('الأسئلة المحفوظة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(width: 6),
              Text('(${_saved.length})', style: TextStyle(color: scheme.outline)),
            ],
          ),
          const SizedBox(height: 8),
          if (_saved.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'لا توجد أسئلة محفوظة بعد. احفظ أي حالة معقدة هنا للرجوع إليها أو لمراجعتها وإضافتها لاحقًا للحاسبة.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            )
          else
            for (final item in _saved)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ExpansionTile(
                  title: Text(
                    item.question,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('${item.category} • ${item.createdAt}', style: const TextStyle(fontSize: 11)),
                  childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (item.contextSummary.isNotEmpty) ...[
                      Text('بيانات الحالة:\n${item.contextSummary}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      const SizedBox(height: 8),
                    ],
                    if (item.answer != null && item.answer!.isNotEmpty) ...[
                      const Text('الإجابة الاسترشادية:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      const SizedBox(height: 4),
                      SelectableText(item.answer!, style: const TextStyle(fontSize: 12, height: 1.45)),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            final buf = StringBuffer()
                              ..writeln('التصنيف: ${item.category}')
                              ..writeln('السؤال: ${item.question}');
                            if (item.contextSummary.isNotEmpty) {
                              buf.writeln('\nبيانات الحالة:\n${item.contextSummary}');
                            }
                            if (item.answer != null && item.answer!.isNotEmpty) {
                              buf.writeln('\nالإجابة:\n${item.answer}');
                            }
                            _copyText(buf.toString());
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('نسخ'),
                        ),
                        TextButton.icon(
                          onPressed: () => _deleteSaved(item.id),
                          icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
                          label: const Text('حذف', style: TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 12),
          const Text(
            'تنبيه: الإجابات الذكية استرشادية ولا تغني عن مراجعة نصوص القانون أو دار الإفتاء أو المحكمة المختصة.',
            style: TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
