import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'app_config.dart';
import 'equation_utils.dart';

class OpenAIService {
  final String apiKey;
  final http.Client _client;

  OpenAIService({required this.apiKey, http.Client? client})
      : _client = client ?? http.Client();

  http.Client get client => _client;

  void dispose() => _client.close();

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      };

  static const String _ocrExtractionPrompt = r'''You extract Volterra integral equations from images into JSON fields.

MOST IMPORTANT — rawEquation (required):
• Copy the FULL equation EXACTLY as printed/written.
• Use plain math: ∫_0^x, x^2, dy(t)/dt, fractions like 3/2 x - 1/3
• Keep minus before ∫: u(x)=3/2 x - 1/3 - ∫_0^1 (x-t)u(t)dt

COMPOUND BRACKET (critical):
Image: y(x) = x^3 + 2x + ∫_0^x (x-t)^2 [y(t) + t dy(t)/dt + t^2] dt
rawEquation: "y(x) = x^3 + 2x + ∫_0^x (x-t)^2[y(t) + t dy(t)/dt + t^2] dt"
yTerm: "[y(t) + t dy(t)/dt + t^2]"
WRONG: closing ] after y(t) only

FIELD RULES:
1. unknownLhs — LHS of = only
2. fx — non-integral terms before ∫
3. kernel — K(x,t) before unknown inside ∫
4. yTerm — unknown inside ∫ (full bracket if compound)
5. equationType — secondKind if u(x)=…±∫; firstKind if …=∫…

Return ONLY valid JSON:
{"kernel":"","yTerm":"","fx":"","lowerLimit":"","upperLimit":"","integrationVar":"","equationType":"","rawEquation":"","unknownLhs":""}''';

  Future<Map<String, String>> imageToStructuredData(File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(bytes);

      final response = await _client.post(
        Uri.parse('https://api.openai.com/v1/chat/completions'),
        headers: _headers,
        body: jsonEncode({
          'model': openAiVisionModel,
          'messages': [
            {
              'role': 'user',
              'content': [
                {'type': 'text', 'text': _ocrExtractionPrompt},
                {
                  'type': 'image_url',
                  'image_url': {'url': 'data:image/jpeg;base64,$base64Image'},
                },
              ],
            },
          ],
          'max_tokens': 650,
        }),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception(_apiErrorMessage(response));
      }

      final data = jsonDecode(response.body);
      var content =
          data['choices'][0]['message']['content'].toString().trim();
      content = content.replaceAll('```json', '').replaceAll('```', '').trim();
      final parsed = jsonDecode(content) as Map<String, dynamic>;

      return {
        'kernel': parsed['kernel']?.toString() ?? '',
        'lowerLimit': parsed['lowerLimit']?.toString() ?? '',
        'upperLimit': parsed['upperLimit']?.toString() ?? '',
        'integrationVar': parsed['integrationVar']?.toString() ?? '',
        'fx': parsed['fx']?.toString() ?? '',
        'yTerm': parsed['yTerm']?.toString() ?? '',
        'equationType': parsed['equationType']?.toString() ?? '',
        'rawEquation': parsed['rawEquation']?.toString() ?? '',
        'unknownLhs': parsed['unknownLhs']?.toString() ?? '',
      };
    } on Exception {
      rethrow;
    } catch (e) {
      throw Exception('Could not read equation from image: $e');
    }
  }

  /// ONE call for the entire solve — every ##SECTION (y0, y1…yN, ans) is
  /// requested together (see VimPrompts.fullSolvePrompt) instead of one call
  /// per phase, so a solve is exactly one round trip.
  ///
  /// Symbolic VIM expressions grow geometrically with the iteration index
  /// (see the degree-growth bound in the thesis, Ch.3 §3.3: d_{n+1} ≤
  /// p·d_n+1), so the token budget below scales with [iterationCount] —
  /// a flat budget would silently truncate later iterates of "heavy"
  /// (compound/nonlinear) equations on a response that has to fit all of
  /// them at once.
  Future<List<String>> solveEquation(
    String question,
    String eqType, {
    bool isFirstKind = false,
    int iterationCount = EquationInput.defaultIterations,
    String? phaseSystemPrompt,
    bool heavyPhase = false,
  }) async {
    final firstKind = isFirstKind || eqType == 'First Kind';
    final systemPrompt = phaseSystemPrompt ?? _defaultPhaseSystem(firstKind);
    final perSection = heavyPhase
        ? (firstKind ? 1900 : 2100)
        : (firstKind ? 1500 : 1700);
    final maxTokens =
        (perSection * (iterationCount + 2)).clamp(4000, 30000);

    // Reasoning models think internally before answering and routinely take
    // longer per call than a plain chat model. Either way the single
    // response now covers every iteration, so the budget scales with
    // iterationCount on top of the per-model base.
    final timeoutSec = isReasoningModel(openAiSolveModel)
        ? 280 + 30 * iterationCount
        : 120 + 15 * iterationCount;

    final content = await _chatCompletion(
      systemPrompt: systemPrompt,
      userContent: question,
      maxTokens: maxTokens,
      timeoutSec: timeoutSec,
    );

    if (content.isEmpty) {
      return const ['No solution returned'];
    }

    return parseVimResponseInIsolate(content);
  }

  Future<String> _chatCompletion({
    required String systemPrompt,
    required String userContent,
    required int maxTokens,
    required int timeoutSec,
  }) async {
    final response = await _postChat(
      model: openAiSolveModel,
      systemPrompt: systemPrompt,
      userContent: userContent,
      maxTokens: maxTokens,
      timeoutSec: timeoutSec,
    );

    if (response.statusCode != 200) {
      throw Exception(_apiErrorMessage(response));
    }

    return _extractMessageContent(response.body);
  }

  static String _defaultPhaseSystem(bool firstKind) {
    final kind = firstKind ? 'FIRST' : 'SECOND';
    return 'You solve Volterra $kind KIND integral equations using VIM only.\n'
        'Output ONLY the single ##SECTION requested.\n'
        'Use ##LABEL: Set up → Substitute → Integrate → Simplify → Result.\n'
        'Plain Unicode math (∫₀ˣ, x², (2/3)x³) — NEVER LaTeX. Exact fractions only.\n'
        'Result line must have NO unevaluated ∫.\n'
        '${firstKind ? "FIRST KIND: y_0=0; y_{n+1}=y_n−(∫G·y_n−f); never y=f+∫." : "SECOND KIND: y_{n+1}=f±∫G·y_n; never y_{n+1}=y_n−R."}';
  }

  /// Reasoning models: the o-series (o1, o3, o4-mini, ...) and GPT-5 and
  /// later (gpt-5.6-terra, ...) — not gpt-4o/4.1. These reject `temperature`
  /// and `max_tokens` outright (HTTP 400) and require `max_completion_tokens`
  /// instead.
  static bool isReasoningModel(String model) =>
      RegExp(r'^(o\d|gpt-([5-9]|\d{2,}))').hasMatch(model);

  Map<String, dynamic> _chatRequestBody({
    required String model,
    required String systemPrompt,
    required String userContent,
    required int maxTokens,
  }) {
    final body = <String, dynamic>{
      'model': model,
      'messages': [
        {'role': 'system', 'content': systemPrompt},
        {'role': 'user', 'content': userContent},
      ],
    };
    if (isReasoningModel(model)) {
      // Reasoning models spend part of this budget on hidden reasoning
      // tokens (billed, not shown) before any visible output — give them
      // materially more headroom than a non-reasoning model needs, or the
      // visible answer can be truncated to nothing.
      body['max_completion_tokens'] = maxTokens + 8000;
    } else {
      body['temperature'] = 0;
      body['max_tokens'] = maxTokens;
    }
    return body;
  }

  String _extractMessageContent(String responseBody) {
    final data = jsonDecode(responseBody) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw Exception('OpenAI: no choices in response');
    }
    final choice = choices.first as Map<String, dynamic>;
    final message = choice['message'] as Map<String, dynamic>?;
    final content = message?['content']?.toString().trim() ?? '';
    if (content.isNotEmpty) return content;

    final finish = choice['finish_reason']?.toString() ?? 'unknown';
    throw Exception('OpenAI returned empty solution ($finish).');
  }

  Future<http.Response> _postChat({
    required String model,
    required String systemPrompt,
    required String userContent,
    required int maxTokens,
    required int timeoutSec,
  }) {
    return _client
        .post(
          Uri.parse('https://api.openai.com/v1/chat/completions'),
          headers: _headers,
          body: jsonEncode(
            _chatRequestBody(
              model: model,
              systemPrompt: systemPrompt,
              userContent: userContent,
              maxTokens: maxTokens,
            ),
          ),
        )
        .timeout(Duration(seconds: timeoutSec));
  }

  static const _sectionPrefix = '##SECTION:';
  static const _labelPrefix = '##LABEL:';

  static List<String> parseVimResponseInIsolate(String content) {
    final result = <String>[];

    for (final line in content.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;

      if (trimmed.startsWith(_sectionPrefix) ||
          trimmed.startsWith(_labelPrefix)) {
        result.add(trimmed);
        continue;
      }

      final clean = trimmed
          .replaceAll(r'\[', '')
          .replaceAll(r'\]', '')
          .replaceAll(r'$$', '')
          .trim();

      if (clean.isNotEmpty && !clean.startsWith('##')) {
        result.add(clean);
      }
    }

    if (!result.any((l) => l.startsWith(_sectionPrefix))) {
      return ['##SECTION:ans', '##LABEL:Solution', ...result];
    }

    return result;
  }

  static String _apiErrorMessage(http.Response response) {
    try {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final err = body['error'];
      if (err is Map && err['message'] != null) {
        return 'OpenAI: ${err['message']}';
      }
    } catch (_) {}
    return 'OpenAI request failed (HTTP ${response.statusCode})';
  }
}
