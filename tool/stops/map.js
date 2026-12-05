// A local page for placing one bus's stops on a map and saving them.
const fs = require('fs');
const path = require('path');
const http = require('http');
const { AREA, CSV, slugify, similarity, simplify, metres, inArea, toCsv, fromCsv,
  openFirestore } = require('./stops');

const PORT = 8787;
// A search result further than this from the saved point is probably another place.
const MAX_MOVE = 2500;
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

// Stop names in the order the app draws them.
function orderedStops(buses, wanted) {
  const chosen = buses.filter((b) =>
    String(b.data.name || b.id).toLowerCase() === wanted.toLowerCase() ||
    b.id.toLowerCase() === wanted.toLowerCase());
  const found = new Map();
  for (const { data } of chosen) {
    const route = String(data.route || '').split('⇄').map((s) => s.trim()).filter(Boolean);
    const raw = data.stops || data.stopKeys;
    const list = (Array.isArray(raw) ? raw : []).filter((s) => typeof s === 'string' && s.trim());
    for (const name of route.length >= 2 ? route : list) {
      const slug = slugify(name);
      if (slug && !found.has(slug)) found.set(slug, name.trim().replace(/_/g, ' '));
    }
  }
  return [...found].map(([slug, name]) => ({ slug, name }));
}

// Searches OpenStreetMap for "<name> bus stand" and accepts only transport places.
async function searchBusStand(name, near, pause = 1100) {
  for (const word of ['bus stand', 'bus stop']) {
    const url = 'https://nominatim.openstreetmap.org/search?' + new URLSearchParams({
      q: `${name} ${word}`, format: 'jsonv2', limit: '10', bounded: '1',
      viewbox: `${AREA[1]},${AREA[2]},${AREA[3]},${AREA[0]}`, 'accept-language': 'en',
    });
    await wait(pause); // The free service allows one request per second.
    const response = await fetch(url, { headers: { 'User-Agent': 'RoutePath-FYDP/1.0' } });
    if (!response.ok) throw new Error(`search failed: ${response.status}`);
    const matches = (await response.json())
      .filter((r) => r.type === 'bus_stop' || r.type === 'bus_station' || r.category === 'public_transport')
      .map((r) => ({ latitude: Number(r.lat), longitude: Number(r.lon),
        name: r.name || String(r.display_name).split(',')[0] }))
      .filter((r) => similarity(simplify(name), simplify(r.name)) >= 0.82)
      .map((r) => ({ ...r, gap: near ? metres(near.latitude, near.longitude, r.latitude, r.longitude) : 0 }))
      .filter((r) => r.gap <= MAX_MOVE)
      .sort((a, b) => a.gap - b.gap);
    if (matches.length) return matches[0];
  }
  return null;
}

// Best starting point for each pin. Only your own coordinates start ticked.
async function suggest(stop, row, fixes, search) {
  const saved = row && row.latitude && row.longitude
    ? { latitude: Number(row.latitude), longitude: Number(row.longitude) } : null;
  if (row && row.approved.trim().toLowerCase() === 'yes' && saved) {
    return { ...stop, ...saved, kind: 'approved', checked: true };
  }
  if (fixes[stop.slug]) return { ...stop, ...fixes[stop.slug], kind: 'yours', checked: true };
  const found = await search(stop.name, saved);
  if (found) {
    return { ...stop, latitude: found.latitude, longitude: found.longitude, kind: 'search', checked: false };
  }
  if (row && row.osm_latitude && (!saved || Number(row.gap_metres) <= MAX_MOVE)) {
    return { ...stop, latitude: Number(row.osm_latitude), longitude: Number(row.osm_longitude),
      kind: 'osm', checked: false };
  }
  return { ...stop, ...(saved || { latitude: null, longitude: null }),
    kind: saved ? 'old' : 'missing', checked: false };
}

async function save(db, stops) {
  const good = stops.filter((s) => s.slug && s.name && inArea(s.latitude, s.longitude));
  const rows = fromCsv(fs.readFileSync(CSV, 'utf8'));
  const batch = db.batch();
  for (const { slug, name, latitude, longitude } of good) {
    batch.set(db.collection('stops').doc(slugify(slug)), { name, latitude, longitude }, { merge: true });
  }
  await batch.commit();
  for (const stop of good) {
    const row = rows.find((r) => r.slug === stop.slug);
    if (row) Object.assign(row, { latitude: stop.latitude, longitude: stop.longitude, approved: 'yes' });
  }
  fs.writeFileSync(CSV, toCsv(rows));
  return good.length;
}

function serve(bus, stops, db, port = PORT) {
  const hosts = [`localhost:${port}`, `127.0.0.1:${port}`];
  const files = {
    '/': [path.join(__dirname, 'map.html'), 'text/html; charset=utf-8'],
    '/leaflet.js': [require.resolve('leaflet/dist/leaflet.js'), 'text/javascript'],
    '/leaflet.css': [require.resolve('leaflet/dist/leaflet.css'), 'text/css'],
  };
  const server = http.createServer(async (request, response) => {
    const send = (status, type, body) => {
      response.writeHead(status, { 'Content-Type': type });
      response.end(body);
    };
    try {
      // Refuse requests that come from other websites.
      if (!hosts.includes(request.headers.host)) return send(403, 'text/plain', 'Forbidden');
      if (request.method === 'GET' && files[request.url]) {
        return send(200, files[request.url][1], fs.readFileSync(files[request.url][0]));
      }
      if (request.method === 'GET' && request.url === '/stops') {
        return send(200, 'application/json', JSON.stringify({ bus, stops }));
      }
      if (request.method === 'POST' && request.url === '/save') {
        if (request.headers.origin !== `http://${request.headers.host}` ||
          request.headers['content-type'] !== 'application/json') {
          return send(403, 'text/plain', 'Forbidden');
        }
        let body = '';
        for await (const chunk of request) body += chunk;
        const sent = JSON.parse(body);
        const count = await save(db, sent);
        for (const s of sent) {
          const stop = stops.find((x) => x.slug === s.slug);
          if (stop) Object.assign(stop, { latitude: s.latitude, longitude: s.longitude, kind: 'approved', checked: true });
        }
        console.log(`Saved ${count} stops to Firestore.`);
        return send(200, 'application/json', JSON.stringify({ count }));
      }
      send(404, 'text/plain', 'Not found');
    } catch (error) {
      console.error(error.message);
      send(500, 'text/plain', error.message);
    }
  });
  server.listen(port, '127.0.0.1');
  return server;
}

async function openMap(bus) {
  if (!bus) throw new Error('Name a bus, for example: node stops.js map Raida');
  if (!fs.existsSync(CSV)) throw new Error('Run "node stops.js find" first.');
  require.resolve('leaflet/dist/leaflet.js'); // Fails early if npm install was skipped.
  const db = openFirestore();
  const buses = (await db.collection('buses').get()).docs.map((d) => ({ id: d.id, data: d.data() }));
  const names = orderedStops(buses, bus);
  if (!names.length) throw new Error(`No stops found for a bus called "${bus}".`);
  const rows = new Map(fromCsv(fs.readFileSync(CSV, 'utf8')).map((r) => [r.slug, r]));
  const fixes = JSON.parse(fs.readFileSync(path.join(__dirname, 'fixes.json'), 'utf8'));
  console.log(`Searching ${names.length} stops. This takes up to a minute...`);
  let failures = 0;
  const search = async (name, near) => {
    if (failures >= 3) return null; // Stop asking if the service is down.
    try {
      const found = await searchBusStand(name, near);
      failures = 0;
      return found;
    } catch (error) {
      failures++;
      console.warn(`${name}: ${error.message}`);
      return null;
    }
  };
  const stops = [];
  for (const [index, stop] of names.entries()) {
    const result = await suggest(stop, rows.get(stop.slug), fixes, search);
    stops.push(result);
    console.log(`${index + 1}/${names.length} ${stop.name}: ${result.kind}`);
  }
  serve(bus, stops, db);
  console.log(`\nOpen http://localhost:${PORT} in your browser. Press Ctrl + C here when finished.`);
}

module.exports = { openMap, orderedStops, searchBusStand, suggest, serve };
