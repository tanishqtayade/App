import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class VoiceAssistantScreen extends StatefulWidget {
  const VoiceAssistantScreen({super.key});

  @override
  State<VoiceAssistantScreen> createState() => _VoiceAssistantScreenState();
}

class _VoiceAssistantScreenState extends State<VoiceAssistantScreen> {
  static const Color _backgroundColor = Color(0xFFF0F9FF);
  static const Color _primaryColor = Color(0xFF0EA5E9);
  static const Color _surfaceColor = Colors.white;
  static const Color _textColor = Color(0xFF0F172A);
  static const Color _subTextColor = Color(0xFF64748B);
  static const String _apiKey = 'AIzaSyDlfnqr5ruos9d0ez2IMbg13OH5AzA-2ns';
  static const String _chatHistoryKey = 'voice_assistant_chat_history';
  static const String _systemInstruction =
      'You are an expert Indian government schemes assistant. Keep answers brief (under 3 sentences). You MUST reply entirely in the language the user is speaking.';

  static final List<SafetySetting> _safetySettings = <SafetySetting>[
    SafetySetting(HarmCategory.harassment, HarmBlockThreshold.none),
    SafetySetting(HarmCategory.hateSpeech, HarmBlockThreshold.none),
    SafetySetting(HarmCategory.sexuallyExplicit, HarmBlockThreshold.none),
    SafetySetting(HarmCategory.dangerousContent, HarmBlockThreshold.none),
  ];

  final stt.SpeechToText _speechToText = stt.SpeechToText();
  final FlutterTts _flutterTts = FlutterTts();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _textController = TextEditingController();

  List<ChatMessage> _messages = [];
  bool _speechAvailable = false;
  bool _isListening = false;
  bool _isProcessing = false;
  bool _isHindi = false;
  bool _languageConfigured = false;
  String _liveTranscript = '';
  String? _errorMessage;

  String get _localeId => _isHindi ? 'hi_IN' : 'en_IN';
  String get _ttsLocale => _isHindi ? 'hi-IN' : 'en-IN';
  String get _languageLabel => _isHindi ? 'Hindi' : 'English';

  @override
  void initState() {
    super.initState();
    unawaited(_initializeSpeech());
    unawaited(_loadChatHistory());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (!_languageConfigured) {
      _languageConfigured = true;
      unawaited(_configureTts());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _textController.dispose();
    _speechToText.stop();
    _flutterTts.stop();
    super.dispose();
  }

  Future<void> _initializeSpeech() async {
    final bool available = await _speechToText.initialize(
      onStatus: (status) {
        if (status == 'done' && mounted) {
          unawaited(_finishVoiceInput());
        }
      },
      onError: (_) {
        if (mounted) {
          setState(() {
            _isListening = false;
            _errorMessage = 'Speech recognition is unavailable right now.';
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

  Future<void> _configureTts() async {
    await _flutterTts.setLanguage(_ttsLocale);
    await _flutterTts.setSpeechRate(0.55);
    await _flutterTts.setPitch(1.0);
    await _flutterTts.setVolume(1.0);
  }

  Future<void> _loadChatHistory() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? savedHistory = prefs.getString(_chatHistoryKey);

    if (savedHistory == null || savedHistory.trim().isEmpty) {
      return;
    }

    try {
      final dynamic decoded = jsonDecode(savedHistory);
      if (decoded is! List) {
        return;
      }

      final List<ChatMessage> restoredMessages = decoded
          .whereType<Map>()
          .map((dynamic item) => ChatMessage.fromJson(Map<String, dynamic>.from(item)))
          .toList()
        ..sort((ChatMessage left, ChatMessage right) => left.timestamp.compareTo(right.timestamp));

      if (!mounted) {
        return;
      }

      setState(() {
        _messages = restoredMessages;
      });
      _scrollToBottom();
    } catch (_) {
      // Ignore invalid cache and start with an empty conversation.
    }
  }

  Future<void> _saveChatHistory() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _chatHistoryKey,
      jsonEncode(_messages.map((ChatMessage message) => message.toJson()).toList()),
    );
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _switchLanguage(bool isHindi) async {
    if (_isHindi == isHindi) {
      return;
    }

    if (_isListening) {
      await _finishVoiceInput();
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _isHindi = isHindi;
      _errorMessage = null;
    });

    await _configureTts();
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _finishVoiceInput();
      return;
    }

    await _startListening();
  }

  Future<void> _startListening() async {
    if (_isProcessing) {
      return;
    }

    if (!_speechAvailable) {
      await _initializeSpeech();
    }

    if (!_speechAvailable || _isListening) {
      if (mounted && !_speechAvailable) {
        setState(() {
          _errorMessage = 'Speech recognition is not supported on this device.';
        });
      }
      return;
    }

    await _flutterTts.stop();

    if (!mounted) {
      return;
    }

    setState(() {
      _isListening = true;
      _liveTranscript = '';
      _errorMessage = null;
    });

    await _speechToText.listen(
      localeId: _localeId,
      listenMode: stt.ListenMode.confirmation,
      partialResults: true,
      onResult: (result) {
        if (!mounted) {
          return;
        }

        setState(() {
          _liveTranscript = result.recognizedWords;
        });

        _scrollToBottom();

        if (result.finalResult) {
          unawaited(_finishVoiceInput());
        }
      },
    );
  }

  Future<void> _finishVoiceInput() async {
    if (!_isListening) {
      return;
    }

    final String transcript = _liveTranscript.trim();

    if (mounted) {
      setState(() {
        _isListening = false;
        _liveTranscript = '';
      });
    }

    await _speechToText.stop();

    if (transcript.isEmpty) {
      return;
    }

    await _submitPrompt(transcript);
  }

  Future<void> _handleTypedSubmit() async {
    final String prompt = _textController.text.trim();
    if (prompt.isEmpty) {
      return;
    }

    _textController.clear();
    await _submitPrompt(prompt);
  }

  Future<void> _submitPrompt(String prompt) async {
    if (_isProcessing) {
      return;
    }

    if (_isListening) {
      await _finishVoiceInput();
    }

    if (!mounted) {
      return;
    }

    final ChatMessage userMessage = ChatMessage(
      text: prompt,
      isUser: true,
      timestamp: DateTime.now(),
    );

    setState(() {
      _messages = <ChatMessage>[..._messages, userMessage];
      _isProcessing = true;
      _errorMessage = null;
    });
    unawaited(_saveChatHistory());
    _scrollToBottom();

    try {
      final String assistantReply = await _generateAssistantReply(prompt);

      if (!mounted) {
        return;
      }

      final ChatMessage assistantMessage = ChatMessage(
        text: assistantReply,
        isUser: false,
        timestamp: DateTime.now(),
      );

      setState(() {
        _messages = <ChatMessage>[..._messages, assistantMessage];
      });
      unawaited(_saveChatHistory());
      _scrollToBottom();

      await _speakReply(assistantReply);
    } catch (_) {
      if (!mounted) {
        return;
      }

      final String fallbackMessage = _isHindi
          ? 'माफ़ कीजिए, अभी AI जवाब नहीं दे पाया। कृपया दोबारा प्रयास करें।'
          : 'Sorry, the AI response is unavailable right now. Please try again.';

      setState(() {
        _messages = <ChatMessage>[
          ..._messages,
          ChatMessage(
            text: fallbackMessage,
            isUser: false,
            timestamp: DateTime.now(),
          ),
        ];
      });
      unawaited(_saveChatHistory());
      _scrollToBottom();
      await _speakReply(fallbackMessage);
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<String> _generateAssistantReply(String prompt) async {
    final GenerativeModel model = GenerativeModel(
      model: 'gemini-1.5-flash',
      apiKey: _apiKey,
      generationConfig: GenerationConfig(
        temperature: 0.2,
        maxOutputTokens: 140,
      ),
      safetySettings: _safetySettings,
    );

    final String conversationContext = _buildConversationContext(prompt);
    final GenerateContentResponse response = await model.generateContent([
      Content.system(_systemInstruction),
      Content.text(
        'The user has selected $_languageLabel. Reply entirely in $_languageLabel.\n\nConversation context:\n$conversationContext',
      ),
    ]);

    final String answer = (response.text ?? '').trim();
    if (answer.isEmpty) {
      return _isHindi
          ? 'माफ़ कीजिए, मैं अभी जवाब तैयार नहीं कर पाया। कृपया फिर से पूछें।'
          : 'Sorry, I could not prepare a response right now. Please ask again.';
    }

    return answer;
  }

  String _buildConversationContext(String currentPrompt) {
    final List<ChatMessage> recentMessages = _messages.length <= 8
        ? _messages
        : _messages.sublist(_messages.length - 8);

    final List<String> lines = <String>[
      for (final ChatMessage message in recentMessages)
        '${message.isUser ? 'User' : 'Assistant'}: ${message.text}',
      'User: $currentPrompt',
    ];

    return lines.join('\n');
  }

  Future<void> _speakReply(String text) async {
    await _flutterTts.stop();
    await _configureTts();
    await _flutterTts.speak(text);
  }

  Widget _buildLanguageToggle() {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: ToggleButtons(
        isSelected: <bool>[_isHindi == false, _isHindi],
        onPressed: (int index) {
          unawaited(_switchLanguage(index == 1));
        },
        borderRadius: BorderRadius.circular(999),
        constraints: const BoxConstraints(minHeight: 34, minWidth: 72),
        selectedColor: Colors.white,
        fillColor: _primaryColor,
        color: _textColor,
        borderColor: const Color(0xFFBAE6FD),
        selectedBorderColor: _primaryColor,
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        children: const <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text('EN'),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text('HI'),
          ),
        ],
      ),
    );
  }

  Widget _buildIntroCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surfaceColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE0F2FE)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 54,
            width: 54,
            decoration: BoxDecoration(
              color: const Color(0xFFE0F2FE),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.record_voice_over_rounded,
              color: _primaryColor,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ask about schemes in your language',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _textColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Type or speak in $_languageLabel. I will respond with Gemini and read it back to you.',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: _subTextColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 84,
              width: 84,
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.chat_bubble_outline_rounded,
                color: _primaryColor,
                size: 40,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Start a conversation by typing or holding the mic.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: _subTextColor,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatList() {
    final bool showLiveBubble = _isListening && _liveTranscript.trim().isNotEmpty;
    final int itemCount = _messages.isEmpty
        ? 1
        : _messages.length + (showLiveBubble ? 1 : 0) + (_isProcessing ? 1 : 0);

    return ListView.builder(
      controller: _scrollController,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (_messages.isEmpty) {
          return _buildEmptyState();
        }

        if (index < _messages.length) {
          return _ChatBubble(message: _messages[index]);
        }

        int cursor = _messages.length;
        if (showLiveBubble && index == cursor) {
          return _ChatBubble(
            message: ChatMessage(
              text: _liveTranscript.trim(),
              isUser: true,
              timestamp: DateTime.now(),
            ),
            isLive: true,
          );
        }

        cursor += showLiveBubble ? 1 : 0;
        if (_isProcessing && index == cursor) {
          return const _TypingBubble();
        }

        return const SizedBox.shrink();
      },
    );
  }

  Widget _buildSendButton() {
    return Material(
      color: _primaryColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: _isProcessing ? null : _handleTypedSubmit,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 52,
          width: 52,
          child: Icon(
            Icons.send_rounded,
            color: Colors.white.withValues(alpha: _isProcessing ? 0.6 : 1.0),
            size: 22,
          ),
        ),
      ),
    );
  }

  Widget _buildMicButton() {
    final bool active = _isListening || _isProcessing;

    return GestureDetector(
      onTap: _toggleListening,
      onLongPressStart: (_) => unawaited(_startListening()),
      onLongPressEnd: (_) => unawaited(_finishVoiceInput()),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: 52,
        width: 52,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: active
                ? const [Color(0xFF0284C7), Color(0xFF0EA5E9)]
                : const [Color(0xFFE0F2FE), Color(0xFFBAE6FD)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: active
                  ? _primaryColor.withValues(alpha: 0.18)
                  : Colors.black.withValues(alpha: 0.05),
              blurRadius: active ? 24 : 16,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Icon(
          _isListening ? Icons.stop_rounded : Icons.mic_rounded,
          color: _isListening ? Colors.white : _primaryColor,
          size: 26,
        ),
      ),
    );
  }

  Widget _buildComposer() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_errorMessage != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFB91C1C),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _surfaceColor,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFFE0F2FE)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      enabled: !_isProcessing,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.send,
                      minLines: 1,
                      maxLines: 4,
                      onSubmitted: (_) => _handleTypedSubmit(),
                      decoration: InputDecoration(
                        hintText: _isHindi ? 'अपना सवाल लिखें' : 'Type your question',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: const BorderSide(color: Color(0xFFE0F2FE)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: const BorderSide(
                            color: _primaryColor,
                            width: 1.3,
                          ),
                        ),
                      ),
                      style: const TextStyle(
                        color: _textColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _buildSendButton(),
                  const SizedBox(width: 10),
                  _buildMicButton(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        backgroundColor: _backgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('Voice Assistant'),
        actions: <Widget>[
          _buildLanguageToggle(),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: _buildIntroCard(),
          ),
          const SizedBox(height: 8),
          Expanded(child: _buildChatList()),
          _buildComposer(),
        ],
      ),
    );
  }
}

class ChatMessage {
  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
  });

  final String text;
  final bool isUser;
  final DateTime timestamp;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'text': text,
      'isUser': isUser,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      text: (json['text'] as String?)?.trim() ?? '',
      isUser: json['isUser'] as bool? ?? false,
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message, this.isLive = false});

  final ChatMessage message;
  final bool isLive;

  @override
  Widget build(BuildContext context) {
    final bool isUser = message.isUser;
    final Alignment alignment =
        isUser ? Alignment.centerRight : Alignment.centerLeft;
    final Color bubbleColor =
        isUser ? const Color(0xFFE0F2FE) : Colors.white;
    final Color textColor = const Color(0xFF0F172A);
    final BorderRadius borderRadius = BorderRadius.only(
      topLeft: const Radius.circular(22),
      topRight: const Radius.circular(22),
      bottomLeft: Radius.circular(isUser ? 22 : 6),
      bottomRight: Radius.circular(isUser ? 6 : 22),
    );
    final String timeLabel = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(message.timestamp),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Align(
        alignment: alignment,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: bubbleColor,
              borderRadius: borderRadius,
              border: isUser ? null : Border.all(color: const Color(0xFFE0F2FE)),
              boxShadow: isUser
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isLive)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Live transcript',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                  ),
                Text(
                  message.text,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.45,
                    color: textColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  timeLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF94A3B8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(22),
            topRight: Radius.circular(22),
            bottomLeft: Radius.circular(6),
            bottomRight: Radius.circular(22),
          ),
          border: Border.all(color: const Color(0xFFE0F2FE)),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
            SizedBox(width: 10),
            Text(
              'Thinking...',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
