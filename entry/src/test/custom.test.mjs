import test from 'node:test';
import assert from 'node:assert/strict';
import { normalizeCustomUrl, validateCustomResource, buildCustomResource,
  parseSharedResource, CUSTOM_TITLE_MAX, CUSTOM_LEVELS } from '../main/ets/service/custom.ts';
import { buildTodayPlan, localDate } from '../main/ets/service/plan.ts';

test('parses a typical Douyin share text into title and clean url', () => {
  const text = '8.76 复制打开抖音，看看【每日英语的作品】每天学 5 句日常口语 https://v.douyin.com/iRNBho6u/ 复制此链接，打开Dou音搜索，直接观看视频！';
  const p = parseSharedResource(text);
  assert.equal(p.url, 'https://v.douyin.com/iRNBho6u/');
  assert.equal(p.title, '每天学 5 句日常口语');
  assert.equal(p.message, '');
});
test('parses Douyin share text with trailing code token and no caption', () => {
  const a = parseSharedResource('3.21 复制打开抖音，看看【英语老师的作品】的图文作品 https://v.douyin.com/abcDEF/ 08/16 a@A.gO');
  assert.equal(a.url, 'https://v.douyin.com/abcDEF/');
  assert.equal(a.title, '英语老师');
  assert.equal(a.message, '');
  const b = parseSharedResource('长按复制此条消息，打开抖音搜索，查看TA的更多作品。 https://v.douyin.com/xyz123/');
  assert.equal(b.url, 'https://v.douyin.com/xyz123/');
  assert.equal(b.message, '');
  assert.equal(b.title, '抖音分享');
});
test('parses ShareKit text with clipped caption and trailing random code tokens', () => {
  const raw = '5.87 【抖音精选】点击链接or复制打开app，看看【阿x香a的图文作品】GPT等等Ai大模型！网页插件教程✨。强烈推荐As... https://v.douyin.com/PYf7QBH-Nd0/ :1pm 07/25 VLJ:/ m@d.AT ';
  const p = parseSharedResource(raw);
  assert.equal(p.url, 'https://v.douyin.com/PYf7QBH-Nd0/');
  assert.equal(p.title, 'GPT等等Ai大模型！网页插件教程✨。强烈推荐');
  assert.equal(p.message, '');
});
test('shared text without scheme or without link is handled', () => {
  const bare = parseSharedResource('English listening practice v.douyin.com/abc123/');
  assert.equal(bare.url, 'https://v.douyin.com/abc123/');
  assert.ok(bare.title.includes('English listening practice'));
  const none = parseSharedResource('复制打开抖音，看看【作者的作品】只有文字没有链接');
  assert.equal(none.url, '');
  assert.ok(none.message.includes('链接'));
});
test('shared title is capped to the validation limit and falls back when empty', () => {
  const long = parseSharedResource('标题'.repeat(40) + ' https://example.com/a');
  assert.equal(long.title.length <= CUSTOM_TITLE_MAX, true);
  const empty = parseSharedResource('https://example.com/a');
  assert.equal(empty.url, 'https://example.com/a');
  assert.equal(empty.title, '抖音分享');
});
test('url normalization keeps http/https and prefixes missing scheme with https', () => {
  assert.equal(normalizeCustomUrl('https://example.com/path?a=1#x'), 'https://example.com/path?a=1#x');
  assert.equal(normalizeCustomUrl('http://example.com'), 'http://example.com');
  assert.equal(normalizeCustomUrl('  bbc.co.uk/learningenglish  '), 'https://bbc.co.uk/learningenglish');
  assert.equal(normalizeCustomUrl('www.example.org:8080/a'), 'https://www.example.org:8080/a');
});
test('url normalization rejects unsafe or unusable input', () => {
  assert.equal(normalizeCustomUrl(''), '');
  assert.equal(normalizeCustomUrl('   '), '');
  assert.equal(normalizeCustomUrl('javascript:alert(1)'), '');
  assert.equal(normalizeCustomUrl('data:text/html,hi'), '');
  assert.equal(normalizeCustomUrl('ftp://example.com'), '');
  assert.equal(normalizeCustomUrl('https://'), '');
  assert.equal(normalizeCustomUrl('https:///path'), '');
  assert.equal(normalizeCustomUrl('https://nodot'), '');
  assert.equal(normalizeCustomUrl('https://exa mple.com'), '');
  assert.equal(normalizeCustomUrl('https://user@example.com'), '');
  assert.equal(normalizeCustomUrl('https://example.com/' + 'a'.repeat(600)), '');
});
test('validation trims title, reports friendly message per problem', () => {
  const ok = validateCustomResource('  BBC 6 Minute English  ', 'bbc.co.uk/learningenglish');
  assert.equal(ok.ok, true); assert.equal(ok.title, 'BBC 6 Minute English');
  assert.equal(ok.url, 'https://bbc.co.uk/learningenglish'); assert.equal(ok.message, '');
  const noTitle = validateCustomResource('   ', 'https://example.com');
  assert.equal(noTitle.ok, false); assert.ok(noTitle.message.includes('名称'));
  const noUrl = validateCustomResource('My link', '  ');
  assert.equal(noUrl.ok, false); assert.ok(noUrl.message.includes('链接'));
  const badUrl = validateCustomResource('My link', 'javascript:alert(1)');
  assert.equal(badUrl.ok, false); assert.ok(badUrl.message.includes('http'));
  const longTitle = validateCustomResource('a'.repeat(CUSTOM_TITLE_MAX + 1), 'https://example.com');
  assert.equal(longTitle.ok, false); assert.ok(longTitle.message.includes(String(CUSTOM_TITLE_MAX)));
});
test('custom resource is a custom-role alternative available at every level', () => {
  const r = buildCustomResource('custom-1', 'My Link', 'https://example.com', 'listening');
  assert.equal(r.role, 'custom'); assert.equal(r.custom, true); assert.equal(r.skill, 'listening');
  assert.equal(r.provider, '我的资源'); assert.deepEqual(r.levels, CUSTOM_LEVELS);
});
test('custom link appears in same-skill alternatives but never becomes primary', () => {
  const now = new Date(2026, 11, 19, 12).getTime();
  const builtin = (id, skill, role = 'primary') => ({ id, skill, role, title: id, provider: id,
    url: 'https://example.org', levels: ['A1', 'A2', 'B1', 'B2'], minutes: 8, steps: [],
    reachability: 'reachable', custom: false });
  const resources = [builtin('l1', 'listening'), builtin('s1', 'speaking'),
    builtin('r1', 'reading'), builtin('r2', 'reading'),
    buildCustomResource('custom-1', 'Mine', 'https://example.com', 'reading'),
    buildCustomResource('custom-2', 'Mine2', 'https://example.net', 'listening')];
  for (const level of ['A1', 'A2', 'B1', 'B2']) {
    const plan = buildTodayPlan(now, level, 25, [], {}, [], resources);
    const reading = plan.tasks.find((task) => task.skill === 'reading');
    const listening = plan.tasks.find((task) => task.skill === 'listening');
    assert.equal(reading.resource.id, 'r1');
    assert.ok(reading.alternatives.some((item) => item.id === 'custom-1' && item.custom));
    assert.ok(!reading.alternatives.some((item) => item.id === 'custom-2'));
    assert.ok(listening.alternatives.some((item) => item.id === 'custom-2'));
    assert.equal(listening.resource.id, 'l1');
    const speaking = plan.tasks.find((task) => task.skill === 'speaking');
    assert.ok(speaking.alternatives.every((item) => item.role !== 'custom'));
  }
});
test('chosen custom link is remembered for today after check-in and stays selectable later', () => {
  const now = new Date(2026, 11, 19, 12).getTime();
  const builtin = { id: 'l1', skill: 'listening', role: 'primary', title: 'l1', provider: 'l1',
    url: 'https://example.org', levels: ['A1'], minutes: 8, steps: [], reachability: 'reachable', custom: false };
  const custom = buildCustomResource('custom-1', 'Mine', 'https://example.com', 'listening');
  const log = { date: localDate(now), skill: 'listening', resourceId: 'custom-1',
    completedAt: now, ratingType: 'self', ratingValue: '听懂 30–70%' };
  const plan = buildTodayPlan(now, 'A1', 25, [], {}, [log], [builtin, custom]);
  const listening = plan.tasks.find((task) => task.skill === 'listening');
  assert.equal(listening.completed, true);
  assert.equal(listening.resource.id, 'custom-1');
  assert.ok(listening.alternatives.some((item) => item.id === 'l1'));
  assert.ok(!listening.alternatives.some((item) => item.id === 'custom-1'));
  const nextDay = buildTodayPlan(now + 86400000, 'A1', 25, [], {}, [log], [builtin, custom]);
  const next = nextDay.tasks.find((task) => task.skill === 'listening');
  assert.equal(next.resource.id, 'l1');
  assert.ok(!next.alternatives.some((item) => item.id === 'l1'));
  assert.ok(next.alternatives.some((item) => item.id === 'custom-1'));
});
