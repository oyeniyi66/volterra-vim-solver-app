// --- App-wide configuration --------------------------------------------
// API key is used only for VIM solving and image scan (OCR).

// ignore_for_file: constant_identifier_names
final String OPENAI_API_KEY =
    "YOUR_OPENAI_API_KEY_HERE";

/// VIM solver - one ##SECTION per API call.
const String openAiSolveModel = 'gpt-4.1';

/// Image scan -> equation fields + rawEquation.
const String openAiVisionModel = 'gpt-4o-mini';
