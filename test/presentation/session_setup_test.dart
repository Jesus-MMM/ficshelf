import 'package:ficshelf/core/services/ao3_session_bootstrap.dart';
import 'package:ficshelf/core/utils/ao3_terms.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Consent script handles only the two reviewed AO3 prompts', () {
    final script = ao3ConsentScript(act: true);
    expect(script, contains('const act = true;'));
    expect(
      script,
      contains('I have read & understood the 2024 Terms of Service'),
    );
    expect(
      script,
      contains(
        'By checking this box, you consent to the processing of your personal data',
      ),
    );
    expect(script, contains("'I agree/consent to these Terms'"));
    expect(script, contains("'Yes, Continue'"));
    expect(script, contains('submit.click()'));
    expect(script, contains('adult.click()'));
    expect(
      script,
      contains("location.origin !== 'https://archiveofourown.org'"),
    );
    expect(script, contains("return result('challenge'"));
  });

  test('Consent script can inspect the page without acting', () {
    expect(ao3ConsentScript(act: false), contains('const act = false;'));
  });

  test('Consent result parses the JS report', () {
    final consent = Ao3Consent.parse(
      '{"stage":"terms","action":"terms_submitted","detail":"ok"}',
    );
    expect(consent.stage, Ao3Consent.terms);
    expect(consent.acted, isTrue);
    expect(Ao3Consent.parse('not json').stage, Ao3Consent.unknown);
    expect(
      Ao3Consent.parse('{"stage":"challenge","action":"none"}').isChallenge,
      isTrue,
    );
  });

  test('Session is ready once the four expected cookies are present', () {
    expect(sessionCookiesReady(0), isFalse);
    expect(sessionCookiesReady(3), isFalse);
    expect(sessionCookiesReady(4), isTrue);
    expect(sessionCookiesReady(5), isTrue);
    expect(kExpectedSessionCookies, 4);
  });
}
