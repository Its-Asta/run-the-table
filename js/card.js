/* The shareable result image */
window.makeCard = async function ({ name, ids, w, l, line, sub, plan }) {
  const { P, comboOf, teamInfo, eraLabel, SLOTS } = window.RTT, W = 1080, H = 1350, c = document.createElement('canvas'); c.width = W; c.height = H; const x = c.getContext('2d');
  await Promise.all(['60px Sofia', '700 30px Barlow', '600 30px BarlowC', '60px LED'].map(f => document.fonts.load(f).catch(() => { })));
  const best = SLOTS.map(s => P[ids[s]]).sort((a, b) => b.ovr - a.ovr)[0], t = teamInfo(best.mode, best.team);
  // sunset over the court, painted in the colours of your best player's team
  const poly = (c, ...p) => { x.fillStyle = c; x.beginPath(); p.forEach(([a, b], i) => i ? x.lineTo(a, b) : x.moveTo(a, b)); x.fill(); }, HZ = 520, sky = x.createLinearGradient(0, 0, 0, HZ); [[0, '#101a4c'], [.4, '#24408f'], [.66, '#6d5a9c'], [.86, '#e2704d'], [1, '#ffb562']].forEach(a => sky.addColorStop(...a)); x.fillStyle = sky; x.fillRect(0, 0, W, HZ);
  x.fillStyle = '#15110f'; x.fillRect(0, 0, W, H); let g = x.createRadialGradient(W / 2, 0, 0, W / 2, 0, 900); g.addColorStop(0, t.c1); g.addColorStop(1, '#15110f00'); x.fillStyle = g; x.fillRect(0, HZ, W, H - HZ);
  const fit = (s, max, size, font) => { do { x.font = font.replace('#', size); size -= 2; } while (x.measureText(s).width > max && size > 14); };
  x.fillStyle = '#2e2520'; x.fillRect(230, 0, 12, 90); x.fillRect(838, 0, 12, 90); x.fillStyle = '#0b0807'; x.strokeStyle = '#2e2520'; x.lineWidth = 14; x.beginPath(); x.roundRect(90, 90, 900, 400, 20); x.fill(); x.stroke();
  x.textAlign = 'center'; x.fillStyle = '#f5f7ff'; fit(name, 800, 112, '#px Sofia'); x.fillText(name, W / 2, 190);
  x.fillStyle = '#ff5138'; x.shadowColor = '#ff5138'; x.shadowBlur = 34; x.font = '150px LED'; x.fillText(w + '-' + l, W / 2, plan ? 376 : 388); x.shadowBlur = 0;
  x.fillStyle = '#e4d8c9'; fit(line, 820, 36, '700 #px Barlow'); x.fillText(line, W / 2, plan ? 440 : 456); if (plan) { x.fillStyle = '#ffd9a8'; fit(plan, 820, 30, '700 #px Barlow'); x.fillText(plan, W / 2, 476); }
  const y0 = 530, h = 128; SLOTS.forEach((s, i) => { const p = P[ids[s]], c2 = teamInfo(p.mode, p.team), y = y0 + i * h; x.fillStyle = c2.c1; x.beginPath(); x.roundRect(90, y, 900, h - 12, 12); x.fill(); x.fillStyle = '#0005'; x.fillRect(90, y, 110, h - 12);
    x.fillStyle = '#f5f7ff'; x.font = '52px Sofia'; x.textAlign = 'center'; x.fillText(s, 145, y + 76); x.textAlign = 'left'; fit(p.name, 520, 62, '#px Sofia'); x.fillText(p.name, 224, y + 57); x.font = '700 25px Barlow'; x.globalAlpha = .85; x.fillText((p.combo.name + ', ' + eraLabel(p.era)).slice(0, 44), 224, y + 93); x.globalAlpha = 1;
    x.textAlign = 'right'; x.font = '600 34px BarlowC'; x.fillText(p.pts.toFixed(1) + ' pts', 966, y + 46); x.globalAlpha = .85; x.font = '600 28px BarlowC'; x.fillText(p.reb.toFixed(1) + ' reb  ' + p.ast.toFixed(1) + ' ast', 966, y + 88); x.globalAlpha = 1; });
  x.fillStyle = '#d29a5b'; x.fillRect(0, 1190, W, 160); x.strokeStyle = '#b87c40'; x.lineWidth = 2; for (let i = 0; i < W; i += 60) { x.beginPath(); x.moveTo(i, 1190); x.lineTo(i, H); x.stroke(); }
  x.fillStyle = '#20130a'; x.textAlign = 'center'; x.fillStyle = '#f5f7ff'; x.font = '92px Sofia'; x.fillText('Run The Table', W / 2, 1272); x.font = '700 28px Barlow'; x.fillText(sub, W / 2, 1318);
  return new Promise(r => c.toBlob(r, 'image/png'));
};
