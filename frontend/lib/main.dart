import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:http/http.dart' as http;
import 'package:markdown/markdown.dart' as md;
import 'package:shared_preferences/shared_preferences.dart';

const Color appBg = Color(0xFFF7F8FA);
const Color sidebarBg = Color(0xFFFFFFFF);
const Color borderColor = Color(0xFFE5E7EB);
const Color primaryColor = Color(0xFFFF9EB8);
const Color userBubbleColor = Color(0xFF2563EB);
const Color aiBubbleColor = Color(0xFFFFFFFF);
void main() {
  runApp(const MyApp());
}

class Message {
  final String text;
  final bool isUser;
  final List<dynamic> sources;

  Message({required this.text, required this.isUser, this.sources = const []});

  Map<String, dynamic> toJson() {
    return {'text': text, 'isUser': isUser, 'sources': sources};
  }

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      text: json['text'] ?? '',
      isUser: json['isUser'] ?? false,
      sources: json['sources'] ?? [],
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'NaMyJo RAG',

      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'NanumYeonJiCe',
        scaffoldBackgroundColor: appBg,
        colorScheme: ColorScheme.fromSeed(seedColor: primaryColor),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: borderColor),
          ),
        ),
      ),
      home: const ChatPage(),
    );
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController controller = TextEditingController();

  final ScrollController scrollController = ScrollController();
  List<Message> messages = [];
  Map<String, dynamic>? selectedDocument;
  int? selectedDocumentId;
  Map<String, List<Message>> modeMessages = {
    'coverletter': <Message>[],
    'dev': <Message>[],
  };
  List<dynamic> documents = [];
  String documentSearch = '';
  int requestId = 0;
  bool cancelled = false;
  String category = 'coverletter';
  StreamSubscription<String>? streamSubscription;
  String streamingAnswer = '';
  bool loading = false;
  bool isDarkMode = false;
  late AnimationController loadingController;
  late Animation<double> hamsterBounce;
  late Animation<double> hamsterTilt;
  late Animation<double> hamsterRun;

  String getCategoryLabel(String value) {
    if (value == 'coverletter') {
      return '자소서';
    }

    if (value == 'dev') {
      return '개발';
    }

    return value;
  }

  @override
  void dispose() {
    loadingController.dispose();
    streamSubscription?.cancel();
    controller.dispose();
    scrollController.dispose();
    super.dispose();
  }

  Future<void> saveMessagesForCategory(String targetCategory) async {
    final prefs = await SharedPreferences.getInstance();

    final targetMessages = modeMessages[targetCategory] ?? messages;

    final data = targetMessages.map((m) => jsonEncode(m.toJson())).toList();

    await prefs.setStringList('chat_messages_$targetCategory', data);
  }

  Future<void> loadMessagesForCategory(String targetCategory) async {
    final prefs = await SharedPreferences.getInstance();

    final data = prefs.getStringList('chat_messages_$targetCategory');

    final loadedMessages = data == null
        ? <Message>[]
        : data.map((item) => Message.fromJson(jsonDecode(item))).toList();

    setState(() {
      modeMessages[targetCategory] = loadedMessages;

      if (category == targetCategory) {
        messages = List<Message>.from(loadedMessages);
      }
    });
  }

  Future<void> changeCategory(String newCategory) async {
    if (newCategory == category) return;

    await saveMessagesForCategory(category);

    setState(() {
      category = newCategory;
      selectedDocumentId = null;
      selectedDocument = null;
    });

    await loadMessagesForCategory(newCategory);
  }

  Future<void> saveMessages() async {
    modeMessages[category] = List<Message>.from(messages);

    final prefs = await SharedPreferences.getInstance();

    final data = messages.map((m) => jsonEncode(m.toJson())).toList();

    await prefs.setStringList('chat_messages_$category', data);
  }

  Future<void> saveThemeMode() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setBool('is_dark_mode', isDarkMode);
  }

  Future<void> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();

    setState(() {
      isDarkMode = prefs.getBool('is_dark_mode') ?? false;
    });
  }

  Future<void> loadMessages() async {
    final prefs = await SharedPreferences.getInstance();

    final data = prefs.getStringList('chat_messages_$category');

    if (data == null) {
      setState(() {
        messages = <Message>[];
        modeMessages[category] = <Message>[];
      });
      return;
    }

    final loadedMessages = data
        .map((item) => Message.fromJson(jsonDecode(item)))
        .toList();

    setState(() {
      messages = loadedMessages;
      modeMessages[category] = loadedMessages;
    });
  }

  Future<void> clearMessages() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('chat_messages_$category');

    setState(() {
      messages.clear();
    });
  }

  Future<void> askQuestion() async {
    final question = controller.text.trim();

    if (question.isEmpty) return;
    setState(() {
      messages.add(Message(text: question, isUser: true));

      messages.add(
        Message(
          text:
              '현재 웹 배포 버전은 UI 시연용입니다.\n'
              '백엔드는 로컬 환경(FastAPI + Ollama)에서 동작합니다.',
          isUser: false,
        ),
      );
    });

    controller.clear();
    scrollToBottom();
    return;
    // ===== Front Deploy Mock START =====
    final requestCategory = category;

    final userMessage = Message(text: question, isUser: true);
    final targetMessages = List<Message>.from(
      modeMessages[requestCategory] ?? messages,
    );

    targetMessages.add(userMessage);
    targetMessages.add(Message(text: '', isUser: false));

    modeMessages[requestCategory] = targetMessages;

    setState(() {
      messages = List.from(targetMessages);
      loading = true;
      streamingAnswer = '';
    });

    controller.clear();
    scrollToBottom();

    final request = http.Request(
      'POST',
      Uri.parse('http://127.0.0.1:8000/chat/stream'),
    );

    request.headers['Content-Type'] = 'application/json';

    request.body = jsonEncode({
      'question': question,
      'category': requestCategory,
      'history': messages
          .where((m) => m.text.trim().isNotEmpty)
          .map(
            (m) => {'role': m.isUser ? 'user' : 'assistant', 'content': m.text},
          )
          .toList(),
    });

    try {
      final streamedResponse = await request.send();

      final stream = streamedResponse.stream.transform(utf8.decoder);

      streamSubscription = stream.listen(
        (chunk) {
          streamingAnswer += chunk;

          final targetMessages = modeMessages[requestCategory] ?? messages;

          final lastIndex = targetMessages.length - 1;

          targetMessages[lastIndex] = Message(
            text: streamingAnswer,
            isUser: false,
          );

          modeMessages[requestCategory] = targetMessages;

          if (category == requestCategory) {
            setState(() {
              messages = List.from(targetMessages);
            });

            scrollToBottom();
          }
          scrollToBottom();
        },
        onDone: () async {
          setState(() {
            loading = false;
          });

          streamSubscription = null;

          await saveMessagesForCategory(requestCategory);
          if (category == requestCategory) {
            setState(() {
              loading = false;
              messages = List.from(modeMessages[requestCategory] ?? []);
            });
          }

          final prefs = await SharedPreferences.getInstance();

          final data = (modeMessages[requestCategory] ?? [])
              .map((m) => jsonEncode(m.toJson()))
              .toList();

          await prefs.setStringList('chat_messages_$requestCategory', data);

          streamSubscription = null;
          scrollToBottom();
          scrollToBottom();
        },
        onError: (error) {
          setState(() {
            loading = false;

            final lastIndex = messages.length - 1;

            messages[lastIndex] = Message(text: '에러 발생\n$error', isUser: false);
          });

          streamSubscription = null;
        },
        cancelOnError: true,
      );
    } catch (e) {
      setState(() {
        loading = false;

        final lastIndex = messages.length - 1;

        messages[lastIndex] = Message(text: '에러 발생\n$e', isUser: false);
      });
    }
    // ===== Front Deploy Mock end =====
  }

  void stopGeneration() {
    streamSubscription?.cancel();
    streamSubscription = null;

    setState(() {
      loading = false;

      if (streamingAnswer.trim().isNotEmpty) {
        messages.add(
          Message(text: '$streamingAnswer\n\n[생성 중지됨]', isUser: false),
        );
      } else {
        messages.add(Message(text: '답변 생성을 중지했습니다.', isUser: false));
      }

      streamingAnswer = '';
    });

    saveMessages();
    saveMessagesForCategory(category);
  }

  Future<void> loadDocuments() async {
    try {
      final response = await http.get(
        Uri.parse('http://127.0.0.1:8000/documents'),
      );

      final data = jsonDecode(response.body);

      setState(() {
        documents = data;
      });
    } catch (e) {
      debugPrint('문서 로딩 실패: $e');
    }
  }

  Future<void> loadDocumentDetail(int id) async {
    try {
      final response = await http.get(
        Uri.parse('http://127.0.0.1:8000/documents/$id'),
      );

      final data = jsonDecode(response.body);

      setState(() {
        selectedDocument = data;
      });
    } catch (e) {
      debugPrint('문서 상세 조회 실패: $e');
    }
  }

  Future<void> deleteDocument(int id) async {
    try {
      await http.delete(Uri.parse('http://127.0.0.1:8000/documents/$id'));

      await loadDocuments();
    } catch (e) {
      debugPrint('삭제 실패: $e');
    }
  }

  Future<void> uploadFile() async {
    try {
      final result = await FilePicker.pickFiles(
        withData: true,
        type: FileType.custom,
        allowedExtensions: [
          'txt',
          'md',
          'pdf',
          'docx',
          'dart',
          'py',
          'js',
          'ts',
          'java',
        ],
      );

      if (result == null) return;

      final file = result.files.single;

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('http://127.0.0.1:8000/upload'),
      );

      request.fields['category'] = category;

      request.files.add(
        http.MultipartFile.fromBytes('file', file.bytes!, filename: file.name),
      );

      final response = await request.send();

      if (response.statusCode == 200) {
        await loadDocuments();

        if (!mounted) return;

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${file.name} 업로드 완료')));
      } else {
        if (!mounted) return;

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('업로드 실패')));
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('에러 발생\n$e')));
    }
  }

  void scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 200), () {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String getQuestionHint() {
    if (category == 'coverletter') {
      return '자소서 문항이나 수정 요청을 입력하세요';
    }

    return '오류 메시지나 구현 질문을 입력하세요';
  }

  String getLoadingDots() {
    final tick = (loadingController.value * 4).floor();

    if (tick <= 0) return '';
    if (tick == 1) return '.';
    if (tick == 2) return '. .';
    return '. . .';
  }

  Color get currentBg =>
      isDarkMode ? const Color(0xFF0B1220) : const Color(0xFFFFF8FA);

  Color get currentCard => isDarkMode ? const Color(0xFF111827) : Colors.white;

  Color get currentPanel =>
      isDarkMode ? const Color(0xFF172033) : const Color(0xFFFFFBFC);

  Color get currentText =>
      isDarkMode ? const Color(0xFFC9CED6) : const Color(0xFF4B5563);

  Color get pcurrentText => isDarkMode
      ? const Color.fromARGB(255, 89, 130, 6)
      : const Color(0xFF4B5563);

  Color get currentCardtext =>
      isDarkMode ? const Color(0xFF172033) : const Color(0xFF4B5563);

  Color get subText =>
      isDarkMode ? const Color(0xFFCBD5E1) : const Color(0xFF9CA3AF);

  Color get currentBorder =>
      isDarkMode ? const Color(0xFF334155) : const Color(0xFFFFD0DC);

  Color get selectedDocBg =>
      isDarkMode ? const Color(0xFF1E3A5F) : const Color(0xFFFFF1F5);

  Color get inputBg =>
      isDarkMode ? const Color(0xFF0F172A) : const Color(0xFFFFFBFC);
  Color get userMessageBg =>
      isDarkMode ? const Color(0xFF1E293B) : const Color(0xFFFFF1F5);

  Color get aiMessageBg => isDarkMode ? const Color(0xFF111827) : Colors.white;

  Widget messageBubble(Message message) {
    return Align(
      alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.68,
        ),
        decoration: BoxDecoration(
          color: message.isUser
              ? (isDarkMode ? const Color(0xFFF4F4F5) : const Color(0xFFF4F4F5))
              : aiMessageBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: message.isUser
                ? (isDarkMode
                      ? const Color(0xFF475569)
                      : const Color(0xFFC7CDD4))
                : currentBorder,
            width: message.isUser ? 1.4 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDarkMode ? 0.14 : 0.035),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: message.isUser
                      ? Text(
                          message.text,
                          style: TextStyle(fontFamily: 'NanumYeonJiCe'),
                        )
                      : MarkdownBody(
                          data: message.text,
                          selectable: true,
                          builders: {'code': CodeElementBuilder()},
                          styleSheet: MarkdownStyleSheet(
                            p: TextStyle(
                              color: pcurrentText,
                              fontSize: 14,
                              height: 1.5,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'NanumYeonJiCe',
                            ),
                            h1: TextStyle(
                              color: currentText,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'NanumYeonJiCe',
                            ),
                            h2: TextStyle(
                              color: currentText,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'NanumYeonJiCe',
                            ),
                            h3: TextStyle(
                              color: currentText,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'NanumYeonJiCe',
                            ),
                            code: TextStyle(
                              backgroundColor: currentBg,
                              fontFamily: 'NanumYeonJiCe',
                              color: currentText,
                            ),
                            codeblockDecoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: message.isUser
                                    ? (isDarkMode
                                          ? const Color(0xFF475569)
                                          : const Color(0xFFC9CED6))
                                    : currentBorder,
                                width: message.isUser ? 1.2 : 1,
                              ),
                            ),
                          ),
                        ),
                ),

                if (!message.isUser)
                  IconButton(
                    tooltip: '복사',
                    icon: const Icon(Icons.copy, size: 18),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: message.text));

                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('답변이 복사되었습니다')),
                      );
                    },
                  ),
              ],
            ),
            if (!message.isUser && message.sources.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Divider(),
              const Text(
                '참고 문서',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontFamily: 'NanumYeonJiCe',
                ),
              ),
              const SizedBox(height: 6),
              ...message.sources.map(
                (source) => Text(
                  '- ${source['title']}',
                  style: TextStyle(
                    fontSize: 12,
                    color: currentText,
                    fontFamily: 'NanumYeonJiCe',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    loadThemeMode();
    loadDocuments();
    loadMessages();
    loadMessagesForCategory('coverletter');
    loadMessagesForCategory('dev');
    loadingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    hamsterBounce = Tween<double>(begin: 0, end: -5).animate(
      CurvedAnimation(parent: loadingController, curve: Curves.easeInOut),
    );

    hamsterRun = Tween<double>(begin: -4, end: 4).animate(
      CurvedAnimation(parent: loadingController, curve: Curves.easeInOut),
    );

    hamsterTilt = Tween<double>(begin: -0.05, end: 0.05).animate(
      CurvedAnimation(parent: loadingController, curve: Curves.easeInOut),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'NaMyJo RAG',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 22,
            letterSpacing: 0.4,
            fontFamily: 'NanumYeonJiCe',
            color: Color(0xFFFF6B95),
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: currentPanel,
        foregroundColor: currentText,
        surfaceTintColor: Colors.transparent,
      ),
      backgroundColor: currentBg,
      body: Row(
        children: [
          // 왼쪽 문서 패널
          Container(
            width: 340,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: currentPanel,
              border: Border(right: BorderSide(color: currentBorder)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '문서 목록',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: currentText,
                    fontFamily: 'NanumYeonJiCe',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: uploadFile,
                    icon: const Icon(Icons.upload_file),
                    label: const Text(
                      '파일 업로드',
                      style: TextStyle(
                        fontFamily: 'NanumYeonJiCe',
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: loadDocuments,
                    icon: Icon(Icons.refresh, color: currentText),
                    label: Text(
                      '새로고침',
                      style: TextStyle(
                        fontFamily: 'NanumYeonJiCe',
                        color: currentText,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  style: TextStyle(
                    color: currentText,
                    fontFamily: 'NanumYeonJiCe',
                  ),
                  decoration: InputDecoration(
                    hintText: '문서 검색',
                    prefixIcon: Icon(Icons.search, color: subText),

                    filled: true,
                    fillColor: Colors.white,

                    hintStyle: const TextStyle(
                      color: Color(0xFFB6B6B6),
                      fontFamily: 'NanumYeonJiCe',
                    ),

                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: Color(0xFFFFD0DC)),
                    ),

                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: Color(0xFFFFD0DC)),
                    ),

                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(
                        color: Color(0xFFFF9EB8),
                        width: 1.4,
                      ),
                    ),
                  ),
                  onChanged: (value) {
                    setState(() {
                      documentSearch = value;
                    });
                  },
                ),
                const SizedBox(height: 8),
                Builder(
                  builder: (context) {
                    final coverletterCount = documents
                        .where((doc) => doc['category'] == 'coverletter')
                        .length;

                    final devCount = documents
                        .where((doc) => doc['category'] == 'dev')
                        .length;

                    final currentCount = documents
                        .where((doc) => doc['category'] == category)
                        .length;

                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: inputBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: currentBorder),
                      ),
                      child: Text(
                        '자소서: $coverletterCount개\n개발: $devCount개\n현재 표시: $currentCount개',
                        style: TextStyle(
                          color: currentText,
                          fontSize: 13,
                          height: 1.6,
                          fontFamily: 'NanumYeonJiCe',
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final filteredDocuments = documents.where((doc) {
                        final titleValue = doc['title'];
                        final categoryValue = doc['category'];

                        final title = titleValue == null
                            ? ''
                            : titleValue.toString().toLowerCase();

                        final docCategory = categoryValue == null
                            ? ''
                            : categoryValue.toString();

                        final search = documentSearch
                            .toString()
                            .trim()
                            .toLowerCase();

                        return docCategory == category &&
                            title.contains(search);
                      }).toList();
                      return ListView.builder(
                        itemCount: filteredDocuments.length,
                        itemBuilder: (context, index) {
                          final doc = filteredDocuments[index];

                          final isSelected = selectedDocumentId == doc['id'];

                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: isDarkMode
                                  ? const Color(0xFFFFE1E8)
                                  : (isSelected
                                        ? const Color(0xFFFFF1F5)
                                        : Colors.white),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: isDarkMode
                                    ? const Color(0xFFFF9EB8)
                                    : (isSelected
                                          ? const Color(0xFFFFAFC4)
                                          : const Color(0xFFFFD0DC)),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.pink.withValues(alpha: 0.05),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  title: Text(
                                    doc['title']?.toString() ?? '제목 없음',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: currentCardtext,
                                      fontFamily: 'NanumYeonJiCe',
                                    ),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      getCategoryLabel(
                                        doc['category']?.toString() ?? '',
                                      ),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: currentCardtext,
                                        fontFamily: 'NanumYeonJiCe',
                                      ),
                                    ),
                                  ),
                                  onTap: () async {
                                    if (isSelected) {
                                      setState(() {
                                        selectedDocumentId = null;
                                        selectedDocument = null;
                                      });
                                    } else {
                                      setState(() {
                                        selectedDocumentId = doc['id'];
                                      });

                                      await loadDocumentDetail(doc['id']);
                                    }
                                  },
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    color: currentCardtext,
                                    onPressed: () async {
                                      await deleteDocument(doc['id']);

                                      if (selectedDocumentId == doc['id']) {
                                        setState(() {
                                          selectedDocumentId = null;
                                          selectedDocument = null;
                                        });
                                      }
                                    },
                                  ),
                                ),

                                if (isSelected && selectedDocument != null)
                                  InkWell(
                                    onTap: () {
                                      setState(() {
                                        selectedDocumentId = null;
                                        selectedDocument = null;
                                      });
                                    },
                                    child: Container(
                                      width: double.infinity,
                                      margin: const EdgeInsets.fromLTRB(
                                        12,
                                        0,
                                        12,
                                        12,
                                      ),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: currentCard,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: currentBorder,
                                        ),
                                      ),
                                      child: SizedBox(
                                        height: 220,
                                        child: SingleChildScrollView(
                                          child: Text(
                                            selectedDocument!['content']
                                                    ?.toString()
                                                    .trim() ??
                                                '',
                                            style: TextStyle(
                                              fontSize: 13,
                                              height: 1.4,
                                              color: currentText,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // 오른쪽 채팅
          Expanded(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: BoxDecoration(
                    color: currentPanel,
                    border: Border(bottom: BorderSide(color: currentBorder)),
                  ),
                  child: Row(
                    children: [
                      Text(
                        '작업 모드',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: currentText,
                          fontFamily: 'NanumYeonJiCe',
                        ),
                      ),
                      const SizedBox(width: 12),

                      Expanded(
                        child: SegmentedButton<String>(
                          style: ButtonStyle(
                            foregroundColor: WidgetStateProperty.resolveWith((
                              states,
                            ) {
                              if (states.contains(WidgetState.selected)) {
                                return const Color(0xFFFF6B95);
                              }

                              return const Color(0xFF6B7280);
                            }),

                            backgroundColor: WidgetStateProperty.resolveWith((
                              states,
                            ) {
                              if (states.contains(WidgetState.selected)) {
                                return const Color(0xFFFFF1F5);
                              }

                              return Colors.white;
                            }),

                            side: const WidgetStatePropertyAll(
                              BorderSide(color: Color(0xFFFFD0DC)),
                            ),

                            shape: WidgetStatePropertyAll(
                              RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                          ),
                          segments: const [
                            ButtonSegment(
                              value: 'coverletter',
                              label: Text('자소서'),
                              icon: Icon(Icons.article_outlined),
                            ),
                            ButtonSegment(
                              value: 'dev',
                              label: Text('개발'),
                              icon: Icon(Icons.code),
                            ),
                          ],
                          selected: {category},
                          onSelectionChanged: (selected) async {
                            await changeCategory(selected.first);
                          },
                        ),
                      ),

                      const SizedBox(width: 12),

                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFFF7FA6),
                          side: const BorderSide(color: Color(0xFFFFD0DC)),
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        onPressed: clearMessages,
                        icon: const Icon(Icons.delete_sweep),
                        label: const Text('대화 초기화'),
                      ),
                      const SizedBox(width: 8),

                      IconButton(
                        tooltip: isDarkMode ? '라이트 모드' : '다크 모드',
                        onPressed: () async {
                          setState(() {
                            isDarkMode = !isDarkMode;
                          });

                          await saveThemeMode();
                        },
                        icon: Icon(
                          isDarkMode ? Icons.light_mode : Icons.dark_mode,
                        ),
                        color: isDarkMode
                            ? Color(0xFFC9CED6)
                            : Color(0xFF4B5563),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      return messageBubble(messages[index]);
                    },
                  ),
                ),

                if (loading)
                  SizedBox(
                    height: 52,
                    child: Center(
                      child: AnimatedBuilder(
                        animation: loadingController,
                        builder: (context, child) {
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Transform.translate(
                                offset: Offset(
                                  hamsterRun.value,
                                  hamsterBounce.value,
                                ),
                                child: Transform.rotate(
                                  angle: hamsterTilt.value,
                                  child: Image.asset(
                                    'assets/images/hamster_loading.png',
                                    width: 92,
                                    height: 92,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),

                              const SizedBox(width: 10),

                              Text(
                                '답변 생성 중입니다'
                                '${getLoadingDots()}',
                                style: TextStyle(
                                  color: isDarkMode
                                      ? const Color(0xFFF8FAFC)
                                      : const Color(0xFF7A4E43),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'NanumYeonJiCe',
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  decoration: BoxDecoration(
                    color: currentPanel,
                    border: Border(top: BorderSide(color: currentBorder)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: KeyboardListener(
                          focusNode: FocusNode(),
                          onKeyEvent: (event) {
                            if (event is KeyDownEvent &&
                                event.logicalKey == LogicalKeyboardKey.enter &&
                                !HardwareKeyboard.instance.isShiftPressed) {
                              askQuestion();
                            }
                          },
                          child: TextField(
                            style: TextStyle(
                              color: currentText,
                              fontFamily: 'NanumYeonJiCe',
                            ),
                            controller: controller,
                            maxLines: 5,
                            minLines: 1,
                            decoration: InputDecoration(
                              hintText: getQuestionHint(),
                              hintStyle: TextStyle(
                                color: subText,
                                fontFamily: 'NanumYeonJiCe',
                              ),
                              filled: true,
                              fillColor: inputBg,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide(color: currentBorder),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide(color: currentBorder),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: const BorderSide(
                                  color: primaryColor,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      SizedBox(
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: loading ? stopGeneration : askQuestion,
                          icon: Icon(loading ? Icons.stop : Icons.send),
                          label: Text(loading ? '중지' : '전송'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF9EB8),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 18,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CodeElementBuilder extends MarkdownElementBuilder {
  @override
  Widget visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    final code = element.textContent;
    final language =
        element.attributes['class']?.replaceAll('language-', '') ?? 'code';

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFF9EB8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFF1F2937),
              borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                Text(
                  language,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFFFE1E8),
                    fontFamily: 'NanumYeonJiCe',
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: code));
                  },
                  child: const Row(
                    children: [
                      Icon(Icons.copy, size: 16, color: Color(0xFFFFE1E8)),
                      SizedBox(width: 4),
                      Text(
                        '복사',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFFFFE1E8),
                          fontFamily: 'NanumYeonJiCe',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: SelectableText(
              code,
              style: const TextStyle(
                fontFamily: 'NanumYeonJiCe',
                fontSize: 13,
                height: 1.5,
                color: Color(0xFFF8FAFC),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
