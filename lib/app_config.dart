// ─── App-wide configuration ───────────────────────────────────────────────────
// API key is used only for VIM solving and image scan (OCR).
// The real key lives in app_secrets.dart, which is gitignored and never
// committed. See app_secrets.example.dart for the template.

// ignore_for_file: constant_identifier_names
import 'app_secrets.dart';

final String OPENAI_API_KEY = openAiApiKeySecret;

/// VIM solver — ONE API call per solve (every ##SECTION: y0, y1…yN, ans —
/// requested together, see VimPrompts.fullSolvePrompt). Paired with the one
/// OCR call in openAiVisionModel, that's exactly 2 API calls per equation.
/// gpt-5.6-terra is a reasoning model — it spends hidden chain-of-thought
/// tokens before answering, which is worth the extra latency for the
/// multi-step symbolic integration/algebra this prompt demands in one shot.
/// It is OpenAI's recommended replacement for o4-mini (shut down
/// 2026-10-23). See openai_service.dart's isReasoningModel()/
/// _chatRequestBody() for the API differences reasoning models require
/// (max_completion_tokens, no temperature).
const String openAiSolveModel = 'gpt-5.6-terra';

/// Image scan → equation fields + rawEquation.
const String openAiVisionModel = 'gpt-4o-mini';
