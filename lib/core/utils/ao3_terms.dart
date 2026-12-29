import 'dart:convert';

/// Consentimiento de AO3 ya leído y aceptado por el usuario.
///
/// El script sólo actúa sobre los dos avisos comprobados en el sitio oficial:
/// los términos de 2024 (dos casillas + «I agree/consent to these Terms») y el
/// aviso de contenido adulto («Yes, Continue»). Nunca intenta resolver un reto
/// de Cloudflare: si aparece uno, lo detecta y devuelve [Ao3Consent.challenge]
/// para que el usuario lo complete manualmente.
class Ao3Consent {
  const Ao3Consent({
    required this.stage,
    required this.action,
    required this.detail,
  });

  final String stage;
  final String action;
  final String detail;

  static const String challenge = 'challenge';
  static const String terms = 'terms';
  static const String adult = 'adult';
  static const String ready = 'ready';
  static const String unknown = 'unknown';

  bool get isChallenge => stage == challenge;
  bool get acted => action == 'terms_submitted' || action == 'adult_confirmed';

  factory Ao3Consent.parse(Object? raw) {
    try {
      final map = jsonDecode(raw.toString()) as Map<String, dynamic>;
      return Ao3Consent(
        stage: map['stage']?.toString() ?? unknown,
        action: map['action']?.toString() ?? 'none',
        detail: map['detail']?.toString() ?? '',
      );
    } catch (_) {
      return const Ao3Consent(
        stage: unknown,
        action: 'none',
        detail: 'Could not read the AO3 page state',
      );
    }
  }
}

/// Devuelve una expresión JS que inspecciona la página y, si [act] es true,
/// marca las dos casillas, pulsa «I agree/consent to these Terms» y confirma
/// «Yes, Continue». El resultado es un JSON con `stage`, `action` y `detail`.
String ao3ConsentScript({required bool act}) =>
    '''
(() => {
  const act = $act;
'''
    r'''
  const result = (stage, action = 'none', detail = '') =>
    JSON.stringify({stage, action, detail});
  const norm = t => (t || '').replace(/\s+/g, ' ').trim();
  // El WebView en segundo plano está INVISIBLE: visibilityState puede ser
  // 'hidden', pero el layout sigue calculado y getClientRects() funciona.
  const visible = el => {
    const s = getComputedStyle(el);
    return el.getClientRects().length > 0 &&
      s.visibility !== 'hidden' && s.display !== 'none';
  };
  if (/Just a moment|Checking your browser|Attention Required|Verify you are human/i
        .test(norm(document.title)) ||
      document.querySelector('#cf-browser-verification, .cf-challenge-running, #challenge-running')) {
    return result('challenge', 'none', 'Cloudflare verification is required');
  }
  if (location.origin !== 'https://archiveofourown.org') {
    return result('unknown', 'none', 'Unexpected origin: ' + location.origin);
  }

  const submit = [...document.querySelectorAll('button, input[type="submit"]')]
    .find(el => visible(el) &&
      norm(el.innerText || el.value || '') === 'I agree/consent to these Terms');
  if (submit) {
    const root = submit.form ||
      submit.closest('#tos_prompt, #tos-agreement, [role="dialog"], #main') ||
      document;
    const boxes = [...root.querySelectorAll('input[type="checkbox"]')]
      .filter(el => visible(el) && !el.disabled);
    const label = el => norm(
      [...(el.labels || [])].map(l => l.innerText).join(' ') ||
      el.closest('p, li')?.innerText || '');
    const terms = boxes.find(el => label(el).startsWith(
      'I have read & understood the 2024 Terms of Service'));
    const privacy = boxes.find(el => label(el).startsWith(
      'By checking this box, you consent to the processing of your personal data'));
    if (boxes.length !== 2 || !terms || !privacy || terms === privacy) {
      return result('terms', 'none',
        'AO3 terms checkboxes changed; manual confirmation needed');
    }
    if (!act) return result('terms', 'none', '2024 AO3 terms consent pending');
    for (const box of [terms, privacy]) {
      if (!box.checked) box.click();
    }
    if (!terms.checked || !privacy.checked) {
      return result('terms', 'none', 'Could not check the AO3 consent boxes');
    }
    submit.click();
    return result('terms', 'terms_submitted', 'Submitted 2024 AO3 terms consent');
  }

  const body = norm(document.body ? document.body.innerText : '');
  const adult = [...document.querySelectorAll('a, button, input[type="submit"]')]
    .find(el => visible(el) && norm(el.innerText || el.value || '') === 'Yes, Continue');
  if (adult && /adult content/i.test(body)) {
    if (!act) return result('adult', 'none', 'Adult content confirmation pending');
    adult.click();
    return result('adult', 'adult_confirmed', 'Confirmed adult content notice');
  }
  return result('ready', 'none', '');
})()
''';
