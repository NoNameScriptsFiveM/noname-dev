const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'noname_dev';
const $ = (id) => document.getElementById(id);

let locale = 'fr';
let mouseMode = false;
let modalOpen = false;
let modalKind = null;
let catColors = true;
let accentHex = '#3d8bff';
let prevDepth = 0;
let prevTitle = '';

const T = (fr, en) => (locale === 'en' ? en : fr);

function post(name, data = {}) {
    return fetch(`https://${RES}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data)
    }).catch(() => {});
}

function esc(s) {
    return String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

function hexToRgb(h) {
    const m = String(h || '').replace('#', '').match(/.{2}/g);
    return m && m.length >= 3 ? m.slice(0, 3).map((x) => parseInt(x, 16)).join(', ') : '61, 139, 255';
}

/* ---------------------------------------------------------------- icônes */
const P = {
    code: '<path d="M8 7l-5 5 5 5M16 7l5 5-5 5M13.5 5l-3 14"/>',
    restart: '<path d="M21 12a9 9 0 1 1-2.64-6.36"/><path d="M21 3v6h-6"/>',
    refresh: '<path d="M3 12a9 9 0 0 1 15.36-6.36L21 8"/><path d="M21 3v5h-5"/><path d="M21 12a9 9 0 0 1-15.36 6.36L3 16"/><path d="M3 21v-5h5"/>',
    stop: '<rect x="6" y="6" width="12" height="12" rx="2"/>',
    play: '<path d="M7 4l13 8-13 8z"/>',
    star: '<path d="M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z"/>',
    copy: '<rect x="9" y="9" width="12" height="12" rx="2"/><path d="M5 15V5a2 2 0 0 1 2-2h8"/>',
    box: '<path d="M21 8l-9-5-9 5 9 5z"/><path d="M3 8v8l9 5 9-5V8"/><path d="M12 13v8"/>',
    cube: '<path d="M12 2l9 5v10l-9 5-9-5V7z"/><path d="M12 22V12M21 7l-9 5-9-5"/>',
    edit: '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="M14 6l4 4"/>',
    search: '<circle cx="11" cy="11" r="7"/><path d="M20 20l-3.5-3.5"/>',
    user: '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
    users: '<circle cx="9" cy="8" r="3.5"/><path d="M2 20a7 7 0 0 1 14 0"/><path d="M16 4.5a3.5 3.5 0 0 1 0 7M22 20a7 7 0 0 0-4-6.3"/>',
    badge: '<path d="M12 2l8 3v6c0 5-3.5 9-8 11-4.5-2-8-6-8-11V5z"/><path d="M9 12l2 2 4-4"/>',
    briefcase: '<rect x="3" y="7" width="18" height="13" rx="2"/><path d="M8 7V5a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2M3 13h18"/>',
    check: '<path d="M5 12l5 5L20 7"/>',
    heart: '<path d="M12 21s-8-5.3-8-11a4.5 4.5 0 0 1 8-2.8A4.5 4.5 0 0 1 20 10c0 5.7-8 11-8 11z"/>',
    shield: '<path d="M12 2l8 3v6c0 5-3.5 9-8 11-4.5-2-8-6-8-11V5z"/>',
    revive: '<path d="M3 12h4l3-7 4 14 3-7h4"/>',
    fly: '<path d="M2 16l20-8-6 12-3-5z"/><path d="M13 15l9-7"/>',
    speed: '<path d="M12 14l4-4"/><path d="M3.3 17a9 9 0 1 1 17.4 0"/>',
    eye: '<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
    eyeoff: '<path d="M3 3l18 18"/><path d="M10.6 5.1A10 10 0 0 1 12 5c6.5 0 10 7 10 7a17 17 0 0 1-3.2 4.1M6.6 6.6A17 17 0 0 0 2 12s3.5 7 10 7a9.8 9.8 0 0 0 5.4-1.6"/><path d="M9.9 9.9a3 3 0 0 0 4.2 4.2"/>',
    up: '<path d="M12 19V5M5 12l7-7 7 7"/>',
    down: '<path d="M12 5v14M5 12l7 7 7-7"/>',
    bolt: '<path d="M13 2L4 14h7l-1 8 9-12h-7z"/>',
    sparkle: '<path d="M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8z"/><path d="M19 17l.8 2.2L22 20l-2.2.8L19 23l-.8-2.2L16 20l2.2-.8z"/>',
    skull: '<path d="M12 2a8 8 0 0 0-8 8c0 3 1.5 5 3 6v3h10v-3c1.5-1 3-3 3-6a8 8 0 0 0-8-8z"/><circle cx="9" cy="11" r="1.5"/><circle cx="15" cy="11" r="1.5"/><path d="M10 19v3M14 19v3"/>',
    pin: '<path d="M12 22s7-6.2 7-12a7 7 0 0 0-14 0c0 5.8 7 12 7 12z"/><circle cx="12" cy="10" r="2.5"/>',
    back: '<path d="M9 14L4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/>',
    save: '<path d="M5 3h11l3 3v15H5z"/><path d="M8 3v5h7V3M8 21v-7h8v7"/>',
    bookmark: '<path d="M6 3h12v18l-6-4-6 4z"/>',
    map: '<path d="M9 4L3 6v14l6-2 6 2 6-2V4l-6 2z"/><path d="M9 4v14M15 6v14"/>',
    car: '<path d="M5 17h14v-5l-2-5H7l-2 5z"/><path d="M3 12h18"/><circle cx="7.5" cy="17" r="1.8"/><circle cx="16.5" cy="17" r="1.8"/>',
    target: '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="3"/><path d="M12 1v4M12 19v4M1 12h4M19 12h4"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    minus: '<path d="M5 12h14"/>',
    trash: '<path d="M4 7h16M9 7V4h6v3M6 7l1 14h10l1-14"/>',
    wrench: '<path d="M14.7 6.3a4 4 0 0 0 5 5L21 13l-8 8-3-3 8-8-1.3-1.3a4 4 0 0 0-5-5z"/><path d="M3 21l6-6"/>',
    fuel: '<path d="M4 21V5a2 2 0 0 1 2-2h6a2 2 0 0 1 2 2v16M3 21h12M4 10h10"/><path d="M14 8l4 3v7a2 2 0 0 0 4 0V9l-3-3"/>',
    paint: '<circle cx="12" cy="12" r="9"/><circle cx="8" cy="10" r="1.3"/><circle cx="12" cy="7.5" r="1.3"/><circle cx="16" cy="10" r="1.3"/><path d="M12 21a3 3 0 0 1 0-6h2"/>',
    gun: '<path d="M3 8h17v4h-6l-1 3h-3l-1 5H5l1-6H3z"/>',
    cash: '<rect x="2" y="6" width="20" height="12" rx="2"/><circle cx="12" cy="12" r="2.5"/><path d="M6 10v4M18 10v4"/>',
    bank: '<path d="M3 10l9-6 9 6M5 10v8M9 10v8M15 10v8M19 10v8M3 21h18"/>',
    tag: '<path d="M3 12V3h9l9 9-9 9z"/><circle cx="7.5" cy="7.5" r="1.5"/>',
    radius: '<circle cx="12" cy="12" r="9"/><path d="M12 12l6-4"/><circle cx="12" cy="12" r="1.5"/>',
    hash: '<path d="M4 9h16M4 15h16M10 3L8 21M16 3l-2 18"/>',
    home: '<path d="M3 11l9-8 9 8M5 9v12h14V9"/>',
    terminal: '<rect x="2" y="4" width="20" height="16" rx="2"/><path d="M6 9l4 3-4 3M12 15h6"/>',
    clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    cloud: '<path d="M7 18a5 5 0 0 1-.7-9.95A6 6 0 0 1 18 9a4.5 4.5 0 0 1-.5 9z"/>',
    bulb: '<path d="M9 18h6M10 22h4"/><path d="M12 2a7 7 0 0 0-4 12.7V17h8v-2.3A7 7 0 0 0 12 2z"/>',
    server: '<rect x="3" y="3" width="18" height="7" rx="2"/><rect x="3" y="14" width="18" height="7" rx="2"/><path d="M7 6.5h.01M7 17.5h.01"/>',
    gear: '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z"/>',
    globe: '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18"/>',
    list: '<path d="M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01"/>',
    key: '<circle cx="7.5" cy="15.5" r="4.5"/><path d="M10.7 12.3L21 2M17 6l3 3M14 9l2 2"/>',
    power: '<path d="M12 2v10"/><path d="M18.4 6.6a9 9 0 1 1-12.8 0"/>',
    door: '<path d="M5 21V4a1 1 0 0 1 1-1h12a1 1 0 0 1 1 1v17M3 21h18"/><circle cx="15" cy="12" r="1"/>',
    camera: '<path d="M3 8a2 2 0 0 1 2-2h2l2-3h6l2 3h2a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><circle cx="12" cy="13" r="4"/>',
    shirt: '<path d="M8 3l4 3 4-3 5 4-3 4-2-1v11H8V10l-2 1-3-4z"/>',
    run: '<circle cx="14" cy="4" r="2"/><path d="M6 20l4-6 3 2v6M8 9l4-2 3 3 3 1M10 14l2-4"/>',
    snow: '<path d="M12 2v20M4 6l16 12M20 6L4 18"/>',
    logout: '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/>',
    megaphone: '<path d="M3 11v2a1 1 0 0 0 1 1h3l6 5V5L7 10H4a1 1 0 0 0-1 1z"/><path d="M17 8a5 5 0 0 1 0 8M20 5a9 9 0 0 1 0 14"/>',
    chevR: '<path d="M9 6l6 6-6 6"/>',
    chevL: '<path d="M15 6l-6 6 6 6"/>',
    ok: '<path d="M5 12l5 5L20 7"/>',
    err: '<path d="M12 7v6M12 16.5h.01"/><circle cx="12" cy="12" r="9"/>',
    info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.5h.01"/>',
    question: '<circle cx="12" cy="12" r="9"/><path d="M9.5 9a2.5 2.5 0 1 1 3.5 2.3c-.6.3-1 .9-1 1.6v.6M12 17h.01"/>',
    warn: '<path d="M12 3l10 18H2z"/><path d="M12 10v5M12 18h.01"/>'
};
const icon = (n) => `<svg viewBox="0 0 24 24">${P[n] || P.chevR}</svg>`;

/* ---------------------------------------------------------------- horloge */
function tick() {
    const d = new Date();
    $('clock').textContent = `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
}
setInterval(tick, 5000);
tick();

/* ---------------------------------------------------------------- rendu */
function setTint(hex) {
    const use = catColors && hex ? hex : accentHex;
    const m = $('menu');
    m.style.setProperty('--tint', use);
    m.style.setProperty('--tint-rgb', hexToRgb(use));
}

/* Cache du rendu : on ne touche au DOM que pour ce qui a changé (optimisation) */
const cache = { title: null, icon: null, crumbs: null, hero: null, foot: null, items: [], list: [], desc: null };

function setHtml(key, el, html) {
    if (cache[key] === html) return false;
    cache[key] = html;
    el.innerHTML = html;
    return true;
}

function render(d) {
    const menu = $('menu');
    const wasHidden = menu.classList.contains('hidden');
    menu.classList.remove('hidden');
    setTint(d.tint);
    if (cache.title !== d.title) { cache.title = d.title; $('title').textContent = d.title || 'NoName Dev'; }
    setHtml('icon', $('logo'), icon(d.icon || 'code'));

    const crumbs = d.crumbs || [];
    setHtml('crumbs', $('crumbs'), crumbs
        .map((c, i) => `<span class="c ${i === crumbs.length - 1 ? 'cur' : ''}" data-depth="${i + 1}">${esc(c)}</span>`)
        .join('<span class="sepc">›</span>'));

    renderHero(d.hero);

    const items = d.items || [];
    cache.list = items;
    const grid = $('grid');
    const pageChanged = d.depth !== prevDepth || d.title !== prevTitle || wasHidden;
    const html = items.map((it, i) => itemHtml(it, i, false));

    if (pageChanged || html.length !== cache.items.length || grid.children.length !== html.length) {
        grid.innerHTML = html.join('');
    } else {
        // même page : on remplace seulement les cases modifiées
        for (let i = 0; i < html.length; i++) {
            if (html[i] !== cache.items[i]) {
                const tpl = document.createElement('template');
                tpl.innerHTML = html[i];
                grid.replaceChild(tpl.content.firstChild, grid.children[i]);
            }
        }
    }
    cache.items = html;

    // transition de page
    if (pageChanged && !wasHidden) {
        grid.classList.remove('slide-in-r', 'slide-in-l');
        void grid.offsetWidth;
        grid.classList.add(d.depth >= prevDepth ? 'slide-in-r' : 'slide-in-l');
    }
    const wrap = $('wrap');
    if (pageChanged) { wrap.style.scrollBehavior = 'auto'; wrap.scrollTop = 0; }
    prevDepth = d.depth;
    prevTitle = d.title;

    select(d.index, true);

    const k = d.keys || {};
    setHtml('foot', $('foot'), [
        ['↑↓', k.nav], ['←→', k.change], [T('Entrée', 'Enter'), k.ok], ['⌫', k.back], ['X', k.fav], [d.mouseKey || 'F9', k.mouse], [T('Échap', 'Esc'), k.close]
    ].map(([key, txt]) => `<span><kbd>${esc(key)}</kbd>${esc(txt || '')}</span>`).join(''));

    setMouse(!!d.mouse);
}

/* Sélection seule : déplace la surbrillance sans reconstruire la page */
function select(index, force) {
    const items = cache.list;
    const idx = (index || 1) - 1;
    const grid = $('grid');
    const prev = grid.querySelector('.it.sel');
    const next = grid.children[idx];
    if (prev && prev !== next) prev.classList.remove('sel');
    if (next && !next.classList.contains('sep')) next.classList.add('sel');

    let selCount = 0, selPos = 0;
    items.forEach((it, i) => {
        if (it.t !== 'sep' && it.t !== 'text') { selCount++; if (i === idx) selPos = selCount; }
    });
    $('count').textContent = items.length ? `${selPos || '–'} / ${selCount}` : '0';

    // garde la sélection visible
    const wrap = $('wrap');
    if (next && (force || prev !== next)) {
        const pad = 10;
        const top = next.offsetTop - wrap.offsetTop;
        let target = wrap.scrollTop;
        if (top - pad < wrap.scrollTop) target = top - pad - 28;
        else if (top + next.offsetHeight + pad > wrap.scrollTop + wrap.clientHeight) target = top + next.offsetHeight + pad - wrap.clientHeight;
        if (target !== wrap.scrollTop) wrap.scrollTop = Math.max(0, target);
        requestAnimationFrame(() => { wrap.style.scrollBehavior = 'smooth'; updateScrollbar(); });
    }
    updateScrollbar();

    const cur = items[idx];
    const desc = cur && cur.desc ? cur.desc : '';
    if (cache.desc !== desc) {
        cache.desc = desc;
        if (desc) {
            $('desc').innerHTML = `${icon('info')}<span>${esc(desc)}</span>`;
            $('desc').classList.remove('hidden');
        } else {
            $('desc').classList.add('hidden');
        }
    }
}

function updateScrollbar() {
    const wrap = $('wrap');
    const over = wrap.scrollHeight - wrap.clientHeight;
    if (over > 4) {
        $('scroll').classList.remove('hidden');
        const h = Math.max(10, (wrap.clientHeight / wrap.scrollHeight) * 100);
        $('thumb').style.height = h + '%';
        $('thumb').style.top = (wrap.scrollTop / over) * (100 - h) + '%';
    } else {
        $('scroll').classList.add('hidden');
    }
}
$('wrap').addEventListener('scroll', updateScrollbar);

function renderHero(h) {
    const el = $('hero');
    if (!h) { cache.hero = null; el.classList.add('hidden'); return; }
    el.classList.remove('hidden');
    const key = JSON.stringify(h);
    if (cache.hero === key) return;
    cache.hero = key;
    const initials = String(h.name || '?').split(/\s+/).filter(Boolean).slice(0, 2).map((s) => s[0]).join('').toUpperCase();
    const lb = h.labels || {};
    const sub = [`<b>ID ${esc(h.id)}</b>`];
    if (h.group) sub.push(esc(h.group));
    if (h.job) sub.push(esc(h.job));
    const tags = [];
    if (h.framework) tags.push(`<span class="tag">${esc(h.framework)}</span>`);
    if (h.inventory) tags.push(`<span class="tag">${esc(h.inventory)}</span>`);
    if (h.players != null) tags.push(`<span class="tag on">${esc(h.players)} ${esc(lb.online || '')}</span>`);
    el.innerHTML = `
        <div class="h-top">
            <div class="avatar">${esc(initials)}</div>
            <div class="h-id">
                <div class="h-name">${esc(h.name)}${h.player && h.player !== h.name ? ` <span style="color:var(--muted);font-weight:600;font-size:12px">· ${esc(h.player)}</span>` : ''}</div>
                <div class="h-sub">${sub.join(' · ')}</div>
            </div>
            <div class="h-tags">${tags.join('')}</div>
        </div>
        <div class="h-stats">
            <div class="stat hp"><div class="k">${esc(lb.health)}</div><div class="v">${h.health}%</div><div class="meter"><i style="width:${h.health}%"></i></div></div>
            <div class="stat ar"><div class="k">${esc(lb.armor)}</div><div class="v">${h.armor}%</div><div class="meter"><i style="width:${h.armor}%"></i></div></div>
            <div class="stat cash"><div class="k">${esc(lb.cash)}</div><div class="v">${esc(h.cash ?? '—')}</div></div>
            <div class="stat bank"><div class="k">${esc(lb.bank)}</div><div class="v">${esc(h.bank ?? '—')}</div></div>
        </div>`;
}

function itemHtml(it, i, sel) {
    const w = it.w || 4;
    if (it.t === 'sep') {
        return it.label ? `<div class="it sep">${esc(it.label)}</div>` : `<div class="it sep empty"></div>`;
    }
    const base = ['it', 'w' + w];
    if (sel) base.push('sel');
    if (it.disabled) base.push('disabled');
    if (it.color === 'accent' || it.color === 'red') base.push('c-' + it.color);
    const data = `data-i="${i + 1}"`;

    // puce raccourci
    if (w === 1 && it.t === 'check') {
        base.push('chip');
        if (it.checked) base.push('on');
        return `<div class="${base.join(' ')}" ${data}><span class="led"></span><div class="ic">${icon(it.icon)}</div><div class="lbl">${esc(it.label)}</div></div>`;
    }

    // tuile catégorie
    if (it.t === 'sub' && it.caption != null) {
        base.push('tile');
        const tint = it.tint || accentHex;
        return `<div class="${base.join(' ')}" ${data} style="--it:${tint};--it-rgb:${hexToRgb(tint)}">
            <div class="ic">${icon(it.icon)}</div>
            <div class="tx"><div class="lbl">${esc(it.label)}</div><div class="cap">${esc(it.caption)}</div></div>
            <svg class="chev" viewBox="0 0 24 24">${P.chevR}</svg></div>`;
    }

    base.push('row', it.t);
    let right = '';
    if (it.t === 'check') {
        right = `<div class="toggle ${it.checked ? 'on' : ''}"></div>`;
    } else if (it.t === 'list' || it.t === 'slider') {
        right = `<div class="pick"><span class="arw" data-dir="-1">${icon('chevL')}</span><span class="val">${esc(it.option)}</span><span class="arw" data-dir="1">${icon('chevR')}</span></div>`;
    } else {
        const dot = it.color && it.color !== 'accent' && it.color !== 'red' && it.right ? `<span class="dot ${it.color}"></span>` : '';
        const badge = it.badge ? `<span class="badge ${it.badge === 'CORE' ? 'core' : ''}">${esc(it.badge)}</span>` : '';
        right = `${badge}${dot}${it.right != null && it.right !== '' ? `<span class="txt">${esc(it.right)}</span>` : ''}`;
        if (it.t === 'sub') right += `<svg class="chev" viewBox="0 0 24 24">${P.chevR}</svg>`;
    }
    const ic = it.icon ? `<div class="ic">${icon(it.icon)}</div>` : '';
    const bar = it.t === 'slider' ? `<div class="sbar"><i style="width:${Math.round((it.pct || 0) * 100)}%"></i></div>` : '';
    return `<div class="${base.join(' ')}" ${data}>${ic}<div class="lbl">${esc(it.label)}</div><div class="rt">${right}</div>${bar}</div>`;
}

function setMouse(on) {
    mouseMode = on;
    document.body.classList.toggle('mouse', on);
}

/* ---------------------------------------------------------------- souris */
$('grid').addEventListener('click', (e) => {
    if (!mouseMode || modalOpen) return;
    const el = e.target.closest('.it');
    if (!el || el.classList.contains('sep')) return;
    const arw = e.target.closest('.arw');
    post('click', { index: Number(el.dataset.i), dir: arw ? Number(arw.dataset.dir) : undefined });
});

$('grid').addEventListener('mousemove', (e) => {
    if (!mouseMode || modalOpen || dragging) return;
    const el = e.target.closest('.it');
    if (!el || el.classList.contains('sep') || el.classList.contains('sel')) return;
    const i = Number(el.dataset.i);
    if (i === lastHover) return;
    lastHover = i;
    post('hover', { index: i });
});
let lastHover = 0;

$('crumbs').addEventListener('click', (e) => {
    if (!mouseMode || modalOpen) return;
    const c = e.target.closest('.c');
    if (c && !c.classList.contains('cur')) post('crumb', { depth: Number(c.dataset.depth) });
});

$('menu').addEventListener('wheel', (e) => {
    if (!mouseMode || modalOpen) return;
    post('nav', { key: e.deltaY > 0 ? 'down' : 'up' });
});

$('menu').addEventListener('contextmenu', (e) => {
    e.preventDefault();
    if (mouseMode && !modalOpen) post('nav', { key: 'back' });
});

let dragging = false, dx = 0, dy = 0;
$('drag').addEventListener('mousedown', (e) => {
    if (!mouseMode || e.button !== 0) return;
    const r = $('menu').getBoundingClientRect();
    dragging = true;
    dx = e.clientX - r.left;
    dy = e.clientY - r.top;
    document.body.classList.add('dragging');
});
window.addEventListener('mousemove', (e) => {
    if (!dragging) return;
    const m = $('menu');
    const r = m.getBoundingClientRect();
    const x = Math.max(0, Math.min(window.innerWidth - r.width, e.clientX - dx));
    const y = Math.max(0, Math.min(window.innerHeight - 80, e.clientY - dy));
    m.style.left = x + 'px';
    m.style.top = y + 'px';
});
window.addEventListener('mouseup', () => {
    if (!dragging) return;
    dragging = false;
    document.body.classList.remove('dragging');
    const m = $('menu');
    localStorage.setItem('nn_dev_pos', JSON.stringify({ left: m.style.left, top: m.style.top }));
});

(function restorePos() {
    try {
        const p = JSON.parse(localStorage.getItem('nn_dev_pos'));
        if (p && p.left) { $('menu').style.left = p.left; $('menu').style.top = p.top; }
    } catch (e) { /* rien */ }
})();

/* ---------------------------------------------------------------- clavier (focus) */
window.addEventListener('keydown', (e) => {
    if (clipKey(e)) return;
    if (modalOpen) {
        if (e.key === 'Enter') { e.preventDefault(); closeModal(true); }
        else if (e.key === 'Escape') { e.preventDefault(); closeModal(false); }
        return;
    }
    if (!mouseMode) return;
    const map = { ArrowUp: 'up', ArrowDown: 'down', ArrowLeft: 'left', ArrowRight: 'right', Enter: 'enter', Backspace: 'back' };
    if (map[e.key]) { e.preventDefault(); post('nav', { key: map[e.key] }); }
    else if (e.key === 'x' || e.key === 'X') { e.preventDefault(); post('nav', { key: 'fav' }); }
    else if (e.key === 'Escape' || /^F\d+$/.test(e.key)) { e.preventDefault(); post('nav', { key: 'mouseoff' }); }
});

/* ---------------------------------------------------------------- modal */
function openModal(kind, opts) {
    modalOpen = true;
    modalKind = kind;
    const modal = $('modal');
    modal.classList.remove('hidden');
    modal.classList.toggle('danger', !!opts.danger);
    $('mTitle').textContent = opts.title || '';
    const input = $('mInput');
    if (kind === 'input') {
        $('mIcon').innerHTML = icon('edit');
        $('mText').classList.toggle('hidden', !opts.label);
        $('mText').textContent = opts.label || '';
        input.classList.remove('hidden');
        input.inputMode = opts.numeric ? 'numeric' : 'text';
        input.placeholder = opts.placeholder || '';
        input.value = opts.default != null ? String(opts.default) : '';
        $('mYes').textContent = opts.ok || 'OK';
        $('mNo').textContent = opts.cancel || T('Annuler', 'Cancel');
        setTimeout(() => { input.focus(); input.select(); }, 30);
    } else {
        $('mIcon').innerHTML = icon(opts.danger ? 'warn' : 'question');
        $('mText').classList.remove('hidden');
        $('mText').textContent = opts.text || '';
        input.classList.add('hidden');
        $('mYes').textContent = opts.yes || 'OK';
        $('mNo').textContent = opts.no || T('Annuler', 'Cancel');
        setTimeout(() => $('mYes').focus(), 30);
    }
}

function closeModal(ok) {
    if (!modalOpen) return;
    modalOpen = false;
    $('modal').classList.add('hidden');
    const value = modalKind === 'input' ? (ok ? $('mInput').value.trim() : null) : !!ok;
    post('modal', { value });
}
$('mYes').addEventListener('click', () => closeModal(true));
$('mNo').addEventListener('click', () => closeModal(false));

/* ---------------------------------------------------------------- copie */
// Le CEF de FiveM refuse d'écrire dans le presse-papiers sans un vrai geste
// (touche / clic) DANS la page, et l'API navigator.clipboard est bloquée dans
// l'iframe NUI. Donc :
//  1. on essaie direct (marche si l'utilisateur vient de cliquer / taper dans la page) ;
//  2. sinon, petite carte « Entrée pour copier » : le Lua donne le focus clavier,
//     la touche Entrée est un vrai geste → la copie passe. Ctrl+C marche aussi.
let clipPending = null, clipShownAt = 0, clipDoneTimer = null;

function execCopy(text) {
    const t = $('clip');
    let ok = false;
    try {
        t.value = text;
        t.focus();
        t.select();
        t.setSelectionRange(0, text.length);
        ok = document.execCommand('copy');
    } catch (e) { ok = false; }
    t.blur();
    return ok;
}

function copy(text) {
    if (clipPending !== null) clipPending = null;   // une nouvelle copie remplace l'ancienne
    if (execCopy(text)) { hidePrompt(); post('copied', { ok: true }); return; }
    clipPending = text;
    clipShownAt = Date.now();
    clearTimeout(clipDoneTimer);
    const p = $('cprompt');
    p.classList.remove('hidden', 'done');
    $('cpIc').innerHTML = icon('copy');
    $('cpTitle').textContent = T('Prêt à copier', 'Ready to copy');
    $('cpKeys').innerHTML = `<span><kbd>${T('Entrée', 'Enter')}</kbd>${T('copier', 'copy')}</span><span><kbd>Ctrl+C</kbd>${T('copier', 'copy')}</span><span><kbd>${T('Échap', 'Esc')}</kbd>${T('annuler', 'cancel')}</span>`;
    const inp = $('cpText');
    inp.value = text;
    post('copyFocus', {});
    setTimeout(() => { inp.focus(); inp.select(); }, 30);
}

function hidePrompt() { $('cprompt').classList.add('hidden'); }

function finishCopy(ok, cancel) {
    clipPending = null;
    const p = $('cprompt');
    if (ok) {
        p.classList.add('done');
        $('cpIc').innerHTML = icon('ok');
        $('cpTitle').textContent = T('Copié !', 'Copied!');
        $('cpKeys').innerHTML = '';
        clipDoneTimer = setTimeout(hidePrompt, 650);
    } else hidePrompt();
    post('copied', { ok: !!ok, cancel: !!cancel });
}

// Ctrl+C (copie native) dans la carte
let ctrlCopy = false;
document.addEventListener('copy', () => {
    if (clipPending === null || !ctrlCopy) return;
    ctrlCopy = false;
    setTimeout(() => { if (clipPending !== null) finishCopy(true); }, 0);
});
$('cprompt').addEventListener('mousedown', () => {
    if (clipPending !== null) finishCopy(execCopy(clipPending));
});

function clipKey(e) {
    if (clipPending === null) return false;
    if (e.repeat || Date.now() - clipShownAt < 120) { e.preventDefault(); return true; }
    if (e.key === 'Escape' || e.key === 'Backspace') { e.preventDefault(); finishCopy(false, true); return true; }
    if (e.ctrlKey && (e.key === 'c' || e.key === 'C')) {   // laisse la copie native se faire
        const inp = $('cpText'); inp.focus(); inp.select();
        ctrlCopy = true;
        return true;
    }
    if (e.key === 'Enter' || e.key === ' ' || e.key === 'e' || e.key === 'E') {
        e.preventDefault();
        const text = clipPending;
        const ok = execCopy(text);
        if (ok) finishCopy(true);
        else {
            // dernier recours : texte sélectionné, l'utilisateur fait Ctrl+C
            const inp = $('cpText'); inp.focus(); inp.select();
            $('cpTitle').textContent = T('Fais Ctrl+C pour copier', 'Press Ctrl+C to copy');
        }
        return true;
    }
    e.preventDefault();
    return true;
}

/* ---------------------------------------------------------------- toasts */
function toast(kind, text) {
    const el = document.createElement('div');
    const dur = kind === 'err' ? 5000 : 3200;
    el.className = 'toast ' + kind;
    const ic = { ok: 'ok', err: 'err', copy: 'copy', info: 'info' }[kind] || 'info';
    el.innerHTML = `<div class="t-ic">${icon(ic)}</div><span>${esc(text)}</span><div class="t-bar" style="animation-duration:${dur}ms"></div>`;
    $('toasts').prepend(el);
    while ($('toasts').children.length > 5) $('toasts').lastChild.remove();
    setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 260); }, dur);
}

/* ---------------------------------------------------------------- overlays */
const f2 = (n) => Number(n).toFixed(2);

function coords(d) {
    if (d.hide) { $('coords').classList.add('hidden'); return; }
    $('coords').classList.remove('hidden');
    $('cx').textContent = f2(d.x);
    $('cy').textContent = f2(d.y);
    $('cz').textContent = f2(d.z);
    $('ch').textContent = f2(d.h);
    const parts = [];
    if (d.street) parts.push(d.street);
    if (d.zone && d.zone !== 'NULL') parts.push(d.zone);
    if (d.interior) parts.push('int ' + d.interior);
    if (d.speed != null) parts.push(d.speed + ' km/h');
    parts.push(d.fps + ' fps');
    $('csub').textContent = parts.join(' · ');
}

function laser(d) {
    const el = $('laser');
    if (d.hide) { el.classList.add('hidden'); return; }
    el.classList.remove('hidden');
    const i = d.info || {};
    if (i.none) { el.innerHTML = `<div class="lt">${T('Rien visé', 'Nothing aimed')}</div>`; return; }
    const ln = (k, v) => (v != null ? `<div class="ln"><span>${k}</span><span>${esc(v)}</span></div>` : '');
    let html = '';
    if (i.kind) {
        const kinds = { ped: 'Ped', vehicle: T('Véhicule', 'Vehicle'), object: T('Objet', 'Object') };
        html += `<div class="lt ${i.kind}">${kinds[i.kind]}${i.model ? ' · ' + esc(i.model) : ''}</div>`;
        html += ln('Hash', `${i.hash} (${i.hex})`);
        html += ln(T('Entité', 'Entity'), i.entity);
        html += ln('Net ID', i.netId);
        html += ln(T('Plaque', 'Plate'), i.plate);
        html += ln(T('Vie', 'Health'), i.health);
        html += ln('Coords', i.ecoords);
        html += `<div class="keys"><span class="lk">E</span>coords &nbsp; <span class="lk">G</span>${T('modèle', 'model')} &nbsp; <span class="lk">X</span>${T('éditer', 'edit')} &nbsp; <span class="lk">H</span>${T('supprimer', 'delete')}</div>`;
    } else {
        html += `<div class="lt">${T('Point visé', 'Aimed point')}</div>`;
        html += ln('Coords', i.coords);
        html += `<div class="keys"><span class="lk">E</span>${T('copier les coords', 'copy coords')}</div>`;
    }
    if (el._html !== html) { el._html = html; el.innerHTML = html; }
}

function helpbar(d) {
    const el = $('helpbar');
    if (!d) { el.classList.add('hidden'); return; }
    el.classList.remove('hidden');
    el.innerHTML = `<span class="hb-t">${esc(d.title)}</span>` +
        (d.keys || []).map(([k, t]) => `<span class="hb-k"><kbd>${esc(k)}</kbd>${esc(t)}</span>`).join('');
}

let annTimer;
function announce(d) {
    const el = $('announce');
    clearTimeout(annTimer);
    el.classList.remove('hidden', 'out');
    el.innerHTML = `<div class="a-ic">${icon('megaphone')}</div><div><div class="a-l">${esc(d.label)}</div><div class="a-t">${esc(d.text)}</div>${d.from ? `<div class="a-f">— ${esc(d.from)}</div>` : ''}</div>`;
    annTimer = setTimeout(() => { el.classList.add('out'); setTimeout(() => el.classList.add('hidden'), 320); }, 9000);
}

/* ---------------------------------------------------------------- messages */
window.addEventListener('message', (e) => {
    const d = e.data || {};
    switch (d.action) {
        case 'init': locale = d.locale || 'fr'; break;
        case 'render': render(d); lastHover = 0; break;
        case 'sel': select(d.index); lastHover = 0; break;
        case 'close':
            $('menu').classList.add('hidden');
            setMouse(false);
            prevDepth = 0; prevTitle = '';
            break;
        case 'toast': toast(d.kind, d.text); break;
        case 'copy': copy(d.text); break;
        case 'copyCancel': clipPending = null; hidePrompt(); break;
        case 'input': openModal('input', Object.assign({}, d.opts || {}, { ok: d.ok, cancel: d.cancel })); break;
        case 'confirm': openModal('confirm', d); break;
        case 'coords': coords(d); break;
        case 'laser': laser(d); break;
        case 'helpbar': helpbar(d.data); break;
        case 'announce': announce(d); break;
        case 'settings':
            accentHex = d.accent || accentHex;
            catColors = d.catColors !== false;
            document.documentElement.style.setProperty('--accent', accentHex);
            document.documentElement.style.setProperty('--accent-rgb', hexToRgb(accentHex));
            document.documentElement.style.setProperty('--scale', d.scale || 1);
            break;
        case 'resetPos':
            $('menu').style.left = '28px';
            $('menu').style.top = '28px';
            localStorage.removeItem('nn_dev_pos');
            break;
    }
});
