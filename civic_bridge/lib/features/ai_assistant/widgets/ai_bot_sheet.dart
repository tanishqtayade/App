import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'dart:async';
import 'dart:convert';

import '../../../core/services/app_language_provider.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/tts_service.dart';
import '../../schemes/screens/scheme_list_screen.dart';

class AIBotSheet extends StatefulWidget {
  const AIBotSheet({super.key});

  @override
  State<AIBotSheet> createState() => _AIBotSheetState();
}

class _AIBotSheetState extends State<AIBotSheet>
    with SingleTickerProviderStateMixin {
  static const String _apiKey = 'AIzaSyDlfnqr5ruos9d0ez2IMbg13OH5AzA-2ns';
  static final List<SafetySetting> _safetySettings = <SafetySetting>[
    SafetySetting(HarmCategory.harassment, HarmBlockThreshold.none),
    SafetySetting(HarmCategory.hateSpeech, HarmBlockThreshold.none),
    SafetySetting(HarmCategory.sexuallyExplicit, HarmBlockThreshold.none),
    SafetySetting(HarmCategory.dangerousContent, HarmBlockThreshold.none),
  ];

  final stt.SpeechToText _speechToText = stt.SpeechToText();
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<Map<String, String>> chatHistory = [];

  late final AnimationController _pulseController;

  bool _isListening = false;
  bool _speechAvailable = false;
  bool _isSyncingContext = false;
  bool isTyping = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _initializeSpeech();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _textController.dispose();
    _scrollController.dispose();
    _speechToText.stop();
    super.dispose();
  }

  Future<void> _initializeSpeech() async {
    final bool available = await _speechToText.initialize(
      onStatus: (status) {
        if (status == 'done' && mounted) {
          setState(() {
            _isListening = false;
          });
        }
      },
      onError: (_) {
        if (mounted) {
          setState(() {
            _isListening = false;
          });
        }
      },
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _speechAvailable = available;
    });
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _startListening() async {
    if (!_speechAvailable) {
      await _initializeSpeech();
    }

    if (!_speechAvailable || _isListening) {
      return;
    }

    setState(() {
      _isListening = true;
    });

    await _speechToText.listen(
      listenMode: stt.ListenMode.confirmation,
      onResult: (result) {
        if (!mounted) {
          return;
        }

        setState(() {
          _textController.text = result.recognizedWords;
          _textController.selection = TextSelection.fromPosition(
            TextPosition(offset: _textController.text.length),
          );
        });
      },
      partialResults: true,
      localeId: context.read<AppLanguageProvider>().ttsLocale,
    );
  }

  Future<void> _stopListening() async {
    if (!_isListening) {
      return;
    }

    await _speechToText.stop();

    if (!mounted) {
      return;
    }

    setState(() {
      _isListening = false;
    });
  }

  Future<void> _processWithAI(String query) async {
    setState(() {
      chatHistory.add(<String, String>{'role': 'user', 'text': query});
      chatHistory.add(<String, String>{'role': 'ai', 'text': ''});
      isTyping = true;
      _isSyncingContext = true;
    });
    _scrollToBottom();

    try {
      final Map<String, dynamic>? profile = await StorageService().getProfile();
      final List<Map<String, dynamic>> docs = await StorageService()
          .getUploadedDocs();
      final String locale = context.read<AppLanguageProvider>().ttsLocale;

      final String systemPrompt =
          '''You are an expert on Indian government schemes (Yojanas).
    You must return STRICT JSON only, with exactly these three keys:
    {"speech":"short helpful conversational reply in the user's locale","action":"navigate_to_schemes|none","category":"agriculture|education|housing|health|general|"}

    Rules:
    - "speech" must be short, natural, and in the user's locale (${locale}).
    - Use "navigate_to_schemes" when the user is asking about, searching for, or needs help finding a scheme, subsidy, scholarship, benefit, or yojana.
    - Use "none" for general conversation.
    - If action is "navigate_to_schemes", set "category" to one of: agriculture, education, housing, health, or general.
    - If action is "none", leave "category" empty.
    - Do not include markdown, code fences, explanations, or extra keys.

    User Profile: ${profile.toString()}.
    Documents in Vault: ${docs.toString()}.''';

      if (mounted) {
        setState(() {
          _isSyncingContext = false;
        });
      }

      final GenerativeModel model = GenerativeModel(
        model: 'gemini-3-flash-preview',
        apiKey: _apiKey,
        generationConfig: GenerationConfig(temperature: 0.1),
        safetySettings: _safetySettings,
      );

      final GenerateContentResponse response = await model.generateContent([
        Content.system(systemPrompt),
        Content.text(query),
      ]);

      final Map<String, dynamic> assistantResponse = _parseAssistantResponse(
        response.text ?? '',
      );
      final String speech =
          _safeString(assistantResponse['speech']) ??
          'Sorry, I could not understand that response.';
      final String action =
          _safeString(assistantResponse['action'])?.toLowerCase() ?? 'none';
      final String category =
          _safeString(assistantResponse['category'])?.toLowerCase() ?? '';

      if (!mounted || chatHistory.isEmpty) {
        return;
      }

      setState(() {
        chatHistory[chatHistory.length - 1] = <String, String>{
          'role': 'ai',
          'text': speech,
        };
      });
      _scrollToBottom();

      unawaited(_speakResponse(speech));

      if (action == 'navigate_to_schemes') {
        await Future<void>.delayed(const Duration(milliseconds: 800));
        if (!mounted) {
          return;
        }

        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => SchemeListScreen(category: category),
          ),
        );
      }
    } on FormatException {
      if (mounted) {
        setState(() {
          _isSyncingContext = false;
        });
      }

      if (!mounted || chatHistory.isEmpty) {
        return;
      }

      const String fallbackSpeech =
          'Sorry, I could not understand that response. Please try again.';

      setState(() {
        chatHistory[chatHistory.length - 1] = <String, String>{
          'role': 'ai',
          'text': fallbackSpeech,
        };
      });
      _scrollToBottom();
      await _speakResponse(fallbackSpeech);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSyncingContext = false;
        });
      }

      if (!mounted || chatHistory.isEmpty) {
        return;
      }

      setState(() {
        final String existingText =
            chatHistory[chatHistory.length - 1]['text'] ?? '';
        chatHistory[chatHistory.length - 1] = <String, String>{
          'role': 'ai',
          'text': existingText.isEmpty
              ? 'Error connecting to AI: $e'
              : '$existingText\n\nError connecting to AI: $e',
        };
      });
      _scrollToBottom();
    } finally {
      if (mounted) {
        setState(() {
          isTyping = false;
          _isSyncingContext = false;
        });
        _scrollToBottom();
      }
    }
  }

  Future<void> _speakResponse(String speech) async {
    await TtsService().setLanguage(
      context.read<AppLanguageProvider>().ttsLocale,
    );
    await TtsService().speak(speech);
  }

  Map<String, dynamic> _parseAssistantResponse(String rawText) {
    final String payload = _extractJsonPayload(rawText);
    final dynamic decoded = jsonDecode(payload);

    if (decoded is! Map) {
      throw const FormatException('Gemini response was not a JSON object.');
    }

    return decoded.cast<String, dynamic>();
  }

  String _extractJsonPayload(String rawText) {
    final String trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Gemini response was empty.');
    }

    final int firstBrace = trimmed.indexOf('{');
    final int lastBrace = trimmed.lastIndexOf('}');
    if (firstBrace != -1 && lastBrace != -1 && lastBrace > firstBrace) {
      return trimmed.substring(firstBrace, lastBrace + 1);
    }

    return trimmed;
  }

  String? _safeString(dynamic value) {
    final String text = value?.toString().trim() ?? '';
    if (text.isEmpty) {
      return null;
    }

    return text;
  }

  Widget _buildSyncIndicator() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final double pulse = _isSyncingContext ? _pulseController.value : 0;
        final double scale = _isSyncingContext ? 1 + (pulse * 0.12) : 1;
        final double opacity = _isSyncingContext ? 0.55 + (pulse * 0.45) : 0.35;

        return Transform.scale(
          scale: scale,
          child: Opacity(opacity: opacity, child: child),
        );
      },
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: _isSyncingContext
              ? const Color(0xFFDCFCE7)
              : const Color(0xFFF1F5F9),
          shape: BoxShape.circle,
          boxShadow: _isSyncingContext
              ? [
                  BoxShadow(
                    color: const Color(0xFF16A34A).withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: Icon(
          Icons.sync_rounded,
          size: 16,
          color: _isSyncingContext
              ? const Color(0xFF15803D)
              : const Color(0xFF94A3B8),
        ),
      ),
    );
  }

  Future<void> _sendQuery() async {
    final String query = _textController.text.trim();
    if (query.isEmpty || isTyping) {
      return;
    }

    _textController.clear();
    await _processWithAI(query);
  }

  Widget _buildMessageBubble(Map<String, String> message) {
    final bool isUser = message['role'] == 'user';
    final String text = message['text'] ?? '';

    if (!isUser && text.isEmpty) {
      return _buildTypingBubble();
    }

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 280),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF156B3B) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isUser ? const Color(0xFF156B3B) : Colors.grey.shade200,
          ),
          boxShadow: [
            BoxShadow(
              color: isUser
                  ? const Color(0xFF156B3B).withValues(alpha: 0.18)
                  : Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Text(
          text,
          style: TextStyle(
            color: isUser ? Colors.white : const Color(0xFF0F172A),
            fontSize: 14,
            height: 1.45,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildTypingBubble() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 280),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF156B3B)),
              ),
            ),
            SizedBox(width: 12),
            Text(
              'Typing...',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mediaQuery = MediaQuery.of(context);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: mediaQuery.viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    Container(
                      height: 44,
                      width: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFF156B3B),
                            const Color(0xFF156B3B).withValues(alpha: 0.85),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'AI Voice Assistant',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Speak or type your question in any language.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _buildSyncIndicator(),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Flexible(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 18),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: chatHistory.isEmpty && !isTyping
                      ? const Center(
                          child: Text(
                            'Ask about schemes, eligibility, benefits, and more.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                          ),
                        )
                      : ListView.separated(
                          controller: _scrollController,
                          shrinkWrap: true,
                          itemCount: chatHistory.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            return _buildMessageBubble(chatHistory[index]);
                          },
                        ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendQuery(),
                        decoration: InputDecoration(
                          hintText:
                              'Ask about schemes, eligibility, benefits...',
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(color: Colors.grey.shade200),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(color: Colors.grey.shade200),
                          ),
                          focusedBorder: const OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(18)),
                            borderSide: BorderSide(
                              color: Color(0xFF156B3B),
                              width: 1.2,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 56,
                      height: 56,
                      child: FloatingActionButton(
                        heroTag: 'aiBotSend',
                        backgroundColor: isTyping
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFFF97316),
                        foregroundColor: Colors.white,
                        onPressed: isTyping ? null : _sendQuery,
                        elevation: 0,
                        child: Icon(
                          isTyping
                              ? Icons.hourglass_top_rounded
                              : Icons.send_rounded,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: GestureDetector(
                  onLongPressStart: (_) => _startListening(),
                  onLongPressEnd: (_) => _stopListening(),
                  onLongPressCancel: _stopListening,
                  child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      final double scale = _isListening
                          ? 1 + (_pulseController.value * 0.08)
                          : 1;
                      final double opacity = _isListening
                          ? 0.85 + (_pulseController.value * 0.15)
                          : 1;

                      return Transform.scale(
                        scale: scale,
                        child: Opacity(opacity: opacity, child: child),
                      );
                    },
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: _isListening
                              ? [
                                  const Color(0xFF156B3B),
                                  const Color(0xFF0F8A49),
                                ]
                              : [
                                  const Color(0xFFF97316),
                                  const Color(0xFFF59E0B),
                                ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                (_isListening
                                        ? const Color(0xFF156B3B)
                                        : const Color(0xFFF97316))
                                    .withValues(alpha: 0.25),
                            blurRadius: 18,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Icon(
                        _isListening ? Icons.mic : Icons.mic_none_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
