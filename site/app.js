/* Stowbar in the browser. Follows the 0.3.0 app: same groups, same labels, same order.
   Everything lives in this page and is gone when it closes. Nothing is sent anywhere. */
{
  const $ = (s, e = document) => e.querySelector(s),
    $$ = (s, e = document) => [...e.querySelectorAll(s)];
  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => '&#' + c.charCodeAt(0) + ';');
  const P = {
    find: 'M8.500 3.500a5 5 0 1 0 0 10 5 5 0 0 0 0-10zM12.200 12.200 16.500 16.500',
    more: 'M4.500 10h.01M10 10h.01M15.500 10h.01',
    copy: 'M7.500 7.500h9v9h-9zM4 12.500V3.500h9',
    ok: 'M4.500 10.500l3.500 3.500 7.500-8',
    x: 'M5.500 5.500l9 9M14.500 5.500l-9 9',
    down: 'M7.500 9l2.500 2.500L12.500 9',
  };
  const ic = (n) =>
    `<svg class="i i-${n}" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="${n === 'more' ? 2.4 : 1.6}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${P[n]}"/></svg>`;
  /* on a phone the shelf sits above the words and stays as it is */
  const narrow = matchMedia('(max-width: 860px)');
  const DAY = 864e5;
  let skip = 0,
    uid = 0;
  /* text, title, group, pinned, number, age in days */
  const SEED = [
    [
      'Your order left us this morning. I’ll send the tracking link as soon as I have it.',
      'Order sent',
      'Replies',
      1,
      1,
      0.1,
    ],
    [
      'Review this change for bugs a user would notice. List each one with the steps to repeat it.',
      'Find real bugs',
      'Prompts',
      1,
      2,
      0.2,
    ],
    [
      'Write a short project update for {{client}}. Cover what changed, what’s next, and *one* question they need to answer.',
      'Client update',
      'Prompts',
      0,
      0,
      0.3,
    ],
    ['Unit 4, 12 Example Lane\nFitzroy VIC 3065', '', 'Replies', 0, 0, 0.5],
    ['**Monday**\n- Invoice the studio\n- Book the van\n- Reply to Priya', '', 'Unsorted', 0, 0, 0.1],
    ['`git switch main && git pull`', '', 'Unsorted', 0, 0, 0.6],
    ['The second quote is the one we agreed on.', '', 'Unsorted', 0, 0, 1.2],
  ];
  const S = {
    keep: 7,
    clip: 'Thursday at 3.30 works for me. See you at the loading dock.',
    items: [],
    subs: new Set(),
    tell(e = {}) {
      this.subs.forEach((f) => f(e));
    },
    get(id) {
      return this.items.find((i) => i.id === id);
    },
    add(text, o = {}) {
      text = text.trim();
      let i = this.items.find((x) => x.text === text);
      if (i) i.t = Date.now();
      else
        this.items.push(
          (i = {
            id: 'i' + ++uid,
            text,
            title: '',
            group: 'Unsorted',
            pin: false,
            num: 0,
            t: Date.now(),
            ...o,
          }),
        );
      return i;
    },
    copy(ids) {
      this.clip = ids.map((id) => this.get(id).text).join('\n\n');
      try {
        navigator.clipboard?.writeText(this.clip)?.catch(() => {});
      } catch {}
      this.tell({ copied: ids });
    },
    live() {
      return this.items.filter(
        (i) =>
          i.pin || i.group !== 'Unsorted' || !this.keep || i.t + this.keep * DAY > Date.now() + skip * DAY,
      );
    },
    sections(q = '') {
      q = q.trim().toLowerCase();
      const L = this.live()
          .filter((i) => (i.title + ' ' + i.text + ' ' + i.group).toLowerCase().includes(q))
          .sort((a, b) => b.t - a.t),
        G = [
          'Prompts',
          ...[...new Set(this.items.map((i) => i.group))]
            .filter((g) => g !== 'Prompts' && g !== 'Unsorted')
            .sort(),
          'Unsorted',
        ];
      return [
        ['Pinned', L.filter((i) => i.pin).sort((a, b) => a.num - b.num)],
        ...G.map((g) => [g, L.filter((i) => !i.pin && i.group === g)]),
      ].filter((s) => s[1].length);
    },
    groups() {
      return [
        'Prompts',
        ...[...new Set(this.items.map((i) => i.group))]
          .filter((g) => g !== 'Prompts' && g !== 'Unsorted')
          .sort(),
        'Unsorted',
      ];
    },
  };
  SEED.forEach(([text, title, group, pin, num, d]) =>
    S.add(text, { title, group, pin: !!pin, num, t: Date.now() - d * DAY }),
  );
  const on = (f) => {
    S.subs.add(f);
    return () => S.subs.delete(f);
  };
  const name = (i) => i.title || i.text.replace(/[*`]/g, '').split('\n')[0].slice(0, 48);
  const look = (i) =>
    (i.title ? `<b>${esc(i.title)}.</b> ` : '') +
    esc(i.text)
      .replace(/`([^`]+)`/g, '<code>$1</code>')
      .replace(/\*\*([^*]+)\*\*/g, '<b>$1</b>')
      .replace(/\*([^*\n]+)\*/g, '<em>$1</em>')
      .replace(/\{\{([\w ]+)\}\}/g, '<mark>$1</mark>')
      .replace(/^- /gm, '• ');
  /* o.bare leaves out the circle and the menu. o.still draws them, but only the text can be pressed. */
  const part = (o, cls, attrs, inner) =>
    o.bare
      ? ''
      : o.still
        ? `<span class="${cls}" aria-hidden="true">${inner}</span>`
        : `<button type="button" class="${cls}" ${attrs}>${inner}</button>`;
  const card = (i, o) =>
    `<article class="c ${o.sel?.includes(i.id) ? 'sel' : ''} ${i.pin ? 'pin' : ''}" data-id="${i.id}">${part(o, 'o', `data-do="pick" aria-pressed="${!!o.sel?.includes(i.id)}" aria-label="Select ${esc(name(i))}"`, `<span>${ic('ok')}</span>`)}<button type="button" class="t" data-do="copy" aria-label="Copy ${esc(name(i))}"><span>${look(i)}</span></button>${i.num ? `<small>⌘${i.num}</small>` : ''}${part(o, 'm', `data-do="menu" aria-label="More for ${esc(name(i))}" title="More"`, ic('more'))}</article>`;
  const flash = (host, id) => {
    const c = $(`.c[data-id="${id}"]`, host);
    if (!c || $('.done', c)) return;
    const d = document.createElement('i');
    d.className = 'done';
    d.textContent = 'Copied';
    c.append(d);
    setTimeout(() => d.remove(), 1500);
  };

  /* the shelf in the menu bar */
  function shelf(el, { notes }) {
    let q = '',
      dest = 'Unsorted',
      sel = [],
      gone = [],
      t;
    el.classList.add('panel');
    const n = ++uid;
    el.innerHTML = `<div class="col"><div class="top"><label class="find">${ic('find')}<input type="text" id="find${n}" placeholder="Search" aria-label="Search" autocomplete="off" spellcheck="false"></label></div><div class="ls"></div><div class="tip" role="status"></div><div class="bot"></div></div>`;
    const ls = $('.ls', el),
      bot = $('.bot', el),
      tip = $('.tip', el);
    const say = (m, undo) => {
      tip.innerHTML = m
        ? `<span>${esc(m)}</span>${undo ? '<button type="button" data-do="undo">Undo</button>' : ''}`
        : '';
      clearTimeout(t);
      if (m)
        t = setTimeout(
          () => {
            tip.innerHTML = '';
            gone = [];
          },
          undo ? 8000 : 3000,
        );
    };
    const list = () => {
      sel = sel.filter((id) => S.live().some((i) => i.id === id));
      const was = ls.contains(document.activeElement) && document.activeElement,
        at = was && [was.closest('[data-id]')?.dataset.id, was.dataset.do];
      ls.innerHTML =
        S.sections(q)
          .map(
            ([h, L]) =>
              `<h4 class="g-${h === 'Pinned' ? 'pin' : ''}">${esc(h)}</h4>${L.map((i) => card(i, { sel })).join('')}`,
          )
          .join('') ||
        `<p class="none">${q ? '<b>Nothing matches</b>Try fewer words.' : '<b>Nothing here yet</b>Copy some text, then stash it here.'}</p>`;
      /* drawing the list again must not lose the keyboard's place */
      if (at) $(`[data-id="${at[0]}"] [data-do="${at[1]}"]`, ls)?.focus({ preventScroll: true });
    };
    const foot = () => {
      if (sel.length)
        bot.innerHTML = `<div class="box row2"><b>${sel.length} selected</b><span class="sp"></span><button type="button" class="tb" data-do="clear">Clear</button><button type="button" class="pb" data-do="together">${sel.length === 1 ? 'Copy' : 'Copy Together'}</button></div>`;
      else {
        bot.innerHTML = `<div class="box"><textarea rows="1" id="new${n}" placeholder="Add a note or a prompt" aria-label="Add a note or a prompt"></textarea><div class="row2"><button type="button" class="tb" data-do="dest" title="Choose where new items go.">${esc(dest)}${ic('down')}</button><span class="sp"></span><button type="button" class="pb" data-do="save">Stash Clipboard</button></div></div>`;
        const ta = $('textarea', bot),
          b = $('.pb', bot);
        ta.oninput = () => {
          b.textContent = ta.value.trim() ? 'Save' : 'Stash Clipboard';
        };
        ta.onkeydown = (e) => {
          if (e.key === 'Enter' && !e.shiftKey) {
            e.preventDefault();
            b.click();
          }
        };
      }
    };
    const draw = () => {
      list();
      foot();
    };
    const menu = (a, rows) => {
      $('.pop', el)?.remove();
      const m = document.createElement('div');
      m.className = 'pop';
      m.innerHTML = rows.map((r, k) => `<button type="button" data-k="${k}">${esc(r[0])}</button>`).join('');
      el.append(m);
      const r = a.getBoundingClientRect(),
        h = el.getBoundingClientRect();
      m.style.left = Math.max(8, Math.min(h.width - 218, r.right - h.left - 200)) + 'px';
      m.style.top = Math.max(8, Math.min(h.height - rows.length * 32 - 20, r.bottom - h.top + 2)) + 'px';
      m.onkeydown = (e) => {
        if (e.key !== 'Escape') return;
        e.stopPropagation();
        m.remove();
        a.focus({ preventScroll: true });
      };
      m.onclick = (e) => {
        const k = e.target.dataset.k;
        if (k == null) return;
        e.stopPropagation();
        m.remove();
        const id = a.closest('[data-id]')?.dataset.id;
        rows[k][1]();
        /* go back to the card, or to Undo if the card has gone */
        if (document.activeElement === document.body)
          (
            $(id ? `[data-id="${id}"] .m` : '[data-do="dest"]', el) ||
            $('[data-do="undo"]', tip) ||
            $('input', el)
          ).focus({ preventScroll: true });
      };
      $('button', m).focus({ preventScroll: true });
    };
    const act = {
      copy(id) {
        S.copy([id]);
        flash(el, id);
      },
      pick(id) {
        sel = sel.includes(id) ? sel.filter((x) => x !== id) : [...sel, id];
        draw();
      },
      clear() {
        const last = sel.at(-1);
        sel = [];
        draw();
        $(`[data-id="${last}"] .o`, ls)?.focus({ preventScroll: true });
      },
      together() {
        const k = sel.length;
        if (!k) return;
        S.copy(sel);
        act.clear();
        say(k === 1 ? 'Copied.' : `${k} copied as one.`);
      },
      undo() {
        const back = gone.at(-1)?.id;
        S.items.push(...gone);
        gone = [];
        S.tell();
        say('Restored.');
        $(`[data-id="${back}"] .m`, ls)?.focus({ preventScroll: true });
      },
      save() {
        const ta = $('textarea', bot),
          typed = ta?.value.trim(),
          text = typed || S.clip,
          had = S.items.some((i) => i.text === text.trim());
        q = '';
        $('input', el).value = '';
        const i = S.add(text, { group: dest });
        if (dest !== 'Unsorted') i.group = dest;
        if (typed) {
          ta.value = '';
          ta.oninput();
        }
        S.tell({ saved: i });
        say(had ? `Already in ${i.group}. Moved to the top.` : `Saved to ${dest}.`);
        $(`[data-id="${i.id}"]`, ls)?.scrollIntoView?.({ block: 'nearest' });
      },
      dest(id, b) {
        menu(
          b,
          S.groups()
            .map((g) => [
              g,
              () => {
                dest = g;
                foot();
              },
            ]),
        );
      },
      menu(id, b) {
        const i = S.get(id);
        menu(b, [
          ['Copy', () => act.copy(id)],
          [
            i.pin ? 'Unpin' : 'Pin',
            () => {
              i.pin = !i.pin;
              if (!i.pin) i.num = 0;
              S.tell();
            },
          ],
          ...S.groups()
            .filter((g) => g !== i.group)
            .slice(0, 3)
            .map((g) => [
              'Move to ' + g,
              () => {
                i.group = g;
                S.tell();
                say(`Moved to ${g}.`);
              },
            ]),
          ...(narrow.matches ? [] : [['Open as Floating Note', () => notes(id)]]),
          [
            'Delete',
            () => {
              S.items.splice(S.items.indexOf(i), 1);
              gone.push(i);
              S.tell();
              say(gone.length === 1 ? 'Deleted.' : `${gone.length} deleted.`, true);
            },
          ],
        ]);
      },
    };
    el.addEventListener('click', (e) => {
      if (!e.target.closest('.pop')) $('.pop', el)?.remove();
      const b = e.target.closest('[data-do]');
      if (b) act[b.dataset.do](b.closest('[data-id]')?.dataset.id, b);
    });
    $('input', el).oninput = (e) => {
      q = e.target.value;
      list();
    };
    el.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') {
        if (sel.length) act.clear();
      }
    });
    draw();
    const off = on((e) => {
      if (e.copied) return;
      const k = sel.length;
      list();
      if (sel.length !== k) foot();
    });
    return {
      off,
      select(ids) {
        sel = ids;
        draw();
      },
    };
  }
  function note(host, id) {
    const i = S.get(id);
    if (!i) return;
    let d = $(`.note[data-n="${id}"]`, host);
    if (d) return d;
    d = document.createElement('div');
    d.className = 'note';
    d.dataset.n = id;
    d.innerHTML = `<div class="nh"><span>${esc(i.group)}</span><span class="sp"></span>${[
      ['copy', 'Copy'],
      ['ok', 'Save'],
      ['x', 'Close'],
    ]
      .map(
        ([k, t]) =>
          `<button type="button" class="ib" data-k="${k}" aria-label="${t}" title="${t}">${ic(k)}</button>`,
      )
      .join(
        '',
      )}</div><textarea aria-label="Floating stash text" spellcheck="false">${esc(i.text)}</textarea>`;
    host.append(d);
    const ta = $('textarea', d),
      s = $('.nh span', d);
    let t;
    const say = (w) => {
      s.textContent = w;
      clearTimeout(t);
      t = setTimeout(() => (s.textContent = i.group), 1200);
    };
    d.onclick = (e) => {
      const k = e.target.closest('[data-k]')?.dataset.k;
      if (k === 'copy') {
        S.clip = ta.value;
        try {
          navigator.clipboard?.writeText(ta.value)?.catch(() => {});
        } catch {}
        say('Copied');
      }
      if (k === 'ok' && ta.value.trim()) {
        i.text = ta.value.trim();
        S.tell();
        say('Saved');
      }
      if (k === 'x') d.remove();
    };
    const nh = $('.nh', d);
    nh.onpointerdown = (e) => {
      if (e.target.closest('button')) return;
      const r = d.getBoundingClientRect(),
        h = host.getBoundingClientRect(),
        dx = e.clientX - r.left,
        dy = e.clientY - r.top;
      nh.setPointerCapture(e.pointerId);
      nh.onpointermove = (m) => {
        d.style.left = Math.max(0, Math.min(h.width - r.width, m.clientX - h.left - dx)) + 'px';
        d.style.top = Math.max(34, Math.min(h.height - 60, m.clientY - h.top - dy)) + 'px';
        d.style.bottom = 'auto';
      };
      nh.onpointerup = nh.onpointercancel = () => {
        nh.onpointermove = null;
      };
    };
    return d;
  }
  /* the prompt picker */
  function picker(el) {
    let q = '',
      at = 0;
    el.classList.add('pick');
    const L = () =>
      S.items.filter(
        (i) =>
          i.group === 'Prompts' &&
          (i.title + ' ' + i.text).toLowerCase().includes(q.trim().replace(/^#/, '').toLowerCase()),
      );
    el.innerHTML = `<label class="pf">${ic('find')}<input type="text" id="pk" placeholder="Search by title, text or #tag" aria-label="Search prompts" autocomplete="off" spellcheck="false"></label><div class="pm"><div class="pl" role="listbox" aria-label="Prompts"></div><div class="pv" aria-label="Preview"></div></div><div class="pt"><span>↑↓ Choose</span><span class="sp"></span><span class="st" role="status"></span><button type="button" class="pb" data-c>Copy ↩\uFE0E</button></div>`;
    const inp = $('input', el),
      draw = () => {
        const l = L();
        at = Math.max(0, Math.min(at, l.length - 1));
        $('.pl', el).innerHTML =
          l
            .map(
              (i, k) =>
                `<button type="button" role="option" tabindex="-1" aria-selected="${k === at}" data-k="${k}">${esc(name(i))}${i.num ? `<small>⌘${i.num}</small>` : ''}</button>`,
            )
            .join('') || '<p class="none"><b>No matches</b>Try fewer words.</p>';
        $('.pv', el).innerHTML = l[at] ? look(l[at]) : '';
        $('[data-c]', el).disabled = !l[at];
      };
    const go = () => {
      const i = L()[at];
      if (!i) return;
      S.copy([i.id]);
      const s = $('.st', el);
      s.textContent = 'Copied';
      setTimeout(() => (s.textContent = ''), 1500);
    };
    inp.oninput = () => {
      q = inp.value;
      at = 0;
      draw();
    };
    inp.onkeydown = (e) => {
      const d = { ArrowDown: 1, ArrowUp: -1 }[e.key];
      if (d) {
        at += d;
        draw();
        e.preventDefault();
      }
      if (e.key === 'Enter') go();
    };
    el.onclick = (e) => {
      const b = e.target.closest('[data-k]');
      if (b) {
        if (+b.dataset.k === at) go();
        else {
          at = +b.dataset.k;
          draw();
        }
      }
      if (e.target.closest('[data-c]')) go();
    };
    draw();
    on((e) => {
      if (!e.copied) draw();
    });
  }
  $$('[data-picker]').forEach(picker);

  /* home: the shelf stays in place while a week goes by */
  const F = $('.home .field'),
    P0 = $('[data-panel]');
  if (F) {
    const sh = shelf(P0, { notes: (id) => note(F, id) }),
      monday = S.items.find((i) => i.text.startsWith('**Monday')).id,
      two = [S.items[0].id, S.items[3].id],
      shots = $$('.ph img', F),
      list = $('.ls', P0);
    let auto,
      at = -1,
      picked = false;
    const WHEN = [
        ['Mon 8:05 am', 0, 0],
        ['Mon 1:20 pm', 1, 0],
        ['Wed 9:40 am', 2, 2],
        ['Thu 6:10 pm', 3, 3],
        ['Fri 4:30 pm', 4, 4],
        ['Mon 8:05 am', 0, 7],
      ],
      ck = $('.clock', F);
    ck.textContent = WHEN[0][0];
    const scene = (n) => {
      if (n === at || narrow.matches) return;
      at = n;
      F.dataset.s = n;
      const [c, k, d] = WHEN[n];
      ck.textContent = c;
      shots.forEach((s, j) => s.classList.toggle('on', j === k));
      skip = d;
      if (auto) {
        auto.remove();
        auto = null;
      }
      if (n === '4') auto = note(F, monday);
      if (n === '3') {
        sh.select(two);
        picked = true;
      } else if (picked) {
        sh.select([]);
        picked = false;
      }
      S.tell();
      /* bring what the words describe into view */
      if (n === '3') $(`.c[data-id="${two[1]}"]`, list)?.scrollIntoView({ block: 'nearest' });
      else list.scrollTop = n === '5' ? list.scrollHeight : 0;
    };
    if ('IntersectionObserver' in window) {
      const io = new IntersectionObserver(
        (es) => es.forEach((e) => e.isIntersecting && scene(e.target.dataset.s)),
        { rootMargin: '-50% 0px -50% 0px' },
      );
      $$('.story section').forEach((s) => io.observe(s));
    }
    const figs = () =>
      $$('.fig').forEach((f) => {
        const k = f.dataset.fig;
        if (k === '4') {
          if (!f.firstChild) note(f, monday);
          return;
        }
        const was = skip;
        skip = k === '5' ? 7 : 0;
        const L = S.sections();
        skip = was;
        f.innerHTML =
          k === '3'
            ? `<div class="panel"><div class="ls">${two
                .map((id) => S.get(id))
                .filter(Boolean)
                .map((i) => card(i, { sel: two, still: true }))
                .join(
                  '',
                )}</div><div class="bot"><div class="box row2"><b>2 selected</b><span class="sp"></span><button type="button" class="pb">Copy Together</button></div></div></div>`
            : `<div class="panel"><div class="ls">${(k === '2' ? L.slice(0, 1) : L)
                .map(
                  ([h, l]) =>
                    `<h4>${esc(h)}</h4>${l
                      .slice(0, 2)
                      .map((i) => card(i, { bare: true }))
                      .join('')}`,
                )
                .join('')}</div></div>`;
      });
    figs();
    on((e) => e.copied || figs());
    $$('.fig').forEach((f) =>
      f.addEventListener('click', (e) => {
        const id = e.target.closest('.t')?.closest('.c').dataset.id,
          ids = id ? [id] : e.target.closest('.pb') ? two.filter((x) => S.get(x)) : [];
        if (ids.length) S.copy(ids);
        ids.forEach((x) => flash(f, x));
      }),
    );
    const pb = $('[data-paste]'),
      ta = $('#paste');
    on((e) => {
      if (e.copied) pb.disabled = false;
    });
    pb.onclick = () => {
      const a = ta.selectionStart ?? ta.value.length;
      ta.value = ta.value.slice(0, a) + S.clip + ta.value.slice(ta.selectionEnd ?? a);
      ta.focus({ preventScroll: true });
    };
    $$('[data-keep]').forEach(
      (b) =>
        (b.onclick = () => {
          S.keep = +b.dataset.keep;
          $$('[data-keep]').forEach((x) => x.setAttribute('aria-pressed', x === b));
          S.tell();
          if (!narrow.matches) list.scrollTop = list.scrollHeight;
        }),
    );
    const tr = $('.tray', F);
    tr.onclick = () => {
      P0.hidden = !P0.hidden;
      tr.setAttribute('aria-expanded', !P0.hidden);
    };
  }
  on((e) => {
    if (e.saved)
      $$('.tray').forEach((t) => {
        t.classList.remove('in');
        void t.offsetWidth;
        t.classList.add('in');
      });
  });
  addEventListener('copy', () => {
    const t = String(getSelection()).trim();
    if (t) S.clip = t;
  });
  $$('[data-copy]').forEach(
    (b) =>
      (b.onclick = async () => {
        const src = $(b.dataset.copy);
        S.clip = src.textContent;
        try {
          await navigator.clipboard.writeText(src.textContent);
          b.textContent = 'Copied';
        } catch {
          const r = document.createRange();
          r.selectNodeContents(src);
          getSelection().removeAllRanges();
          getSelection().addRange(r);
          b.textContent = 'Press ⌘C';
        }
        setTimeout(() => (b.textContent = 'Copy'), 1600);
      }),
  );
}
