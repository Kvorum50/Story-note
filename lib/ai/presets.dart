/// Готовые нейросети. kind: gemini, openai (совместимый формат) или claude.
class Preset {
  const Preset(
    this.id,
    this.name,
    this.kind,
    this.url,
    this.model,
    this.site, {
    this.keyId,
    this.models = const [],
  });

  final String id, name, kind, url, model, site;
  final String? keyId; // если ключ общий с другой нейросетью
  final List<String> models; // подсказки названий
}

/// Названия моделей быстро устаревают — их можно менять в настройках.
/// Здесь только разумные значения по умолчанию.
const presets = [
  Preset(
    'gemini',
    'Gemini',
    'gemini',
    '',
    'gemini-2.5-flash',
    'aistudio.google.com',
  ),
  Preset(
    'gemma',
    'Gemma',
    'gemini',
    '',
    'gemma-3-27b-it',
    'aistudio.google.com',
    keyId: 'gemini',
    models: ['gemma-3-27b-it', 'gemma-3-12b-it'],
  ),
  Preset(
    'deepseek',
    'DeepSeek',
    'openai',
    'https://api.deepseek.com/chat/completions',
    'deepseek-chat',
    'platform.deepseek.com',
  ),
  Preset(
    'openai',
    'OpenAI',
    'openai',
    'https://api.openai.com/v1/chat/completions',
    'gpt-4o-mini',
    'platform.openai.com',
  ),
  Preset(
    'openrouter',
    'OpenRouter',
    'openai',
    'https://openrouter.ai/api/v1/chat/completions',
    '',
    'openrouter.ai/keys',
  ),
  Preset(
    'groq',
    'Groq',
    'openai',
    'https://api.groq.com/openai/v1/chat/completions',
    '',
    'console.groq.com',
  ),
  Preset(
    'mistral',
    'Mistral',
    'openai',
    'https://api.mistral.ai/v1/chat/completions',
    'mistral-small-latest',
    'console.mistral.ai',
  ),
  Preset(
    'claude',
    'Claude',
    'claude',
    'https://api.anthropic.com/v1/messages',
    'claude-3-5-haiku-latest',
    'platform.claude.com',
  ),
  Preset('custom', 'Свой адрес', 'openai', '', '', ''),
];
