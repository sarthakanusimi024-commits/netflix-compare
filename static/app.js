// ---------- Title pickers with autocomplete ----------
const picked = { a: null, b: null };
const btn = document.getElementById('btn');
const out = document.getElementById('out');

function updateButton() {
  btn.disabled = !(picked.a && picked.b);
}

function setupPicker(side) {
  const input = document.getElementById('in-' + side);
  const box = document.getElementById('res-' + side);
  let timer;
  input.addEventListener('input', () => {
    picked[side] = null;
    updateButton();
    clearTimeout(timer);
    const q = input.value.trim();
    if (q.length < 2) { box.innerHTML = ''; return; }
    timer = setTimeout(async () => {
      const r = await fetch('/api/search?q=' + encodeURIComponent(q));
      const rows = await r.json();
      box.innerHTML = '';
      rows.forEach(row => {
        const d = document.createElement('div');
        d.textContent = `${row.title} (${row.type}, ${row.release_year})`;
        d.onclick = () => {
          picked[side] = row.show_id;
          input.value = row.title;
          box.innerHTML = '';
          updateButton();
        };
        box.appendChild(d);
      });
    }, 250);
  });
}
setupPicker('a');
setupPicker('b');

// ---------- Comparison table ----------
function split(s) { return s ? s.split(',').map(x => x.trim()).filter(Boolean) : []; }

function shared(x, y) {
  const set = new Set(split(y));
  const common = split(x).filter(v => set.has(v));
  return common.length ? common.join(', ') : 'none';
}

function makeRow(cells, header) {
  const tr = document.createElement('tr');
  cells.forEach((v, i) => {
    const td = document.createElement(header ? 'th' : 'td');
    if (!header && i === 0) td.className = 'label';
    td.textContent = (v === null || v === undefined || v === '') ? '—' : v;  // textContent = safe from XSS
    tr.appendChild(td);
  });
  return tr;
}

btn.addEventListener('click', async () => {
  const r = await fetch(`/api/compare?a=${picked.a}&b=${picked.b}`);
  if (!r.ok) { out.textContent = 'Could not load those titles.'; return; }
  const { a, b } = await r.json();
  const table = document.createElement('table');
  table.appendChild(makeRow(['', a.title, b.title], true));
  [['Type', 'type'], ['Released', 'release_year'], ['Rating', 'rating'],
   ['Length', 'duration'], ['Added to Netflix', 'date_added'], ['Country', 'country'],
   ['Genres', 'listed_in'], ['Director', 'director'], ['Cast', 'cast'],
   ['Story', 'description']].forEach(([label, key]) => {
    table.appendChild(makeRow([label, a[key], b[key]]));
  });
  table.appendChild(makeRow(['Shared genres', shared(a.listed_in, b.listed_in), '']));
  table.appendChild(makeRow(['Shared countries', shared(a.country, b.country), '']));
  out.innerHTML = '';
  out.appendChild(table);
});

// ---------- Dashboard charts ----------
const COLORS = ['#e50914', '#b20710', '#831010', '#564d4d', '#8a8a8a',
                '#c9c9c9', '#e87c03', '#f5c518', '#46d369', '#4aa3df'];

function chart(id, type, labels, data, title) {
  new Chart(document.getElementById(id), {
    type,
    data: { labels, datasets: [{ label: title, data, backgroundColor: COLORS }] },
    options: {
      plugins: {
        title: { display: true, text: title, color: '#eee' },
        legend: { display: type === 'doughnut' }
      },
      scales: type === 'doughnut' ? {} :
        { x: { ticks: { color: '#ccc' } }, y: { ticks: { color: '#ccc' } } }
    }
  });
}

(async () => {
  const s = await (await fetch('/api/stats')).json();
  chart('c-types', 'doughnut', s.types.map(x => x.type), s.types.map(x => x.titles), 'Movies vs TV Shows');
  chart('c-years', 'bar', s.years.map(x => x.year), s.years.map(x => x.titles), 'Titles added per year');
  chart('c-countries', 'bar', s.countries.map(x => x.country), s.countries.map(x => x.titles), 'Top 10 countries');
  chart('c-genres', 'bar', s.genres.map(x => x.genre), s.genres.map(x => x.titles), 'Top 10 genres');
})();
