/* Valoric Workbench — single-file SPA. Minimal, fast, magical. */

const WB = {
  ir: null,
  frames: {},
  selected: null,
  paletteOpen: false,
  paletteItems: [
    { id: 'insert-stack', name: 'Insert Stack', shortcut: '⌘S', fn: () => WB.insertNode('stack') },
    { id: 'insert-text', name: 'Insert Text', shortcut: '⌘T', fn: () => WB.insertNode('text') },
    { id: 'insert-button', name: 'Insert Button', shortcut: '⌘B', fn: () => WB.insertNode('button') },
    { id: 'insert-input', name: 'Insert Input', shortcut: '⌘I', fn: () => WB.insertNode('input') },
    { id: 'insert-image', name: 'Insert Image', shortcut: '⌘G', fn: () => WB.insertNode('img') },
    { id: 'insert-grid', name: 'Insert Grid', shortcut: '⌘D', fn: () => WB.insertNode('grid') },
    { id: 'solve', name: 'Solve Layout', shortcut: '⌘↩', fn: () => WB.solve() },
    { id: 'preview', name: 'Preview', shortcut: '⌘P', fn: () => WB.preview() },
    { id: 'reset', name: 'Reset Canvas', shortcut: '⌘R', fn: () => WB.reset() },
  ],
  filteredPalette: [],
  paletteIndex: 0,
};

/* ── Init ───────────────────────────────────────────────────────────── */

document.addEventListener('DOMContentLoaded', () => {
  WB.bindKeys();
  WB.bindBrief();
  WB.loadSample();
  WB.renderPalette();
});

/* ── Keyboard ───────────────────────────────────────────────────────── */

WB.bindKeys = () => {
  document.addEventListener('keydown', (e) => {
    const cmd = e.metaKey || e.ctrlKey;

    if (cmd && e.key === 'k') { e.preventDefault(); WB.togglePalette(); return; }
    if (WB.paletteOpen) {
      if (e.key === 'ArrowDown') { e.preventDefault(); WB.paletteIndex = Math.min(WB.paletteIndex + 1, WB.filteredPalette.length - 1); WB.renderPalette(); return; }
      if (e.key === 'ArrowUp') { e.preventDefault(); WB.paletteIndex = Math.max(WB.paletteIndex - 1, 0); WB.renderPalette(); return; }
      if (e.key === 'Enter') { e.preventDefault(); WB.execPalette(); return; }
      if (e.key === 'Escape') { e.preventDefault(); WB.togglePalette(); return; }
    }
    if (cmd && e.key === 'Enter') { e.preventDefault(); WB.solve(); return; }
    if (cmd && e.key === 'p') { e.preventDefault(); WB.preview(); return; }
    if (cmd && e.key === 's') { e.preventDefault(); WB.insertNode('stack'); return; }
    if (cmd && e.key === 't') { e.preventDefault(); WB.insertNode('text'); return; }
    if (cmd && e.key === 'b') { e.preventDefault(); WB.insertNode('button'); return; }
  });
};

/* ── Brief input ────────────────────────────────────────────────────── */

WB.bindBrief = () => {
  const input = document.getElementById('brief-input');
  input.addEventListener('keydown', (e) => {
    if (e.key === 'Enter' && input.value.trim()) {
      WB.generateFromBrief(input.value.trim());
    }
  });
};

/* ── API calls ──────────────────────────────────────────────────────── */

WB.generateFromBrief = async (brief) => {
  WB.setStatus('Generating…');
  try {
    const res = await fetch('/api/workbench/parse', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ brief }),
    });
    const data = await res.json();
    if (data.ir) {
      WB.ir = data.ir;
      WB.solve();
      WB.setStatus('Generated. Solving layout…');
    } else {
      WB.setStatus(data.error || 'Generation failed');
    }
  } catch (err) {
    WB.setStatus('Error: ' + err.message);
  }
};

WB.solve = async () => {
  if (!WB.ir) return;
  WB.setStatus('Solving…');
  try {
    const res = await fetch('/api/workbench/layout', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ ir: WB.ir, width: 375 }),
    });
    const data = await res.json();
    if (data.frames) {
      WB.frames = data.frames;
      WB.renderCanvas();
      WB.renderTree();
      WB.setStatus(`Solved · ${Object.keys(data.frames).length} nodes · ${data.solveTimeMs || '?'}ms`);
    }
  } catch (err) {
    WB.setStatus('Solve error: ' + err.message);
  }
};

/* ── Canvas rendering ───────────────────────────────────────────────── */

WB.renderCanvas = () => {
  const frame = document.getElementById('canvas-frame');
  frame.innerHTML = '';

  if (!WB.ir) {
    frame.innerHTML = `<div class="empty-state"><span class="icon">✨</span><p>Type a brief or pick a template to begin</p></div>`;
    return;
  }

  const walk = (node) => {
    if (!node) return;
    const f = WB.frames[node.id];
    if (f) {
      const el = document.createElement('div');
      el.className = `canvas-node ${WB.nodeClass(node.k)}`;
      el.style.left = f.x + 'px';
      el.style.top = f.y + 'px';
      el.style.width = f.width + 'px';
      el.style.height = f.height + 'px';
      el.dataset.id = node.id;
      el.innerHTML = WB.nodeContent(node);
      if (WB.selected === node.id) el.classList.add('selected');
      el.addEventListener('click', (e) => { e.stopPropagation(); WB.selectNode(node.id); });
      frame.appendChild(el);
    }
    WB.childrenOf(node).forEach(walk);
  };

  walk(WB.ir.root);
};

WB.nodeClass = (k) => {
  if (k.text) return 'text';
  if (k.heading) return 'heading';
  if (k.button) return 'button';
  if (k.input) return 'input';
  if (k.img) return 'img';
  if (k.stack || k.grid || k.screen) return 'container';
  return 'text';
};

WB.nodeContent = (node) => {
  const k = node.k || node;
  if (k.text) return k.text;
  if (k.heading) return k.heading.text || 'Heading';
  if (k.paragraph) return k.paragraph.text || '';
  if (k.button) return k.button.label || 'Button';
  if (k.input) return k.input.placeholder || 'Input';
  if (k.img) return k.img.alt || 'Image';
  return '';
};

WB.childrenOf = (node) => {
  const k = node.k || node;
  const kids = k.stack?.kids || k.grid?.kids || k.screen?.kids || k.each?.kids || k.doc?.kids || [];
  return kids.map(c => ({ id: c.id, k: c.k, style: c.style, role: c.role }));
};

/* ── Tree panel ─────────────────────────────────────────────────────── */

WB.renderTree = () => {
  const tree = document.getElementById('tree');
  if (!WB.ir) { tree.innerHTML = ''; return; }

  let html = '<div class="tree-section-title">Document</div>';
  const walk = (node, depth) => {
    if (!node) return;
    const f = WB.frames[node.id];
    const icon = WB.nodeIcon(node.k);
    const label = WB.nodeLabel(node);
    const indent = depth * 0;
    html += `<div class="tree-node ${WB.selected === node.id ? 'selected' : ''}" style="padding-left:${12 + indent}px" data-id="${node.id}">
      <span class="node-icon">${icon}</span>
      <span class="node-label">${label}</span>
      <span class="node-id">${f ? Math.round(f.width) + '×' + Math.round(f.height) : ''}</span>
    </div>`;
    if (node.k && (node.k.stack || node.k.grid || node.k.screen || node.k.doc)) {
      html += '<div class="tree-children">';
      WB.childrenOf(node).forEach(c => walk(c, depth + 1));
      html += '</div>';
    }
  };
  walk(WB.ir.root, 0);
  tree.innerHTML = html;

  tree.querySelectorAll('.tree-node').forEach(el => {
    el.addEventListener('click', () => WB.selectNode(el.dataset.id));
  });
};

WB.nodeIcon = (k) => {
  if (!k) return '•';
  if (k.stack) return k.stack.dir === 'v' ? '⋮' : '⋯';
  if (k.grid) return '⊞';
  if (k.text) return 'T';
  if (k.heading) return 'H';
  if (k.button) return '▣';
  if (k.input) if (k.input) return '▭';
  if (k.img) return '▢';
  if (k.screen) return '□';
  return '•';
};

WB.nodeLabel = (node) => {
  const k = node.k || node;
  if (k.text) return k.text.substring(0, 24) || 'Text';
  if (k.heading) return k.heading.text?.substring(0, 24) || 'Heading';
  if (k.button) return k.button.label?.substring(0, 24) || 'Button';
  if (k.stack) return `Stack (${k.stack.kids?.length || 0})`;
  if (k.grid) return `Grid (${k.grid.kids?.length || 0})`;
  if (k.screen) return 'Screen';
  return node.id?.substring(0, 12) || 'Node';
};

/* ── Inspector ──────────────────────────────────────────────────────── */

WB.selectNode = (id) => {
  WB.selected = id;
  WB.renderTree();
  WB.renderCanvas();
  WB.renderInspector();
};

WB.renderInspector = () => {
  const insp = document.getElementById('inspector');
  if (!WB.selected || !WB.ir) {
    insp.innerHTML = `<div class="empty-state"><span class="icon">👆</span><p>Select a node to inspect</p></div>`;
    return;
  }

  const node = WB.findNode(WB.ir.root, WB.selected);
  const f = WB.frames[WB.selected];
  if (!node) return;

  let html = `<div class="insp-section">
    <div class="insp-section-title">Node</div>
    <div class="insp-row"><span class="label">ID</span><span class="value">${node.id}</span></div>
    <div class="insp-row"><span class="label">Type</span><span class="value">${Object.keys(node.k || {})[0] || '?'}</span></div>
  </div>`;

  if (f) {
    html += `<div class="insp-section">
      <div class="insp-section-title">Frame</div>
      <div class="insp-row"><span class="label">x</span><span class="value">${Math.round(f.x)}</span></div>
      <div class="insp-row"><span class="label">y</span><span class="value">${Math.round(f.y)}</span></div>
      <div class="insp-row"><span class="label">width</span><span class="value">${Math.round(f.width)}</span></div>
      <div class="insp-row"><span class="label">height</span><span class="value">${Math.round(f.height)}</span></div>
    </div>`;
  }

  html += `<div class="insp-section">
    <div class="insp-section-title">Quick Edit</div>
    <input class="insp-input" type="text" placeholder="Content…" value="${WB.nodeContent(node)}" onchange="WB.updateContent(this.value)">
    <label class="btn btn-primary" style="width:100%;justify-content:center;cursor:pointer" onclick="WB.deleteNode()">Delete Node</label>
  </div>`;

  insp.innerHTML = html;
};

WB.findNode = (root, id) => {
  if (root.id === id) return root;
  for (const c of WB.childrenOf(root)) {
    const found = WB.findNode(c, id);
    if (found) return found;
  }
  return null;
};

WB.updateContent = (val) => {
  if (!WB.selected || !WB.ir) return;
  const node = WB.findNode(WB.ir.root, WB.selected);
  const k = node.k;
  if (k.text) { k.text = val; }
  else if (k.heading) { k.heading.text = val; }
  else if (k.button) { k.button.label = val; }
  WB.solve();
};

WB.deleteNode = () => {
  if (!WB.selected || !WB.ir) return;
  WB.ir = WB.removeNode(WB.ir, WB.selected);
  WB.selected = null;
  WB.solve();
};

WB.removeNode = (app, id) => {
  const rem = (node) => {
    if (!node) return node;
    const k = node.k;
    if (k.stack) return { ...node, k: { stack: { ...k.stack, kids: k.stack.kids.filter(c => c.id !== id).map(c => rem(c)) } } };
    if (k.grid) return { ...node, k: { grid: { ...k.grid, kids: k.grid.kids.filter(c => c.id !== id).map(c => rem(c)) } } };
    if (k.screen) return { ...node, k: { screen: { ...k.screen, kids: k.screen.kids.filter(c => c.id !== id).map(c => rem(c)) } } };
    if (k.doc) return { ...node, k: { doc: { kids: k.doc.kids.filter(c => c.id !== id).map(c => rem(c)) } } };
    return node;
  };
  return { ...app, root: rem(app.root) };
};

/* ── Command palette ────────────────────────────────────────────────── */

WB.togglePalette = () => {
  WB.paletteOpen = !WB.paletteOpen;
  WB.paletteIndex = 0;
  WB.filteredPalette = WB.paletteItems;
  WB.renderPalette();
};

WB.renderPalette = () => {
  let existing = document.querySelector('.palette-overlay');
  if (!WB.paletteOpen) { if (existing) existing.remove(); return; }

  const query = document.querySelector('.palette-search input')?.value?.toLowerCase() || '';
  WB.filteredPalette = WB.paletteItems.filter(i => i.name.toLowerCase().includes(query));

  if (!existing) {
    existing = document.createElement('div');
    existing.className = 'palette-overlay';
    document.body.appendChild(existing);
  }
  existing.innerHTML = `<div class="palette fade-in">
    <div class="palette-search">
      <span>⌘K</span>
      <input type="text" placeholder="Type a command…" autofocus>
    </div>
    <div class="palette-results">
      ${WB.filteredPalette.map((item, i) => `
        <div class="palette-item ${i === WB.paletteIndex ? 'active' : ''}" data-id="${item.id}">
          <span>${item.name}</span>
          <span class="shortcut">${item.shortcut}</span>
        </div>
      `).join('')}
    </div>
  </div>`;

  existing.querySelector('input').addEventListener('input', WB.renderPalette);
  existing.querySelector('input').focus();
  existing.addEventListener('click', (e) => { if (e.target === existing) WB.togglePalette(); });
  existing.querySelectorAll('.palette-item').forEach(el => {
    el.addEventListener('click', () => { const item = WB.paletteItems.find(i => i.id === el.dataset.id); if (item) { WB.togglePalette(); item.fn(); } });
  });
};

WB.execPalette = () => {
  const item = WB.filteredPalette[WB.paletteIndex];
  if (item) { WB.togglePalette(); item.fn(); }
};

/* ── Templates & samples ────────────────────────────────────────────── */

WB.loadSample = () => {
  WB.ir = {
    v: 1, cells: [], edges: [], clock: null, fork: null,
    root: {
      id: 'root',
      k: {
        stack: { dir: 'v', gap: 'page', kids: [
          { id: 'h1', pos: '0', k: { heading: { level: 1, text: 'Valoric' } }, role: 'head' },
          { id: 'sub', pos: '1', k: { text: 'Build apps from one document' }, role: 'sub' },
          { id: 'btn1', pos: '2', k: { button: { label: 'Get Started', act: { set: { cell: 'x', to: { int: 1 } } } } }, role: 'nav' },
          { id: 'grid1', pos: '3', k: { grid: { cols: '3', gap: 'within-group', kids: [
            { id: 'c1', pos: '0', k: { text: 'Fast' }, role: 'body' },
            { id: 'c2', pos: '1', k: { text: 'Lean' }, role: 'body' },
            { id: 'c3', pos: '2', k: { text: 'Magic' }, role: 'body' },
          ] } }, role: 'item' },
        ] }
      }, role: 'head'
    }
  };
  WB.solve();
};

WB.insertNode = (type) => {
  if (!WB.ir) WB.loadSample();
  const id = 'n' + Date.now();
  const kinds = {
    stack: { stack: { dir: 'v', gap: 'within-group', kids: [] } },
    text: { text: 'New text' },
    button: { button: { label: 'Button', act: { set: { cell: 'x', to: { int: 0 } } } } },
    input: { input: { cell: 'field', placeholder: 'Type…' } },
    img: { img: { src: '', alt: 'Image' } },
    grid: { grid: { cols: '3', gap: 'within-group', kids: [] } },
  };
  const entry = { id, pos: String(Date.now()), k: kinds[type] };
  const root = WB.ir.root.k.stack;
  root.kids.push(entry);
  WB.solve();
};

WB.reset = () => { WB.ir = null; WB.frames = {}; WB.selected = null; WB.renderCanvas(); WB.renderTree(); WB.renderInspector(); WB.setStatus('Canvas cleared'); };
WB.preview = () => WB.setStatus('Preview mode — coming soon');

/* ── Status ─────────────────────────────────────────────────────────── */

WB.setStatus = (msg) => {
  const el = document.getElementById('status-msg');
  if (el) el.textContent = msg;
};
