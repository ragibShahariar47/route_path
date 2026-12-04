// Helps fill the Firestore `stops` collection with roadside coordinates.
//
//   node stops.js find            read buses, suggest coordinates -> stops.csv
//   node stops.js upload          preview the approved rows
//   node stops.js upload --write  save the approved rows to Firestore
//
// Needs serviceAccountKey.json in this folder. Never commit or share that file.
const fs = require('fs');
const path = require('path');

const CSV = path.join(__dirname, 'stops.csv');
const COLUMNS = ['slug', 'name', 'buses', 'latitude', 'longitude', 'source',
  'matched_name', 'other_matches', 'check_link', 'approved'];
// Greater Dhaka: south, west, north, east.
const AREA = [23.55, 90.15, 24.10, 90.65];

// Must produce the same document ID as _slugify in places_service.dart.
const slugify = (name) =>
  name.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');

const simplify = (name) =>
  slugify(name).split('-')
    .filter((word) => !['bus', 'stop', 'stand', 'station', 'counter'].includes(word))
    .join('');

function similarity(a, b) {
  if (a === b) return 1;
  // Different numbers mean different places (Mirpur 1 is not Mirpur 10).
  if ((a.match(/\d+/g) || []).join() !== (b.match(/\d+/g) || []).join()) return 0;
  const row = Array.from({ length: b.length + 1 }, (_, i) => i);
  for (let i = 1; i <= a.length; i++) {
    let diagonal = row[0];
    row[0] = i;
    for (let j = 1; j <= b.length; j++) {
      const above = row[j];
      row[j] = Math.min(above + 1, row[j - 1] + 1,
        diagonal + (a[i - 1] === b[j - 1] ? 0 : 1));
      diagonal = above;
    }
  }
  return 1 - row[b.length] / Math.max(a.length, b.length, 1);
}

// Same choice of names as the app, plus the stops list so nothing is missed.
function collectStops(buses) {
  const found = new Map();
  const shortRoutes = [];
  for (const { id, data } of buses) {
    const route = String(data.route || '').split('⇄').map((s) => s.trim()).filter(Boolean);
    const list = (Array.isArray(data.stops || data.stopKeys) ? data.stops || data.stopKeys : [])
      .filter((s) => typeof s === 'string' && s.trim());
    if (route.length >= 2 && list.length > route.length) {
      shortRoutes.push(`${data.name || id}: route has ${route.length} names, stop list has ${list.length}`);
    }
    for (const name of [...route, ...list.map((s) => s.trim())]) {
      const slug = slugify(name);
      if (!slug) continue;
      if (!found.has(slug)) found.set(slug, { slug, name: name.replace(/_/g, ' '), buses: new Set() });
      found.get(slug).buses.add(data.name || id);
    }
  }
  return { stops: [...found.values()], shortRoutes };
}

function matchStop(name, places) {
  const wanted = simplify(name);
  return places
    .map((place) => ({ ...place,
      score: Math.max(...place.names.map((n) => similarity(wanted, simplify(n)))) }))
    .filter((place) => place.score >= 0.82)
    .sort((a, b) => b.score - a.score || b.isStop - a.isStop);
}

async function fetchOsmStops() {
  const box = `(${AREA.join(',')})`;
  const query = `[out:json][timeout:90];(node["highway"="bus_stop"]${box};` +
    `nwr["amenity"="bus_station"]${box};nwr["public_transport"~"platform|stop_position|station"]["bus"="yes"]${box};);out center;`;
  const response = await fetch('https://overpass-api.de/api/interpreter', {
    method: 'POST',
    headers: { 'User-Agent': 'RoutePath-FYDP/1.0',
      'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ data: query }),
  });
  if (!response.ok) throw new Error(`OpenStreetMap request failed: ${response.status}. Wait a minute and retry.`);
  return (await response.json()).elements.map((e) => ({
    lat: e.lat ?? e.center?.lat,
    lon: e.lon ?? e.center?.lon,
    names: [e.tags?.['name:en'], e.tags?.name, e.tags?.alt_name].filter(Boolean),
    isStop: e.tags?.highway === 'bus_stop' ? 1 : 0,
  })).filter((p) => p.lat && p.names.length);
}

const toCsv = (rows) => [COLUMNS, ...rows.map((r) => COLUMNS.map((c) => r[c] ?? ''))]
  .map((cells) => cells.map((c) => `"${String(c).replace(/"/g, '""')}"`).join(','))
  .join('\n') + '\n';

function fromCsv(text) {
  const table = [[]];
  let cell = '';
  let quoted = false;
  text = text.replace(/^﻿/, '').replace(/\r/g, '');
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) {
      if (c !== '"') cell += c;
      else if (text[i + 1] === '"') { cell += '"'; i++; }
      else quoted = false;
    } else if (c === '"') quoted = true;
    else if (c === ',' || c === '\n') {
      table[table.length - 1].push(cell);
      cell = '';
      if (c === '\n') table.push([]);
    } else cell += c;
  }
  if (cell) table[table.length - 1].push(cell);
  const [header, ...rows] = table.filter((r) => r.length > 1);
  return rows.map((r) => Object.fromEntries(header.map((h, i) => [h.trim(), r[i] ?? ''])));
}

function openFirestore() {
  const { initializeApp, cert } = require('firebase-admin/app');
  const { getFirestore } = require('firebase-admin/firestore');
  initializeApp({ credential: cert(require('./serviceAccountKey.json')) });
  return getFirestore();
}

async function find() {
  const db = openFirestore();
  const buses = (await db.collection('buses').get()).docs.map((d) => ({ id: d.id, data: d.data() }));
  const saved = new Map((await db.collection('stops').get()).docs.map((d) => [d.id, d.data()]));
  const previous = new Map(fs.existsSync(CSV)
    ? fromCsv(fs.readFileSync(CSV, 'utf8')).map((r) => [r.slug, r]) : []);
  const { stops, shortRoutes } = collectStops(buses);
  const places = await fetchOsmStops();

  const rows = stops.map((stop) => {
    const row = { slug: stop.slug, name: stop.name, buses: [...stop.buses].join('; ') };
    const old = previous.get(stop.slug);
    // Keep anything you already typed or approved.
    if (old && (old.latitude || old.approved)) return { ...old, buses: row.buses };
    const existing = saved.get(stop.slug);
    if (existing) {
      Object.assign(row, { latitude: existing.latitude ?? existing.lat,
        longitude: existing.longitude ?? existing.lng, source: 'already in Firestore' });
    } else {
      const matches = matchStop(stop.name, places);
      if (matches.length) {
        Object.assign(row, { latitude: matches[0].lat, longitude: matches[0].lon,
          source: 'OpenStreetMap suggestion', matched_name: matches[0].names[0],
          other_matches: matches.slice(1, 4).map((m) => `${m.lat} ${m.lon}`).join(' | ') });
      } else row.source = 'NOT FOUND';
    }
    const target = row.latitude ? `${row.latitude},${row.longitude}` : `${stop.name} bus stop, Dhaka`;
    row.check_link = `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(target)}`;
    return row;
  });
  rows.sort((a, b) => a.name.localeCompare(b.name));
  fs.writeFileSync(CSV, toCsv(rows));
  const count = (s) => rows.filter((r) => r.source === s).length;
  console.log(`${buses.length} buses, ${rows.length} unique stops`);
  console.log(`${count('already in Firestore')} already saved, ${count('OpenStreetMap suggestion')} suggested, ${count('NOT FOUND')} not found`);
  if (shortRoutes.length) {
    console.log('\nThe app uses the `route` names instead of the longer stop list for:');
    shortRoutes.forEach((line) => console.log(`  ${line}`));
  }
  console.log(`\nReview ${CSV}`);
}

function approvedRows(rows) {
  const good = [];
  const bad = [];
  for (const row of rows) {
    if (row.approved.trim().toLowerCase() !== 'yes') continue;
    const latitude = Number(row.latitude);
    const longitude = Number(row.longitude);
    const inside = latitude >= AREA[0] && latitude <= AREA[2] &&
      longitude >= AREA[1] && longitude <= AREA[3];
    if (inside) good.push({ slug: row.slug, name: row.name, latitude, longitude });
    else bad.push(`${row.name}: "${row.latitude}, ${row.longitude}" is missing or outside Dhaka`);
  }
  return { good, bad };
}

async function upload(write) {
  const { good, bad } = approvedRows(fromCsv(fs.readFileSync(CSV, 'utf8')));
  bad.forEach((line) => console.warn(`Skipped ${line}`));
  good.forEach((s) => console.log(`stops/${s.slug}  ${s.latitude}, ${s.longitude}`));
  console.log(`\n${good.length} approved stops`);
  if (!write) return console.log('Preview only. Add --write to save them.');
  const db = openFirestore();
  for (let i = 0; i < good.length; i += 400) {
    const batch = db.batch();
    for (const { slug, ...data } of good.slice(i, i + 400)) {
      batch.set(db.collection('stops').doc(slug), data, { merge: true });
    }
    await batch.commit();
  }
  console.log('Saved to Firestore.');
}

if (require.main === module) {
  const [command, flag] = process.argv.slice(2);
  const task = command === 'find' ? find()
    : command === 'upload' ? upload(flag === '--write') : null;
  if (!task) console.log('Usage: node stops.js find | upload [--write]');
  else task.catch((error) => { console.error(error.message); process.exitCode = 1; });
}

module.exports = { slugify, similarity, collectStops, matchStop, toCsv, fromCsv, approvedRows };
