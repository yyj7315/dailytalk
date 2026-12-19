// Validation and construction helpers for learner-added alternative resources.
// Everything here is pure so it can be unit tested outside the device.

export const CUSTOM_TITLE_MAX = 40;
export const CUSTOM_URL_MAX = 500;
export const CUSTOM_LEVELS: string[] = ['A1', 'A2', 'B1', 'B2'];

export interface CustomCheck {
  ok: boolean;
  title: string;
  url: string;
  message: string;
}

export interface CustomResourceFields {
  id: string;
  title: string;
  provider: string;
  url: string;
  skill: string;
  levels: string[];
  minutes: number;
  steps: string[];
  role: string;
  reachability: string;
  custom: boolean;
}

const SCHEME_PATTERN = /^([a-zA-Z][a-zA-Z0-9+.-]*):\/\//;
const HOST_PATTERN = /^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+(:\d{1,5})?$/i;

// Accepts http/https links; a link typed without a scheme defaults to https.
// Anything else (javascript:, data:, file:, spaces, missing host) is rejected.
export function normalizeCustomUrl(raw: string): string {
  const value = raw.trim();
  if (!value) return '';
  if (/\s/.test(value)) return '';
  if (value.length > CUSTOM_URL_MAX) return '';
  let candidate = value;
  const scheme = SCHEME_PATTERN.exec(candidate);
  if (!scheme) {
    candidate = 'https://' + candidate;
  } else {
    const name = scheme[1].toLowerCase();
    if (name !== 'http' && name !== 'https') return '';
  }
  const rest = candidate.replace(SCHEME_PATTERN, '');
  if (!rest || rest.startsWith('/')) return '';
  let hostEnd = rest.length;
  const slashes = rest.indexOf('/');
  if (slashes >= 0 && slashes < hostEnd) hostEnd = slashes;
  const question = rest.indexOf('?');
  if (question >= 0 && question < hostEnd) hostEnd = question;
  const hash = rest.indexOf('#');
  if (hash >= 0 && hash < hostEnd) hostEnd = hash;
  const host = rest.substring(0, hostEnd);
  if (!host) return '';
  const at = host.indexOf('@');
  if (at >= 0) return '';
  if (!HOST_PATTERN.test(host)) return '';
  return candidate;
}

export function validateCustomResource(title: string, rawUrl: string): CustomCheck {
  const name = title.trim();
  if (!name) return { ok: false, title: '', url: '', message: '请填写资源名称' };
  if (name.length > CUSTOM_TITLE_MAX) {
    return { ok: false, title: '', url: '', message: '资源名称请控制在 ' + CUSTOM_TITLE_MAX + ' 字以内' };
  }
  if (!rawUrl.trim()) return { ok: false, title: name, url: '', message: '请填写链接地址' };
  const url = normalizeCustomUrl(rawUrl);
  if (!url) {
    return { ok: false, title: name, url: '', message: '请填写 http:// 或 https:// 开头的有效网址，例如 https://example.com' };
  }
  return { ok: true, title: name, url: url, message: '' };
}

export function buildCustomResource(id: string, title: string, url: string, skill: string): CustomResourceFields {
  return {
    id: id,
    title: title,
    provider: '我的资源',
    url: url,
    skill: skill,
    levels: CUSTOM_LEVELS.slice(),
    minutes: 8,
    steps: [],
    role: 'custom',
    reachability: 'custom',
    custom: true
  };
}

export interface SharedParse {
  url: string;
  title: string;
  message: string;
}

const URL_PATTERN = /https?:\/\/[^\s"'<>，。；、！？）】]+/i;
const URL_PATTERN_ALL = /https?:\/\/[^\s"'<>，。；、！？）】]+/gi;
const BARE_LINK_PATTERN = /^[a-z0-9-]+(\.[a-z0-9-]+)+(\/[^\s]*)?$/i;

function cleanSharedTitle(text: string): string {
  let value = text;
  // Drop links and common Douyin / Xiaohongshu share boilerplate.
  value = value.replace(URL_PATTERN_ALL, ' ');
  value = value.replace(/复制打开抖音[^，。,!！]*[，。,!！]?/g, ' ');
  value = value.replace(/复制此链接[^，。,!！]*[，。,!！]?/g, ' ');
  value = value.replace(/打开(?:Dou|抖)音搜索[^，。,!！]*[，。,!！]?/gi, ' ');
  value = value.replace(/直接观看视频[！!。]*/g, ' ');
  value = value.replace(/长按复制此条消息[^，。,!！]*[，。,!！]?/g, ' ');
  value = value.replace(/查看TA的更多作品[^，。,!！]*[，。,!！]?/gi, ' ');
  // Prefer the caption typed after the 【author】 block when present.
  const bracketEnd = value.lastIndexOf('】');
  if (bracketEnd >= 0) value = value.substring(bracketEnd + 1);
  value = value.replace(/的图文作品|的作品/g, ' ');
  const tokens = value.split(/\s+/);
  const kept: string[] = [];
  for (const token of tokens) {
    const item = token.trim();
    if (!item) continue;
    if (/^\d+([\/:.\-]\d+)+[.。!！]?$/.test(item)) continue;
    if (/^[a-z0-9]{1,4}[:：]$/i.test(item)) continue;
    // Douyin attaches random codes around the link, e.g. ":1pm" and "VLJ:/".
    if (/^[:：][a-z0-9]{1,4}$/i.test(item) && /[a-z]/i.test(item)) continue;
    if (/^[a-z0-9]{1,4}[:：]\/$/i.test(item)) continue;
    if (item.indexOf('@') >= 0 && !/[\u4e00-\u9fa5]/.test(item)) continue;
    kept.push(item);
  }
  let title = kept.join(' ').trim();
  title = title.replace(/^[\s，。！？、,.!?:：;；~～\-—·]+/, '');
  // System-share captions are clipped with "..."; drop the marker and any
  // half-cut Latin word right before it (e.g. "强烈推荐As..." -> "强烈推荐").
  const clipped = /(\.\.\.|…)\s*$/.test(title);
  if (clipped) title = title.replace(/(\.\.\.|…)+\s*$/, '');
  title = title.replace(/[\s，。！？、,.!?:：;；~～\-—·]+$/, '');
  if (clipped) {
    title = title.replace(/([\u4e00-\u9fa5][\s，。！？、,.!?:：;；]*)[A-Za-z]{1,8}$/, '$1').trim();
    title = title.replace(/[\s，。！？、,.!?:：;；~～\-—·]+$/, '');
  }
  if (title === '图文作品' || title === '作品' || title === '视频' || title === '的') title = '';
  // Fall back to the author block when the caption was empty or generic.
  if (!title) {
    const bracket = /【([^】]+)】/.exec(text);
    if (bracket) title = bracket[1].replace(/的图文作品|的作品|的视频/g, '').trim();
    if (title === '图文作品' || title === '作品' || title === '视频' || title === '的') title = '';
  }
  if (title.length > CUSTOM_TITLE_MAX) title = title.substring(0, CUSTOM_TITLE_MAX).trim();
  if (!title) title = '抖音分享';
  return title;
}

// Parses the text people copy from Douyin and similar apps:
// "8.76 复制打开抖音，看看【作者的作品】每天学 5 句英语 https://v.douyin.com/xxxx/ ..."
export function parseSharedResource(text: string): SharedParse {
  const raw = (text || '').trim();
  if (!raw) return { url: '', title: '', message: '没有收到分享内容' };
  let matched = '';
  const match = URL_PATTERN.exec(raw);
  if (match) {
    matched = match[0].replace(/[.,;:!?]+$/, '');
  }
  let url = matched ? normalizeCustomUrl(matched) : '';
  if (!url) {
    for (const token of raw.split(/\s+/)) {
      const cleaned = token.replace(/[，。；、！？)）】"'<>]/g, '').replace(/[.,;:!?]+$/, '');
      if (BARE_LINK_PATTERN.test(cleaned)) {
        url = normalizeCustomUrl(cleaned);
        if (url) { matched = cleaned; break; }
      }
    }
  }
  const title = cleanSharedTitle(raw);
  if (!url) return { url: '', title: title, message: '没有识别到 http/https 链接，请手动粘贴或填写网址' };
  return { url: url, title: title, message: '' };
}
