/* The shareable result image */
window.makeCard = async function ({ name, ids, w, l, line, sub, plan, color }) {
  const { P, comboOf, teamInfo, eraLabel, SLOTS } = window.RTT, W = 1080, H = 1350, c = document.createElement('canvas'); c.width = W; c.height = H; const x = c.getContext('2d');
  await Promise.all(['60px Sofia', '700 30px Barlow', '600 30px BarlowC', '60px LED'].map(f => document.fonts.load(f, name + SLOTS.map(s => P[ids[s]].name).join('') + 'aA0').catch(() => { })));
  const best = SLOTS.map(s => P[ids[s]]).sort((a, b) => b.ovr - a.ovr)[0], t = teamInfo(best.mode, best.team);
  // sunset over the court, painted in the colours of your best player's team
  const poly = (c, ...p) => { x.fillStyle = c; x.beginPath(); p.forEach(([a, b], i) => i ? x.lineTo(a, b) : x.moveTo(a, b)); x.fill(); }, HZ = 520, sky = x.createLinearGradient(0, 0, 0, HZ); [[0, '#101a4c'], [.4, '#24408f'], [.66, '#6d5a9c'], [.86, '#e2704d'], [1, '#ffb562']].forEach(a => sky.addColorStop(...a)); x.fillStyle = sky; x.fillRect(0, 0, W, HZ);
  x.fillStyle = '#101a4a'; [[0, 90, 120], [90, 120, 70], [210, 80, 150], [790, 90, 130], [880, 110, 85], [990, 90, 160], [0, W, 46]].forEach(([a, b, c]) => x.fillRect(a, HZ - c, b, c));
  x.fillStyle = color || t.c1; x.fillRect(0, HZ, W, H - HZ); poly('#0002', [330, HZ], [750, HZ], [980, H], [100, H]); x.strokeStyle = '#f5f7ff8c'; x.lineWidth = 10; [[330, 100], [750, 980], [120, -420], [960, 1500]].forEach(([a, b]) => { x.beginPath(); x.moveTo(a, HZ); x.lineTo(b, H); x.stroke(); }); const sh = x.createLinearGradient(0, HZ, 0, H); sh.addColorStop(0, '#050a2400'); sh.addColorStop(1, '#050a24b0'); x.fillStyle = sh; x.fillRect(0, HZ, W, H - HZ);
  const plate = (c, y, h, k = 14) => { x.fillStyle = c; x.beginPath(); x.moveTo(90 + k, y); x.lineTo(990 + k, y); x.lineTo(990 - k, y + h); x.lineTo(90 - k, y + h); x.closePath(); x.fill(); };
  const fit = (s, max, size, font) => { do { x.font = font.replace('#', size); size -= 2; } while (x.measureText(s).width > max && size > 14); };
  x.fillStyle = '#070b1f'; x.beginPath(); x.roundRect(90, 60, 900, 434, 22); x.fill();
  x.textAlign = 'center'; x.fillStyle = '#f5f7ff'; fit(name, 800, 112, '#px Sofia'); x.fillText(name, W / 2, 178);
  x.fillStyle = '#ff5a41'; x.shadowColor = '#ff5a41'; x.shadowBlur = 34; x.font = '150px LED'; x.fillText(w + '-' + l, W / 2, plan ? 376 : 388); x.shadowBlur = 0;
  x.fillStyle = '#f5f7ff'; fit(line, 820, 36, '700 #px Barlow'); x.fillText(line, W / 2, plan ? 440 : 456); if (plan) { x.fillStyle = '#ffc247'; fit(plan, 820, 30, '700 #px Barlow'); x.fillText(plan, W / 2, 476); }
  const y0 = 530, h = 128; SLOTS.forEach((s, i) => { const p = P[ids[s]], c2 = teamInfo(p.mode, p.team), y = y0 + i * h; plate(c2.c1, y, h - 14); x.strokeStyle = '#ffffff59'; x.lineWidth = 3; x.stroke(); x.save(); x.clip(); x.fillStyle = '#0006'; x.fillRect(60, y, 146, h); x.restore();
    x.fillStyle = '#f5f7ff'; x.font = '52px Sofia'; x.textAlign = 'center'; x.fillText(s, 146, y + 75); x.fillStyle = window.RTT.on(c2.c1); x.textAlign = 'left'; fit(p.name, 520, 62, '#px Sofia'); x.fillText(p.name, 232, y + 58); x.font = '700 25px Barlow'; x.globalAlpha = .85; x.fillText((p.combo.name + ', ' + eraLabel(p.era)).slice(0, 44), 228, y + 93); x.globalAlpha = 1;
    x.textAlign = 'right'; x.font = '600 34px BarlowC'; x.fillText(p.pts.toFixed(1) + ' pts', 966, y + 46); x.globalAlpha = .85; x.font = '600 28px BarlowC'; x.fillText(p.reb.toFixed(1) + ' reb  ' + p.ast.toFixed(1) + ' ast', 966, y + 88); x.globalAlpha = 1; });
  x.textAlign = 'center'; x.fillStyle = '#f5f7ff'; x.font = '92px Sofia'; x.fillText('Run The Table', W / 2, 1266); x.font = '700 30px Barlow'; x.fillText(sub, W / 2, 1314);
  return new Promise(r => c.toBlob(r, 'image/png'));
};
/* One moment on a picture. kind: shot (with the real flight of the ball), three, game or belt */
