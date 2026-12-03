// HttpApi against a MockClient: method, path, query, body of every endpoint,
// response parsing, and the mapping of failures to ApiException.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:self_infinity/api/api_exception.dart';
import 'package:self_infinity/api/http_api.dart';
import 'package:self_infinity/api/models.dart';

// -- fixtures ---------------------------------------------------------------

const Map<String, dynamic> courseJson = {
  'id': 1,
  'topic': 'math',
  'source_course': null,
  'source_url': null,
  'created_at': '2026-10-05T03:00:00Z',
};

const Map<String, dynamic> nodeJson = {
  'id': 5,
  'course_id': 1,
  'slug': 'quadratic-equation',
  'title': 'Quadratic Equations',
  'description': '...',
  'status': 'available',
  'node_type': 'concept',
  'mastery_score': null,
};

const Map<String, dynamic> edgeJson = {
  'from_id': 2,
  'to_id': 5,
  'kind': 'contains',
  'is_primary': true,
  'reason': null,
};

const Map<String, dynamic> principleJson = {
  'id': 7,
  'title': 'State the range of the solution first',
  'body':
      'When I talk about the solution of an equation, I first say which number range it lives in.',
  'misconception': 'Thought no real roots means no solution at all',
  'source_session_id': 31,
  'skill_id': 5,
  'skill_title': 'Quadratic Equations',
  'created_at': '2026-10-05T03:20:00Z',
};

const Map<String, dynamic> factsJson = {
  'nodes': {'total': 12, 'mastered': 4, 'available': 3, 'locked': 5},
  'audits': {'total': 6, 'passed': 4, 'failed': 2},
  'misconception_clusters': [],
  'condition': {'days': 0, 'avg_sleep_hours': null, 'avg_stress': null, 'flag': 'unknown'},
};

const Map<String, dynamic> briefingJson = {
  'facts': factsJson,
  'narrative': "You've cleared 4 of 12 nodes.",
  'narrative_generated_at': '2026-10-05T03:30:00Z',
};

const Map<String, dynamic> planJson = {
  'id': 3,
  'suggested_tier': 'medium',
  'context_bucket': 'mid',
  'created_at': '2026-10-05T03:31:00Z',
  'steps': [
    {
      'skill_id': 9,
      'course_id': 1,
      'skill_title': 'Quadratic Functions',
      'node_type': 'concept',
      'rationale': '...',
      'focus_hint': '...',
    },
  ],
};

const Map<String, dynamic> checkinResultJson = {
  'checkin': {
    'date': '2026-10-05',
    'sleep_hours': 6,
    'exercised': false,
    'diet_note': 'lunch: ramen',
    'focus': null,
    'stress': null,
    'transcript': 'Last night I slept six hours ...',
    'source': 'voice',
  },
  'missing_fields': ['focus', 'stress'],
};

// -- harness ------------------------------------------------------------------

http.Response jsonResponse(Object? body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

class Harness {
  Harness(this._respond, {String baseUrl = 'http://127.0.0.1:8000/api'}) {
    api = HttpApi(
      baseUrl: baseUrl,
      client: MockClient((request) async {
        requests.add(request);
        return _respond(request);
      }),
    );
  }

  final http.Response Function(http.Request request) _respond;
  final List<http.Request> requests = [];
  late final HttpApi api;

  http.Request get last => requests.last;
  Object? get lastBody => jsonDecode(last.body);
}

Harness ok(Object? body) => Harness((_) => jsonResponse(body));

Future<ApiException> failure(Future<Object?> Function() call) async {
  try {
    await call();
  } on ApiException catch (e) {
    return e;
  }
  fail('expected an ApiException');
}

void main() {
  group('requests', () {
    test('2 generateCourse: POST /skills/generate with the five settings', () async {
      final h = ok({
        'course': courseJson,
        'nodes': [nodeJson],
        'edges': [edgeJson],
      });
      final r = await h.api.generateCourse(
        const GenerateRequest(
          topic: 'math',
          difficulty: Difficulty.deep,
          searchSyllabus: false,
        ),
      );
      expect(h.last.method, 'POST');
      expect(h.last.url.path, '/api/skills/generate');
      expect(h.lastBody, {
        'topic': 'math',
        'difficulty': 'deep',
        'search_syllabus': false,
      });
      expect(r.course.id, 1);
      expect(r.nodes.single.title, 'Quadratic Equations');
      expect(r.edges.single.isPrimary, isTrue);
    });

    test('3 listCourses: GET /courses', () async {
      final h = ok([courseJson]);
      final r = await h.api.listCourses();
      expect(h.last.method, 'GET');
      expect(h.last.url.path, '/api/courses');
      expect(h.last.url.hasQuery, isFalse);
      expect(h.last.body, isEmpty);
      expect(r.single.topic, 'math');
    });

    test('4 getCourseMap: GET /courses/{id}/map', () async {
      final h = ok({
        'course': courseJson,
        'nodes': [nodeJson],
        'edges': [edgeJson],
      });
      final r = await h.api.getCourseMap(3);
      expect(h.last.method, 'GET');
      expect(h.last.url.path, '/api/courses/3/map');
      expect(r.nodes, hasLength(1));
    });

    test('41–45: editing a course answers its map', () async {
      final h = ok({
        'course': courseJson,
        'nodes': [
          {...nodeJson, 'linked_course_id': 4},
        ],
        'edges': [edgeJson],
      });
      void sent(String method, String path, Object? body) {
        expect((h.last.method, h.last.url.path), (method, path));
        expect(h.lastBody, body);
      }

      final edited = await h.api.editSkill(3, title: 'Algebra II');
      sent('PATCH', '/api/skills/3', {'title': 'Algebra II'});
      expect(edited.nodes.single.linkedCourseId, 4);

      await h.api.deleteSkill(3);
      expect((h.last.method, h.last.url.path), ('DELETE', '/api/skills/3'));

      await h.api.addSkillPart(3, title: 'Matrices');
      sent('POST', '/api/skills/3/children', {'title': 'Matrices'});

      await h.api.groupSkillParts(3);
      expect((h.last.method, h.last.url.path), ('POST', '/api/skills/3/group'));

      await h.api.linkSkill(3, null);
      sent('PUT', '/api/skills/3/link', {'course_id': null});

      await h.api.applySyllabus(1, uploadIds: [7]);
      sent('POST', '/api/courses/1/syllabus', {
        'upload_ids': [7],
      });
    });

    test('5 listSkills: GET /skills with and without course_id', () async {
      final h = ok([nodeJson]);
      await h.api.listSkills(courseId: 3);
      expect(h.last.method, 'GET');
      expect(h.last.url.path, '/api/skills');
      expect(h.last.url.queryParameters, {'course_id': '3'});
      final r = await h.api.listSkills();
      expect(h.last.url.path, '/api/skills');
      expect(h.last.url.hasQuery, isFalse);
      expect(r.single.id, 5);
    });

    test('7 startAudit: POST /skills/{id}/audits {mode}', () async {
      final h = ok({
        'session': {
          'id': 31,
          'skill_id': 5,
          'node_position': 'leaf',
          'status': 'active',
          'score': null,
          'gaps': [],
          'comment': null,
          'turns': [
            {'role': 'auditor', 'content': 'q'},
          ],
        },
        'opening_question': 'q',
      });
      await h.api.startAudit(5);
      expect(h.last.method, 'POST');
      expect(h.last.url.path, '/api/skills/5/audits');
      expect(h.lastBody, {'mode': 'day'});
      final r = await h.api.startAudit(5, mode: 'night');
      expect(h.lastBody, {'mode': 'night'});
      expect(r.session.id, 31);
      expect(r.openingQuestion, 'q');
    });

    test('8 submitTurn: POST /audits/{id}/turns {content} → probe or verdict', () async {
      final probe = ok({'type': 'probe', 'question': 'Why is that?'});
      final r1 = await probe.api.submitTurn(31, 'Here is my explanation');
      expect(probe.last.method, 'POST');
      expect(probe.last.url.path, '/api/audits/31/turns');
      expect(probe.lastBody, {'content': 'Here is my explanation'});
      expect(r1, isA<ProbeResult>());
      expect((r1 as ProbeResult).question, 'Why is that?');

      final verdict = ok({
        'type': 'verdict',
        'passed': true,
        'score': 82,
        'gaps': [],
        'comment': 'ok',
        'unlocked_skill_ids': [6, 7],
        'reward_amount': 22,
        'reward_multiplier': 1.1,
      });
      final r2 = await verdict.api.submitTurn(31, 'x') as VerdictResult;
      expect(r2.passed, isTrue);
      expect(r2.unlockedSkillIds, [6, 7]);
      expect(r2.rewardAmount, 22);
    });

    test('9 submitReflection: POST /audits/{id}/reflection {reflection}', () async {
      final h = ok(principleJson);
      final r = await h.api.submitReflection(31, "I didn't think about the range");
      expect(h.last.method, 'POST');
      expect(h.last.url.path, '/api/audits/31/reflection');
      expect(h.lastBody, {'reflection': "I didn't think about the range"});
      expect(r.title, 'State the range of the solution first');
    });

    test('getAudit: GET /audits/{id}', () async {
      final h = ok({
        'id': 31,
        'skill_id': 5,
        'node_position': 'leaf',
        'status': 'failed',
        'score': 45,
        'gaps': ['No reason given'],
        'evidence': [
          {'gap': 'No reason given', 'said': 'It just works', 'right': 'The range is fixed'},
        ],
        'principle': principleJson,
        'skill_title': 'Quadratic Equations',
        'created_at': '2026-10-05T03:20:00Z',
      });
      final r = await h.api.getAudit(31);
      expect(h.last.method, 'GET');
      expect(h.last.url.path, '/api/audits/31');
      expect(r.evidence.single.said, 'It just works');
      expect(r.principle!.title, 'State the range of the solution first');
    });

    test('13 getBriefing: GET /narrator/briefing', () async {
      final h = ok(briefingJson);
      final r = await h.api.getBriefing();
      expect(h.last.method, 'GET');
      expect(h.last.url.path, '/api/narrator/briefing');
      expect(r.narrative, "You've cleared 4 of 12 nodes.");
    });

    test(
      '17 createSearchPlan: POST /skills/{id}/search-plan with gap or misconception_id',
      () async {
        final h = ok({
          'id': 2,
          'skill_id': 5,
          'gap': 'g',
          'queries': ['a', 'b'],
          'items': [
            {'title': 't', 'url': 'https://example.org/1', 'snippet': 's', 'reason': 'r'},
          ],
          'created_at': '2026-10-05T03:40:00Z',
        });
        final r = await h.api.createSearchPlan(5, gap: 'when the discriminant is negative');
        expect(h.last.method, 'POST');
        expect(h.last.url.path, '/api/skills/5/search-plan');
        expect(h.lastBody, {'gap': 'when the discriminant is negative'});
        expect(r.items.single.url, 'https://example.org/1');

        await h.api.createSearchPlan(5, misconceptionId: 7);
        expect(h.lastBody, {'misconception_id': 7});
      },
    );

    test('a trailing slash in the base URL is harmless', () async {
      final h = Harness((_) => jsonResponse([courseJson]), baseUrl: 'http://example.test/api/');
      await h.api.listCourses();
      expect(h.last.url.toString(), 'http://example.test/api/courses');
    });
  });

  group('responses', () {
    test(
      'non-ASCII text (“curly quotes”, 한글) is decoded as UTF-8 even without a charset',
      () async {
        final h = Harness(
          (_) => http.Response.bytes(
            utf8.encode(jsonEncode({...principleJson, 'title': '“Quoted” title — 한글'})),
            200,
            headers: {'content-type': 'text/plain'},
          ),
        );
        final p = await h.api.submitReflection(1, 'x');
        expect(p.title, '“Quoted” title — 한글');
      },
    );

    test('a 2xx body that does not match the contract becomes an ApiException', () async {
      final h = ok({'unexpected': true});
      final e = await failure(() => h.api.listCourses());
      expect(e.statusCode, 200);
      expect(e.userMessage, ApiException.unknownText);

      final h2 = ok({'course': courseJson}); // nodes/edges missing is tolerated...
      final map = await h2.api.getCourseMap(1);
      expect(map.nodes, isEmpty);

      final h3 = ok({'id': 'not-a-number'});
      final e3 = await failure(() => h3.api.getCourseMap(1));
      expect(e3.statusCode, 200);
    });
  });

  group('errors', () {
    Harness failing(int status, Object? body) => Harness((_) => jsonResponse(body, status));

    test('invalid JSON in a 2xx body becomes an ApiException', () async {
      final h = Harness((_) => http.Response('<html>nope</html>', 200));
      final e = await failure(() => h.api.getBriefing());
      expect(e.statusCode, 200);
    });

    test('422 with the FastAPI list body', () async {
      final h = failing(422, {
        'detail': [
          {
            'loc': ['body', 'message'],
            'msg': 'String should have at least 1 character',
            'type': 'string_too_short',
          },
        ],
      });
      final e = await failure(() => h.api.sendChat(''));
      expect(e.statusCode, 422);
      expect(e.serverMessage, contains('at least 1 character'));
      expect(e.userMessage, 'Please check what you entered.');
    });

    test('other statuses and non-JSON error bodies', () async {
      final h500 = failing(500, {'detail': 'boom'});
      final e500 = await failure(() => h500.api.getBriefing());
      expect(e500.statusCode, 500);
      expect(e500.userMessage, 'Something went wrong.');

      final html = Harness((_) => http.Response('<html>Bad Gateway</html>', 502));
      final eHtml = await failure(() => html.api.getBriefing());
      expect(eHtml.statusCode, 502);
      expect(eHtml.userMessage, ApiException.aiFailureText);

      final empty = Harness((_) => http.Response('', 503));
      final eEmpty = await failure(() => empty.api.getBriefing());
      expect(eEmpty.statusCode, 503);
      expect(eEmpty.serverMessage, isNull);
    });

    test('400 with a known message is translated to English', () async {
      const known = {
        'skill is locked': 'This node is locked. Clear the nodes before it first.',
        'audit session is already closed': 'This audit has already ended.',
        'reflection is only accepted for a failed audit':
            'Lesson cards can only be made after a failed audit.',
        'reflection already submitted for this audit': 'The lesson card is already made.',
        'No node is available yet. Generate a course or pass an existing node first.':
            'No node is ready yet. Make a world first.',
        'A gap or misconception id is required. Search targets a specific gap only.':
            'Pick a gap or misconception to search for.',
      };
      for (final entry in known.entries) {
        final h = failing(400, {'detail': entry.key});
        final e = await failure(() => h.api.startAudit(1));
        expect(e.statusCode, 400);
        expect(e.serverMessage, entry.key);
        expect(e.userMessage, entry.value, reason: entry.key);
      }
    });

    test('400 with an unknown message gets the generic English text', () async {
      final h = failing(400, {'detail': 'something else'});
      final e = await failure(() => h.api.startAudit(1));
      expect(e.userMessage, "You can't do that right now.");
    });

    test('404', () async {
      final h = failing(404, {'detail': 'course not found'});
      final e = await failure(() => h.api.getCourseMap(99));
      expect(e.statusCode, 404);
      expect(e.serverMessage, 'course not found');
      expect(e.userMessage, "We couldn't find that.");
    });

    test('502', () async {
      final h = failing(502, {
        'detail': 'The auditor is temporarily unavailable. Please try again.',
      });
      final e = await failure(() => h.api.submitTurn(1, 'x'));
      expect(e.statusCode, 502);
      expect(e.userMessage, 'Something went wrong on our side. Please try again.');
    });

    test('a network failure has no status code', () async {
      final api = HttpApi(
        client: MockClient((_) async => throw http.ClientException('Connection refused')),
      );
      final e = await failure(() => api.listCourses());
      expect(e.statusCode, isNull);
      expect(e.isNetworkError, isTrue);
      expect(e.userMessage, "Can't reach the server. Check your connection.");
    });

    test('any other exception from the transport is a network failure', () async {
      final api = HttpApi(client: MockClient((_) async => throw const FormatException('bad')));
      final e = await failure(() => api.getBriefing());
      expect(e.statusCode, isNull);
    });

    test('a timeout is a network failure', () async {
      final api = HttpApi(
        timeout: const Duration(milliseconds: 20),
        client: MockClient((_) => Completer<http.Response>().future),
      );
      final e = await failure(() => api.getBriefing());
      expect(e.statusCode, isNull);
      expect(e.serverMessage, contains('timed out'));
    });
  });

  group('ApiException', () {
    test('userMessage never leaks the server message', () {
      const e = ApiException(502, 'secret internal detail');
      expect(e.userMessage, isNot(contains('secret')));
      expect(const ApiException(500, 'x').userMessage, ApiException.unknownText);
      expect(const ApiException(401).userMessage, ApiException.signedOutText);
      expect(const ApiException(403).userMessage, ApiException.unknownText);
      expect(const ApiException.network().userMessage, ApiException.networkText);
    });

    test('known 400 messages are matched ignoring case and surrounding spaces', () {
      expect(
        const ApiException(400, '  Skill is locked ').userMessage,
        'This node is locked. Clear the nodes before it first.',
      );
    });

    test('toString is informative', () {
      expect(const ApiException(404, 'skill not found').toString(), contains('404'));
      expect(const ApiException.network('down').toString(), contains('no response'));
    });
  });

  group('the model an account runs on, and what the calls cost', () {
    const status = {
      'provider': 'claude',
      'model': 'claude-haiku-5-5',
      'choices': [
        {'id': 'openai', 'model': 'gpt-6-luna', 'available': true},
        {'id': 'claude', 'model': 'claude-haiku-5-5', 'available': false},
      ],
    };

    test('GET /llm: the provider in use and the two to choose from', () async {
      final h = ok(status);
      final llm = await h.api.getLlm();
      expect((h.last.method, h.last.url.path), ('GET', '/api/llm'));
      expect((llm.provider, llm.model), ('claude', 'claude-haiku-5-5'));
      expect([for (final c in llm.choices) (c.id, c.available)], [('openai', true), ('claude', false)]);
    });

    test('PUT /llm sends the choice', () async {
      final h = ok(status);
      expect((await h.api.setLlm('claude')).provider, 'claude');
      expect((h.last.method, h.last.url.path), ('PUT', '/api/llm'));
      expect(h.lastBody, {'provider': 'claude'});
    });

    test('GET /voice: the Guide\'s voice and the audits\'; anything else is Live', () async {
      final h = ok({'available': true, 'guide': 'realtime', 'audit': 'turns'});
      final v = await h.api.getVoice();
      expect((h.last.method, h.last.url.path), ('GET', '/api/voice'));
      expect((v.available, v.guide, v.audit), (true, 'realtime', 'turns'));
      final odd = await ok({'available': true, 'guide': 'turns', 'audit': 'realtime'}).api.getVoice();
      expect((odd.guide, odd.audit), ('live', 'live'));
    });

    test('PUT /voice sends only the voices given', () async {
      final h = ok({'available': true, 'guide': 'live', 'audit': 'turns'});
      expect((await h.api.setVoice(audit: 'turns')).audit, 'turns');
      expect((h.last.method, h.last.url.path), ('PUT', '/api/voice'));
      expect(h.lastBody, {'audit': 'turns'});
      await h.api.setVoice(guide: 'realtime', audit: 'live');
      expect(h.lastBody, {'guide': 'realtime', 'audit': 'live'});
    });

    test('GET /dev/llm: every call priced on one model', () async {
      final h = ok({
        'totals': {'calls': 1},
        'all_on': [
          {'provider': 'openai', 'model': 'gpt-6-luna', 'cost': 0.0123},
          {'provider': 'claude', 'model': 'claude-haiku-5-5', 'cost': 0.02},
        ],
      });
      final llm = await h.api.getDevLlm();
      expect([for (final r in llm.allOn) (r.provider, r.model, r.cost)], [
        ('openai', 'gpt-6-luna', 0.0123),
        ('claude', 'claude-haiku-5-5', 0.02),
      ]);
      expect((await ok({'totals': {'calls': 1}}).api.getDevLlm()).allOn, isEmpty);
    });

    test('GET /dev/llm: totals, by model, by agent, per audit', () async {
      final h = ok({
        'totals': {'calls': 12, 'failed': 1, 'cost': 0.0042, 'avg_cost': 0.00038, 'unpriced_calls': 2},
        'providers': [
          {
            'provider': 'openai', 'model': 'gpt-6-luna', 'calls': 10, 'failed': 1,
            'input_tokens': 20000, 'cached_tokens': 8000, 'output_tokens': 3000,
            'avg_ms': 2400.0, 'cost': 0.0042, 'avg_cost': 0.00042,
          },
          {'provider': 'deepseek', 'model': 'deepseek-chat', 'calls': 2, 'failed': 0, 'cost': null, 'avg_cost': null},
        ],
        'agents': [
          {
            'agent': 'auditor', 'provider': 'openai', 'model': 'gpt-6-luna', 'calls': 6,
            'avg_input_tokens': 2100.0, 'avg_output_tokens': 310.0, 'avg_ms': 2600.0,
            'cost': 0.003, 'avg_cost': 0.0005,
          },
        ],
        'audits': [
          {'provider': 'openai', 'model': 'gpt-6-luna', 'audits': 2, 'avg_calls': 3.0, 'avg_cost': 0.0015},
        ],
      });
      final llm = await h.api.getDevLlm();
      expect((h.last.method, h.last.url.path), ('GET', '/api/dev/llm'));
      expect((llm.calls, llm.failed, llm.cost, llm.avgCost, llm.unpricedCalls), (12, 1, 0.0042, 0.00038, 2));
      final luna = llm.providers.first;
      expect((luna.calls, luna.failed, luna.avgInputTokens, luna.avgOutputTokens), (10, 1, 2000, 300));
      expect((llm.providers.last.cost, llm.providers.last.avgCost), (null, null)); // no list price
      expect((llm.agents.single.agent, llm.agents.single.avgInputTokens), ('auditor', 2100));
      expect((llm.audits.single.audits, llm.audits.single.avgCalls, llm.audits.single.avgCost), (2, 3, 0.0015));
    });

    test('getLearner: GET /learner', () async {
      final h = ok({
        'ability': 0.12,
        'target_chance': 0.75,
        'judge_false_pass': 0.05,
        'judge_false_fail': 0.3,
        'nodes': [
          {'skill_id': 3, 'title': 'U-Net', 'chance': 0.62},
        ],
      });
      final m = await h.api.getLearner();
      expect((h.last.method, h.last.url.path), ('GET', '/api/learner'));
      expect((m.ability, m.nodes.single.chance), (0.12, 0.62));
      expect(m.history, isEmpty);
    });

    test('GET /dev/voice: a GPT-Live session in its two parts; a server from before has none', () async {
      final totals = {
        'guide_sessions': 1, 'guide_minutes': 2.0, 'guide_cost': 0.1, 'guide_all_live': 0.1,
        'guide_all_realtime': 0.14, 'realtime_per_minute': 0.072,
        'audit_sessions': 2, 'audit_minutes': 9.0, 'audit_cost': 0.3,
      };
      final before = await ok({'totals': totals, 'sessions': <Object>[]}).api.getDevVoice();
      expect((before.auditLiveSessions, before.guideLiveBackendCost, before.auditLiveCostPerSession), (0, 0, null));
      expect((before.auditAllLive, before.auditAllTurns, before.turnsPerMinute, before.turnsRateMeasured), (null, null, null, false));
      final now = await ok({
        'totals': {
          ...totals,
          'guide_live_voice_cost': 0.1, 'guide_live_backend_cost': 0.002, 'guide_cost_per_session': 0.102,
          'audit_live_sessions': 1, 'audit_live_minutes': 4.0, 'audit_live_voice_cost': 0.2,
          'audit_live_backend_cost': 0.003, 'audit_live_cost_per_session': 0.203,
          'audit_turns_cost_per_session': 0.085,
          'audit_all_live': 0.61, 'audit_all_turns': 0.21, 'turns_per_minute': 0.015, 'turns_rate_measured': true,
        },
        'sessions': [
          {
            'id': 3, 'kind': 'audit', 'model': 'gpt-live-1', 'started_at': '2026-10-12T03:00:00Z',
            'minutes': 4.0, 'turns': 5, 'audio_in': 0, 'audio_out': 0, 'cached_share': null,
            'cost': 0.203, 'backend_cost': 0.003, 'other_cost': null,
          },
        ],
      }).api.getDevVoice();
      expect((now.guideLiveVoiceCost, now.guideLiveBackendCost, now.guideCostPerSession), (0.1, 0.002, 0.102));
      expect((now.auditLiveSessions, now.auditLiveVoiceCost, now.auditLiveBackendCost), (1, 0.2, 0.003));
      expect((now.auditLiveCostPerSession, now.auditTurnsCostPerSession), (0.203, 0.085));
      expect((now.auditAllLive, now.auditAllTurns, now.turnsPerMinute, now.turnsRateMeasured), (0.61, 0.21, 0.015, true));
      expect((now.sessions.single.kind, now.sessions.single.backendCost), ('audit', 0.003));
    });
  });

  group('voice (#35)', () {
    test('GET /voice says which voice the Guide opens', () async {
      expect(await ok({'available': true, 'guide': 'live'}).api.guideVoice(), 'live');
      expect(await ok({'available': true, 'guide': 'realtime'}).api.guideVoice(), 'realtime');
      expect(await ok({'available': true}).api.guideVoice(), 'live'); // a server from before
      expect(await ok({'available': false, 'guide': 'live'}).api.guideVoice(), isNull);
      // The audit: GPT-Live unless the server says turns.
      expect(await ok({'available': true, 'audit': 'live'}).api.auditVoice(), 'live');
      expect(await ok({'available': true, 'audit': 'turns'}).api.auditVoice(), 'turns');
      expect(await ok({'available': true}).api.auditVoice(), 'live'); // a server from before
      expect(await ok({'available': false, 'audit': 'live'}).api.auditVoice(), isNull);
    });

    test('GET /voice', () async {
      final h = ok({'available': true});
      expect(await h.api.voiceAvailable(), isTrue);
      expect(h.last.method, 'GET');
      expect(h.last.url.path, '/api/voice');
    });

    test('POST /voice/transcribe uploads the recording', () async {
      http.BaseRequest? sent;
      final api = HttpApi(
        client: MockClient.streaming((request, body) async {
          sent = request;
          final bytes = await body.toBytes();
          expect(utf8.decode(bytes, allowMalformed: true), contains('filename="speech.webm"'));
          return http.StreamedResponse(
            Stream.value(utf8.encode(jsonEncode({'text': 'hello there'}))),
            200,
          );
        }),
      );
      expect(await api.transcribe(Uint8List.fromList([1, 2]), filename: 'speech.webm'), 'hello there');
      expect(sent!.method, 'POST');
      expect(sent!.url.path, '/api/voice/transcribe');
    });

    test('POST /voice/speech returns the MP3 bytes', () async {
      final h = Harness(
        (_) => http.Response.bytes([0xff, 0xf3, 1], 200, headers: {'content-type': 'audio/mpeg'}),
      );
      expect(await h.api.speech('hi'), [0xff, 0xf3, 1]);
      expect(h.last.url.path, '/api/voice/speech');
      expect(h.lastBody, {'text': 'hi'});
    });

    test('no voice on the server is a 503', () async {
      final h = Harness((_) => jsonResponse({'detail': 'voice is not configured'}, 503));
      final e = await failure(() => h.api.speech('hi'));
      expect(e.statusCode, 503);
    });
  });

  group('lasting facts (#40)', () {
    const fact = {
      'id': 3,
      'category': 'health',
      'text': 'Knee injury',
      'source': 'said',
      'created_at': '2026-10-08T03:00:00Z',
      'ended_at': null,
      'replaces_id': null,
    };

    test('POST /life/facts', () async {
      final h = ok(fact);
      final r = await h.api.addLifeFact('Knee injury', category: FactCategory.health);
      expect(h.last.method, 'POST');
      expect(h.last.url.path, '/api/life/facts');
      expect(h.lastBody, {'text': 'Knee injury', 'category': 'health'});
      expect((r.id, r.category, r.said, r.endedAt), (3, FactCategory.health, true, null));
    });

    test('PATCH /life/facts/{id} sends only what is given', () async {
      final h = ok({...fact, 'ended_at': '2026-10-09T03:00:00Z'});
      final r = await h.api.editLifeFact(3, ended: true);
      expect(h.last.method, 'PATCH');
      expect(h.last.url.path, '/api/life/facts/3');
      expect(h.lastBody, {'ended': true});
      expect(r.endedAt, DateTime.utc(2026, 10, 9, 3));

      await h.api.editLifeFact(3, text: 'Knee recovering', category: FactCategory.other);
      expect(h.lastBody, {'text': 'Knee recovering', 'category': 'other'});
    });

    test('DELETE /life/facts/{id}', () async {
      final h = Harness((_) => http.Response('', 204));
      await h.api.deleteLifeFact(3);
      expect(h.last.method, 'DELETE');
      expect(h.last.url.path, '/api/life/facts/3');
    });
  });
}
