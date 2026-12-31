// Voices of the campaign: node tools/story/voices.mjs [ru|en] [line id prefix ...]
// Gemini 3.8 Flash-Lite TTS, tier "flex" (half the price, answers in minutes), one take a line -> voice/story/<lang>/<id>.wav
// Lines that are already there are skipped: delete a file to record it again. Then: python3 tools/story/pack.py
// The key: GEMINI_KEY_PAID or GEMINI_KEY in the environment. voice/story/usage.json counts the tokens.
import { readFileSync, writeFileSync, existsSync, mkdirSync } from 'fs';
const root = new URL('../../', import.meta.url).pathname, story = JSON.parse(readFileSync(root + 'data/story.json'));
const args = process.argv.slice(2), langs = ['ru', 'en'].filter((l) => !args.some((a) => ['ru', 'en'].includes(a)) || args.includes(l)), only = args.filter((a) => !['ru', 'en'].includes(a));
const key = process.env.GEMINI_KEY_PAID || process.env.GEMINI_KEY, model = process.env.TTS || 'gemini-3.8-flash-lite-tts', LANG = { ru: 'native Russian', en: 'English' };
const log = root + 'voice/story/usage.json', use = existsSync(log) ? JSON.parse(readFileSync(log)) : { text: 0, audio: 0, lines: 0 };
const jobs = langs.flatMap((l) => { mkdirSync(`${root}voice/story/${l}`, { recursive: true }); return Object.entries(story.lines).map(([id, x]) => [l, id, x]); })
    .filter(([l, id]) => (!only.length || only.some((p) => id.startsWith(p))) && !existsSync(`${root}voice/story/${l}/${id}.wav`));
console.log(jobs.length, 'lines to record');
let stop = false;
const one = async ([l, id, x]) => {
    const c = story.cast[x.who], style = `${LANG[l]} speech, ${x.style || c.style}`;
    for (let i = 0; i < 6 && !stop; i++) {
        const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, { method: 'POST', headers: { 'Content-Type': 'application/json', 'x-goog-api-key': key }, signal: AbortSignal.timeout(900000),
            body: JSON.stringify({ serviceTier: process.env.TIER || 'flex', contents: [{ role: 'user', parts: [{ text: x[l + '_say'] || x[l], speech_metadata: { style } }] }], generationConfig: { responseModalities: ['AUDIO'], speechConfig: { voiceConfig: { voice: c.voice } } } }) }).catch((e) => ({ status: e.message, json: async () => ({}) }));
        const d = await r.json().catch(() => ({})), a = d.candidates?.[0]?.content?.parts?.find((p) => p.inlineData)?.inlineData;
        if (a) {
            writeFileSync(`${root}voice/story/${l}/${id}.wav`, Buffer.from(a.data, 'base64'));
            use.text += d.usageMetadata?.promptTokenCount || 0; use.audio += d.usageMetadata?.candidatesTokenCount || 0; use.lines++; use.tier = d.usageMetadata?.serviceTier; writeFileSync(log, JSON.stringify(use));
            console.log('ok', l, id, d.usageMetadata?.serviceTier, d.usageMetadata?.candidatesTokenCount); return;
        }
        console.log(l, id, r.status, (d.error?.message || JSON.stringify(d)).slice(0, 400));
        if (/per ?day|PerDay/i.test(JSON.stringify(d))) { stop = true; return; }
        await new Promise((s) => setTimeout(s, r.status === 503 ? 20000 * (i + 1) : 8000));
    }
};
const run = async () => { while (jobs.length && !stop) await one(jobs.shift()); };
await Promise.all([run(), run(), run(), run()]);
console.log(stop ? 'STOPPED: the limit of the day' : 'done', JSON.stringify(use));
