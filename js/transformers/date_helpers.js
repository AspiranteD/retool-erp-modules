/**
 * Date formatting and relative-time helpers for Retool dashboards.
 * Handles timezone conversion to Europe/Madrid and business-day calculations.
 *
 * @usage Attach to any query with date columns to add formatted display strings.
 */

const data = {{ query.data }};
const dateColumns = {{ dateColumns.value }} || ["created_at", "updated_at", "sold_at"];
const TIMEZONE = "Europe/Madrid";

const UNITS = [
  { label: "año",  labelPlural: "años",  seconds: 31_536_000 },
  { label: "mes",  labelPlural: "meses", seconds: 2_592_000 },
  { label: "día",  labelPlural: "días",  seconds: 86_400 },
  { label: "hora", labelPlural: "horas", seconds: 3_600 },
  { label: "min",  labelPlural: "min",   seconds: 60 },
];

/**
 * @param {string|Date} date
 * @returns {string} Relative time string in Spanish (e.g., "hace 3 días")
 */
function timeAgo(date) {
  if (!date) return "—";
  const seconds = Math.floor((Date.now() - new Date(date).getTime()) / 1000);
  if (seconds < 60) return "ahora mismo";
  for (const unit of UNITS) {
    const count = Math.floor(seconds / unit.seconds);
    if (count >= 1) {
      const label = count === 1 ? unit.label : unit.labelPlural;
      return `hace ${count} ${label}`;
    }
  }
  return "ahora mismo";
}

/**
 * @param {string|Date} date
 * @returns {string} Formatted date like "27 may 2025, 14:30"
 */
function formatDateTime(date) {
  if (!date) return "—";
  return new Date(date).toLocaleDateString("es-ES", {
    timeZone: TIMEZONE,
    day: "numeric",
    month: "short",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

/**
 * @param {string|Date} start
 * @param {string|Date} end
 * @returns {number} Business days between two dates (Mon-Fri)
 */
function businessDaysBetween(start, end) {
  if (!start || !end) return null;
  const s = new Date(start);
  const e = new Date(end);
  let count = 0;
  const current = new Date(s);
  while (current <= e) {
    const dow = current.getDay();
    if (dow !== 0 && dow !== 6) count++;
    current.setDate(current.getDate() + 1);
  }
  return count;
}

return data.map((row) => {
  const enriched = { ...row };
  dateColumns.forEach((col) => {
    if (col in row && row[col]) {
      enriched[col + "_relative"] = timeAgo(row[col]);
      enriched[col + "_formatted"] = formatDateTime(row[col]);
    }
  });
  return enriched;
});
