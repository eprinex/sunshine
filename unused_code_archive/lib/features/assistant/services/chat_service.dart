import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/chat_message.dart';

class ChatService {
  static const String _apiKeyStorageKey = 'sun_assistant_api_key';
  static const String _chatHistoryKey = 'sun_chat_history';
  static const String _providerKey = 'sun_ai_provider';
  
  final _secureStorage = const FlutterSecureStorage();
  final _uuid = const Uuid();
  
  // AI Provider endpoints
  static const String _openAiEndpoint = 'https://api.openai.com/v1/chat/completions';
  // v1beta/gemini-pro deprecated — use v1/gemini-2.5-flash
  static const String _geminiEndpoint = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';
  
  // Singleton
  static ChatService? _instance;
  static ChatService get instance => _instance ??= ChatService._();
  ChatService._();
  
  // Provider selection (openai or gemini)
  Future<String> getProvider() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_providerKey) ?? 'gemini'; // Default to Gemini (free tier)
  }
  
  Future<void> setProvider(String provider) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_providerKey, provider);
  }
  
  // API Key management
  Future<String?> getApiKey() async {
    return await _secureStorage.read(key: _apiKeyStorageKey);
  }
  
  Future<void> setApiKey(String apiKey) async {
    await _secureStorage.write(key: _apiKeyStorageKey, value: apiKey);
  }
  
  Future<void> deleteApiKey() async {
    await _secureStorage.delete(key: _apiKeyStorageKey);
  }
  
  Future<bool> hasApiKey() async {
    final key = await getApiKey();
    return key != null && key.isNotEmpty;
  }
  
  // Chat history management
  Future<List<ChatMessage>> getChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyJson = prefs.getString(_chatHistoryKey);
    
    if (historyJson == null) return [];
    
    final List<dynamic> decoded = json.decode(historyJson);
    return decoded.map((e) => ChatMessage.fromJson(e as Map<String, dynamic>)).toList();
  }
  
  Future<void> saveChatHistory(List<ChatMessage> messages) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = json.encode(messages.map((e) => e.toJson()).toList());
    await prefs.setString(_chatHistoryKey, encoded);
  }
  
  Future<void> clearChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_chatHistoryKey);
  }
  
  // Send message to AI
  Future<ChatMessage> sendMessage(
    String userMessage, {
    List<ChatMessage>? context,
    String? systemPrompt,
    String? additionalContext,
  }) async {
    final apiKey = await getApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      throw Exception('API anahtarı bulunamadı. Lütfen ayarlardan API anahtarınızı ekleyin.');
    }
    
    final provider = await getProvider();
    
    if (provider == 'openai') {
      return await _sendToOpenAI(userMessage, apiKey, context: context, systemPrompt: systemPrompt, additionalContext: additionalContext);
    } else {
      return await _sendToGemini(userMessage, apiKey, context: context, systemPrompt: systemPrompt, additionalContext: additionalContext);
    }
  }
  
  // OpenAI implementation
  Future<ChatMessage> _sendToOpenAI(
    String userMessage,
    String apiKey, {
    List<ChatMessage>? context,
    String? systemPrompt,
    String? additionalContext,
  }) async {
    final messages = <Map<String, String>>[];
    
    // System prompt
    if (systemPrompt != null) {
      messages.add({'role': 'system', 'content': systemPrompt});
    } else {
      messages.add({
        'role': 'system',
        'content': _getDefaultSystemPrompt(),
      });
    }
    
    // Add additional context if provided
    if (additionalContext != null) {
      messages.add({'role': 'system', 'content': additionalContext});
    }
    
    // Add context messages
    if (context != null) {
      for (final msg in context.take(10)) { // Last 10 messages for context
        messages.add({
          'role': msg.role == MessageRole.user ? 'user' : 'assistant',
          'content': msg.content,
        });
      }
    }
    
    // Current user message
    messages.add({'role': 'user', 'content': userMessage});
    
    final response = await http.post(
      Uri.parse(_openAiEndpoint),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
      },
      body: json.encode({
        'model': 'gpt-3.5-turbo',
        'messages': messages,
        'temperature': 0.7,
        'max_tokens': 1000,
      }),
    );
    
    if (response.statusCode != 200) {
      final error = json.decode(response.body);
      throw Exception('OpenAI API hatası: ${error['error']?['message'] ?? 'Bilinmeyen hata'}');
    }
    
    final data = json.decode(response.body);
    final assistantMessage = data['choices'][0]['message']['content'] as String;
    
    return ChatMessage(
      id: _uuid.v4(),
      role: MessageRole.assistant,
      content: assistantMessage,
      timestamp: DateTime.now(),
      metadata: {
        'model': 'gpt-3.5-turbo',
        'tokens': data['usage']?['total_tokens'],
      },
    );
  }
  
  // Gemini implementation
  Future<ChatMessage> _sendToGemini(
    String userMessage,
    String apiKey, {
    List<ChatMessage>? context,
    String? systemPrompt,
    String? additionalContext,
  }) async {
    // Build full prompt with context
    final fullPrompt = StringBuffer();
    
    if (systemPrompt != null) {
      fullPrompt.writeln(systemPrompt);
      fullPrompt.writeln('---');
    } else {
      fullPrompt.writeln(_getDefaultSystemPrompt());
      fullPrompt.writeln('---');
    }
    
    // Add additional context
    if (additionalContext != null) {
      fullPrompt.writeln(additionalContext);
      fullPrompt.writeln('---');
    }
    
    // Add context
    if (context != null && context.isNotEmpty) {
      fullPrompt.writeln('Önceki konuşma:');
      for (final msg in context.take(10)) {
        final role = msg.role == MessageRole.user ? 'Kullanıcı' : 'SUN';
        fullPrompt.writeln('$role: ${msg.content}');
      }
      fullPrompt.writeln('---');
    }
    
    fullPrompt.writeln('Kullanıcı: $userMessage');
    fullPrompt.writeln('SUN:');
    
    final response = await http.post(
      Uri.parse('$_geminiEndpoint?key=$apiKey'),
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'contents': [
          {
            'parts': [
              {'text': fullPrompt.toString()}
            ]
          }
        ],
        'generationConfig': {
          'temperature': 0.7,
          'maxOutputTokens': 1000,
        },
      }),
    );
    
    if (response.statusCode != 200) {
      final error = json.decode(response.body);
      throw Exception('Gemini API hatası: ${error['error']?['message'] ?? 'Bilinmeyen hata'}');
    }
    
    final data = json.decode(response.body);
    final assistantMessage = data['candidates'][0]['content']['parts'][0]['text'] as String;
    
    return ChatMessage(
      id: _uuid.v4(),
      role: MessageRole.assistant,
      content: assistantMessage.trim(),
      timestamp: DateTime.now(),
      metadata: {
        'model': 'gemini-2.5-flash',
      },
    );
  }
  
  String _getDefaultSystemPrompt() {
    return '''Sen SUN, Sunshine Life Hub uygulamasının akıllı asistanısın. Güneş temalı, yardımsever ve arkadaş canlısı bir asistansın.

Uygulama Özellikleri:
1. Ölçüm & Notlar: Projeler, çizimler, ölçümler ve notlar
2. Takım İşbirliği: Gerçek zamanlı çizim ve tasarım
3. Görevler: Yapılacaklar listesi ve notlar
4. Akıl Oyunları: Hafıza, Sudoku, kelime oyunları
5. Ayarlar: Tema, yedekleme, senkronizasyon

Görevlerin:
- Kullanıcıya uygulama özelliklerini açıklamak
- Soruları yanıtlamak ve yardım etmek
- Proje yönetimi için öneriler sunmak
- Gerektiğinde araştırma yapmak
- Dosya indirme ve dışa aktarma konusunda yardım

Dost canlısı, profesyonel ve yardımsever ol. Türkçe kullan.''';
  }
}
