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
/// o4-mini is a reasoning model — it spends hidden chain-of-thought tokens
/// before answering, which is worth the extra latency for the multi-step
/// symbolic integration/algebra this prompt demands in one shot. Picked over
/// o3 for the speed/cost balance; switch to 'o3' here for more raw reasoning
/// power at higher latency/cost. See openai_service.dart's
/// isReasoningModel()/_chatRequestBody() for the API differences the
/// o-series family requires (max_completion_tokens, no temperature).
const String openAiSolveModel = 'o4-mini';

/// Image scan → equation fields + rawEquation.
const String openAiVisionModel = 'gpt-4o-mini';
