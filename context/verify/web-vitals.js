// Sparkle's Core Web Vitals snippet (docs/quality-programme-design.md
// § Core Web Vitals, read from the browser walk). The E2E runner (agents/e2e-runner-agent.md § Core Web Vitals) runs this file, unchanged, through
// mcp__claude-in-chrome__javascript_tool, whose "result of the last expression is returned
// automatically". It is never written or edited by a model: the runner reads it and passes its
// text as it is.
//
// Each run, on the page it runs in:
//   1. The first time in a document, it starts four PerformanceObservers with `buffered: true`,
//      which copies the entries the browser already recorded into the observer's buffer inside
//      observe() itself (https://w3c.github.io/performance-timeline/#observe-method):
//      largest-contentful-paint, layout-shift, event (durationThreshold 16, the lowest allowed;
//      the default is 104 ms, https://developer.mozilla.org/en-US/docs/Web/API/PerformanceObserver/observe)
//      and first-input. (A buffered `event` entry is one the browser kept, which it does only at
//      104 ms or more; shorter interactions before the first run are not seen. They are inside
//      INP's "good" band, so they can only matter through the one-in-50 rule below.)
//   2. Every time, it empties those buffers with takeRecords() (synchronous, so no callback has
//      to have run), and returns one line of raw numbers for the document so far:
//
//        sparkle-web-vitals/1 doc=<timeOrigin> lcp=<ms|none|hidden|unsupported> cls=<score|unsupported> inp=<ms|none|unsupported> interactions=<n> seal=<8 hex>
//
// The numbers follow web.dev's definitions (https://web.dev/articles/vitals and the LCP, CLS and
// INP articles), not a library:
//   lcp  the last largest-contentful-paint entry recorded before the page was first hidden,
//        from activationStart (prerendered pages). `hidden` when the page was hidden before any
//        entry ("those pages should be ignored when calculating LCP", web.dev/articles/lcp);
//        `none` when no entry was recorded; `unsupported` when the browser reports no LCP or no
//        visibility-state entries, so a hidden load could not be told apart.
//   cls  the largest session window of layout shifts without recent input: a window takes
//        shifts "with less than 1-second in between each shift and a maximum of 5 seconds for
//        the total window duration" (web.dev/articles/cls). 0 is a real reading.
//   inp  interactions are event entries grouped by interactionId (0 is not an interaction,
//        https://developer.mozilla.org/en-US/docs/Web/API/PerformanceEventTiming/interactionId),
//        each the longest duration in its group; INP is the worst, ignoring "one highest
//        interaction for every 50 interactions" (web.dev/articles/inp). `none` when no
//        interaction was recorded: hovering and scrolling are not interactions.
//   seal FNV-1a (32-bit) over the line before " seal=", so scripts/web-vitals.sh can tell a line
//        that was changed on its way into the runner's JSON. It proves the copy, not the page:
//        anyone who knows FNV-1a can seal a line, so it catches a slip, not a forger.
// A document run twice gives two lines with one doc=; the script keeps the last (the most input).
(() => {
  const PO = window.PerformanceObserver;
  const types = (PO && PO.supportedEntryTypes) || [];
  const has = (t) => types.indexOf(t) !== -1;
  let s = window.__sparkleWebVitals;
  if (!s || s.origin !== performance.timeOrigin) {
    s = { origin: performance.timeOrigin, lcp: [], shifts: [], inter: new Map(), obs: [] };
    window.__sparkleWebVitals = s;
    const keep = (list) => {
      for (const e of list) {
        if (e.entryType === 'largest-contentful-paint') s.lcp.push(e.startTime);
        else if (e.entryType === 'layout-shift') { if (!e.hadRecentInput) s.shifts.push([e.startTime, e.value]); }
        else if (e.interactionId > 0) s.inter.set(e.interactionId, Math.max(s.inter.get(e.interactionId) || 0, e.duration));
      }
    };
    const watch = (type, extra) => {
      if (!has(type)) return;
      const o = new PO((list) => keep(list.getEntries()));
      o.observe(Object.assign({ type: type, buffered: true }, extra || {}));
      s.obs.push(o);
    };
    s.keep = keep;
    watch('largest-contentful-paint');
    watch('layout-shift');
    watch('event', { durationThreshold: 16 });
    watch('first-input');
  }
  for (const o of s.obs) s.keep(o.takeRecords());

  let lcp = 'unsupported';
  if (has('largest-contentful-paint') && has('visibility-state')) {
    let hidden = Infinity;
    for (const v of performance.getEntriesByType('visibility-state')) {
      if (v.name === 'hidden' && v.startTime < hidden) hidden = v.startTime;
    }
    const nav = performance.getEntriesByType('navigation')[0];
    const act = (nav && nav.activationStart) || 0;
    const seen = s.lcp.filter((t) => t < hidden);
    if (seen.length) lcp = String(Math.round(Math.max(0, seen[seen.length - 1] - act)));
    else lcp = hidden < Infinity ? 'hidden' : 'none';
  }

  let cls = 'unsupported';
  if (has('layout-shift')) {
    const sh = s.shifts.slice().sort((a, b) => a[0] - b[0]);
    let best = 0, cur = 0, first = 0, last = 0;
    for (const [t, v] of sh) {
      if (cur > 0 && t - last < 1000 && t - first < 5000) cur += v;
      else { cur = v; first = t; }
      last = t;
      if (cur > best) best = cur;
    }
    cls = best.toFixed(4);
  }

  let inp = 'unsupported';
  const lat = Array.from(s.inter.values()).sort((a, b) => b - a);
  if (has('event')) inp = lat.length ? String(Math.round(lat[Math.min(lat.length - 1, Math.floor(lat.length / 50))])) : 'none';

  const body = 'sparkle-web-vitals/1 doc=' + performance.timeOrigin.toFixed(3) + ' lcp=' + lcp + ' cls=' + cls +
    ' inp=' + inp + ' interactions=' + lat.length;
  let h = 0x811c9dc5;
  for (let i = 0; i < body.length; i++) { h ^= body.charCodeAt(i); h = Math.imul(h, 0x01000193) >>> 0; }
  return body + ' seal=' + ('0000000' + h.toString(16)).slice(-8);
})()
