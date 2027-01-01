function commissionFor(total, percent) {
  const t = Number(total) || 0; const p = Number(percent) || 0;
  return Math.round(t * p) / 100;
}
module.exports = { commissionFor };
